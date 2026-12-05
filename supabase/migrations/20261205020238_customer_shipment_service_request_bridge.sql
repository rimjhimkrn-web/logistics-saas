-- Created with Supabase CLI v3.4.0 using `supabase migration new customer_shipment_service_request_bridge`.
-- SQL was compiled and behaviour-tested against an isolated PostgreSQL 16 fixture in workflow run 47465059951.
-- Source-only: not applied to Staging or Production.


begin;

alter table public.krim_customer_service_requests
  add column if not exists shipment_id bigint
    references public.krim_shipments(id) on delete restrict,
  add column if not exists booking_request_id uuid;

create unique index if not exists krim_customer_service_requests_one_request_per_shipment
  on public.krim_customer_service_requests (shipment_id)
  where shipment_id is not null;

create unique index if not exists krim_customer_service_requests_customer_booking_id_uidx
  on public.krim_customer_service_requests (customer_profile_id, booking_request_id)
  where booking_request_id is not null;

create or replace function public.krim_submit_customer_shipment_service_request(
  p_shipment_id bigint,
  p_booking_request_id uuid,
  p_requested_service_date date,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_profile_id bigint;
  v_identity_org_id bigint;
  v_workspace_org_id bigint;
  v_identity_count integer;
  v_workspace_count integer;
  v_shipment public.krim_shipments%rowtype;
  v_existing public.krim_customer_service_requests%rowtype;
  v_intake_result jsonb;
  v_request_id bigint;
  v_reference text;
  v_qualification jsonb;
  v_notes text := nullif(btrim(p_notes), '');
begin
  if v_user_id is null then
    raise exception using errcode='28000', message='Authentication required';
  end if;

  if p_shipment_id is null or p_shipment_id <= 0
     or p_booking_request_id is null
     or p_requested_service_date is null
     or p_requested_service_date < current_date then
    raise exception using errcode='22023',
      message='Shipment, booking reference and a valid requested service date are required';
  end if;

  if length(coalesce(p_notes, '')) > 2000 then
    raise exception using errcode='22023', message='Notes must be 2000 characters or fewer';
  end if;

  if exists (
    select 1
    from public.krim_user_role_assignments ura
    join public.krim_security_roles sr on sr.id = ura.role_id
    where ura.user_id = v_user_id
      and ura.is_active is true
      and sr.role_code in ('platform_admin', 'platform_superadmin')
  ) then
    raise exception using errcode='42501',
      message='Platform administrators cannot submit customer shipment requests';
  end if;

  select count(*)
    into v_identity_count
  from public.krim_customer_identity_links cil
  where cil.user_id = v_user_id
    and cil.identity_status = 'verified';

  if v_identity_count <> 1 then
    raise exception using errcode='42501', message='Exactly one verified customer identity is required';
  end if;

  select cil.customer_profile_id, cil.organization_id
    into v_profile_id, v_identity_org_id
  from public.krim_customer_identity_links cil
  where cil.user_id = v_user_id
    and cil.identity_status = 'verified';

  select count(*)
    into v_workspace_count
  from public.krim_customer_workspace_profiles cwp
  where cwp.customer_profile_id = v_profile_id
    and cwp.organization_id = v_identity_org_id
    and cwp.workspace_status = 'active'
    and cwp.account_status = 'active';

  if v_workspace_count <> 1 then
    raise exception using errcode='42501', message='One active customer workspace matching the verified identity is required';
  end if;

  select cwp.organization_id
    into v_workspace_org_id
  from public.krim_customer_workspace_profiles cwp
  where cwp.customer_profile_id = v_profile_id
    and cwp.organization_id = v_identity_org_id
    and cwp.workspace_status = 'active'
    and cwp.account_status = 'active';

  if not exists (
    select 1
    from public.krim_organization_members om
    where om.organization_id = v_workspace_org_id
      and om.user_id = v_user_id
      and om.status = 'active'
  ) then
    raise exception using errcode='42501', message='Active customer organization membership is required';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(v_profile_id::text || ':' || p_booking_request_id::text, 0)
  );

  select *
    into v_shipment
  from public.krim_shipments s
  where s.id = p_shipment_id
    and s.customer_organization_id = v_workspace_org_id
    and s.booking_request_id = p_booking_request_id
  for update;

  if not found then
    raise exception using errcode='42501',
      message='Shipment was not found for this customer organization and booking reference';
  end if;

  if v_shipment.origin_location_id is null
     or v_shipment.destination_location_id is null
     or nullif(btrim(coalesce(v_shipment.requested_transport_mode, '')), '') is null
     or v_shipment.total_weight_kg is null
     or v_shipment.total_weight_kg <= 0 then
    raise exception using errcode='22023',
      message='Shipment is missing route, transport mode or positive kilogram weight required for qualification';
  end if;

  select *
    into v_existing
  from public.krim_customer_service_requests csr
  where csr.customer_profile_id = v_profile_id
    and csr.booking_request_id = p_booking_request_id
  for update;

  if found then
    if v_existing.shipment_id is distinct from p_shipment_id
       or v_existing.request_type <> 'shipment'
       or v_existing.origin_location_id is distinct from v_shipment.origin_location_id
       or v_existing.destination_location_id is distinct from v_shipment.destination_location_id
       or v_existing.transport_mode_code is distinct from upper(btrim(v_shipment.requested_transport_mode))
       or v_existing.cargo_weight is distinct from v_shipment.total_weight_kg
       or v_existing.cargo_weight_unit is distinct from 'kg'
       or v_existing.requested_service_date is distinct from p_requested_service_date
       or v_existing.notes is distinct from v_notes then
      raise exception using errcode='22023',
        message='This booking reference is already linked to a different request or different details';
    end if;

    select jsonb_build_object('status', qc.status)
      into v_qualification
    from public.krim_customer_qualification_cases qc
    where qc.id = v_existing.qualification_case_id
      and qc.customer_profile_id = v_profile_id;

    return jsonb_build_object(
      'status', 'already_submitted',
      'shipment_id', p_shipment_id,
      'request_id', v_existing.id,
      'request_reference', v_existing.request_reference,
      'qualification_case_id', v_existing.qualification_case_id,
      'qualification_status', v_qualification
    );
  end if;

  if exists (
    select 1
    from public.krim_customer_service_requests csr
    where csr.shipment_id = p_shipment_id
  ) then
    raise exception using errcode='23505',
      message='This shipment is already linked to a customer service request';
  end if;

  -- Reuse the established intake + six-field qualification + acquisition + audit path.
  -- The wrapper has already enforced exact identity/workspace/organization ownership.
  v_intake_result := public.krim_submit_customer_service_request(
    'shipment',
    v_shipment.origin_location_id,
    v_shipment.destination_location_id,
    v_shipment.requested_transport_mode,
    v_shipment.total_weight_kg,
    'kg',
    p_requested_service_date,
    v_notes
  );

  v_request_id := nullif(v_intake_result ->> 'request_id', '')::bigint;
  v_reference := v_intake_result ->> 'request_reference';
  v_qualification := v_intake_result -> 'qualification';

  if v_request_id is null then
    raise exception using errcode='P0001',
      message='Customer service request intake did not return a request ID';
  end if;

  update public.krim_customer_service_requests csr
  set shipment_id = p_shipment_id,
      booking_request_id = p_booking_request_id,
      updated_at = now()
  where csr.id = v_request_id
    and csr.customer_profile_id = v_profile_id
    and csr.shipment_id is null
    and csr.booking_request_id is null;

  if not found then
    raise exception using errcode='P0001',
      message='Customer service request could not be linked to the verified shipment';
  end if;

  return jsonb_build_object(
    'status', 'submitted',
    'shipment_id', p_shipment_id,
    'request_id', v_request_id,
    'request_reference', v_reference,
    'qualification', v_qualification
  );
end;
$function$;

revoke all on function public.krim_submit_customer_shipment_service_request(bigint, uuid, date, text) from public;
revoke all on function public.krim_submit_customer_shipment_service_request(bigint, uuid, date, text) from anon;
grant execute on function public.krim_submit_customer_shipment_service_request(bigint, uuid, date, text) to authenticated;

commit;
