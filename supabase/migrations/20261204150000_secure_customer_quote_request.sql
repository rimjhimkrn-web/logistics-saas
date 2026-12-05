-- PROVISIONAL: regenerate this migration with Supabase CLI before merge.
-- Run: supabase migration new secure_customer_quote_request
-- Then move this reviewed SQL into the CLI-generated migration file.
-- This file is source-only and has NOT been applied to any database.

begin;

create or replace function public.krim_internal_request_customer_quote(
  p_request_id bigint,
  p_verified_user_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile_id bigint;
  v_identity_org_id bigint;
  v_org_id bigint;
  v_identity_count integer;
  v_email_confirmed_at timestamptz;
  v_request public.krim_customer_service_requests%rowtype;
  v_run_id bigint;
  v_run_number text;
begin
  -- This RPC is a backend-only primitive. The Edge Function must first
  -- validate the caller's bearer token with Supabase Auth and pass that
  -- verified user ID. Never grant this function to anon/authenticated.
  if coalesce(auth.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Backend service role required';
  end if;

  if p_verified_user_id is null or p_request_id is null or p_request_id <= 0 then
    raise exception 'Verified user and valid request ID are required';
  end if;

  select u.email_confirmed_at
    into v_email_confirmed_at
  from auth.users u
  where u.id = p_verified_user_id;

  if not found or v_email_confirmed_at is null then
    raise exception 'Confirmed customer identity required';
  end if;

  if exists (
    select 1
    from public.krim_user_role_assignments ura
    join public.krim_security_roles sr on sr.id = ura.role_id
    where ura.user_id = p_verified_user_id
      and ura.is_active is true
      and sr.role_code in ('platform_admin','platform_superadmin')
  ) then
    raise exception 'Platform administrators cannot submit customer quote requests';
  end if;

  select count(*)
    into v_identity_count
  from public.krim_customer_identity_links cil
  where cil.user_id = p_verified_user_id
    and cil.identity_status = 'verified';

  if v_identity_count <> 1 then
    raise exception 'One verified customer identity is required';
  end if;

  select cil.customer_profile_id, cil.organization_id
    into v_profile_id, v_identity_org_id
  from public.krim_customer_identity_links cil
  where cil.user_id = p_verified_user_id
    and cil.identity_status = 'verified';

  select cwp.organization_id
    into v_org_id
  from public.krim_customer_workspace_profiles cwp
  where cwp.customer_profile_id = v_profile_id
    and cwp.organization_id = v_identity_org_id
    and cwp.workspace_status = 'active'
    and cwp.account_status = 'active';

  if v_org_id is null then
    raise exception 'Active customer workspace is required';
  end if;

  if not exists (
    select 1
    from public.krim_organization_members om
    where om.organization_id = v_org_id
      and om.user_id = p_verified_user_id
      and om.status = 'active'
  ) then
    raise exception 'Active customer organization membership is required';
  end if;

  -- Serialize retries for this request so concurrent calls cannot create
  -- multiple active orchestration runs.
  select *
    into v_request
  from public.krim_customer_service_requests csr
  where csr.id = p_request_id
    and csr.customer_profile_id = v_profile_id
  for update;

  if not found then
    raise exception 'Service request not found';
  end if;

  if v_request.request_type not in ('quote','shipment') then
    raise exception 'This request type cannot enter quote orchestration';
  end if;

  if v_request.status not in ('qualified','matching') then
    raise exception 'Service request is not ready for quote orchestration';
  end if;

  if not exists (
    select 1
    from public.krim_customer_qualification_cases qc
    where qc.id = v_request.qualification_case_id
      and qc.customer_profile_id = v_profile_id
      and qc.status = 'qualified'
  ) then
    raise exception 'A qualified customer request is required before quote orchestration';
  end if;

  select r.id, r.run_number
    into v_run_id, v_run_number
  from public.krim_quote_orchestration_runs r
  where r.booking_request_id = p_request_id
    and r.status in ('queued','running','completed')
  order by r.id desc
  limit 1;

  if v_run_id is not null then
    return pg_catalog.jsonb_build_object(
      'status','already_orchestrated',
      'request_id',p_request_id,
      'orchestration_run_id',v_run_id,
      'run_number',v_run_number
    );
  end if;

  v_run_number := 'QOR-' ||
    pg_catalog.to_char(pg_catalog.clock_timestamp(),'YYYYMMDDHH24MISSMS') || '-' ||
    pg_catalog.upper(pg_catalog.substr(
      pg_catalog.md5(p_request_id::text || pg_catalog.clock_timestamp()::text),1,8
    ));

  insert into public.krim_quote_orchestration_runs(
    booking_request_id,run_number,status,stage,requested_by,
    input_snapshot,result_summary,created_at
  )
  values(
    p_request_id,v_run_number,'queued','pricing',p_verified_user_id,
    pg_catalog.jsonb_build_object(
      'request_id',p_request_id,
      'customer_profile_id',v_profile_id,
      'customer_organization_id',v_org_id,
      'request_type',v_request.request_type,
      'origin_location_id',v_request.origin_location_id,
      'destination_location_id',v_request.destination_location_id,
      'transport_mode_code',v_request.transport_mode_code,
      'cargo_weight',v_request.cargo_weight,
      'cargo_weight_unit',v_request.cargo_weight_unit,
      'requested_service_date',v_request.requested_service_date
    ),
    '{}'::jsonb,
    pg_catalog.now()
  )
  returning id into v_run_id;

  update public.krim_customer_service_requests
  set status = 'matching',
      updated_at = pg_catalog.now()
  where id = p_request_id
    and customer_profile_id = v_profile_id;

  insert into public.krim_audit_events(
    actor_user_id,organization_id,event_type,entity_type,entity_id,
    source,metadata,created_at
  )
  values(
    p_verified_user_id,v_org_id,'customer.quote.requested',
    'customer_service_request',p_request_id::text,'customer_workspace',
    pg_catalog.jsonb_build_object(
      'orchestration_run_id',v_run_id,
      'run_number',v_run_number,
      'request_id',p_request_id
    ),
    pg_catalog.now()
  );

  return pg_catalog.jsonb_build_object(
    'status','queued',
    'request_id',p_request_id,
    'orchestration_run_id',v_run_id,
    'run_number',v_run_number,
    'next_stage','pricing'
  );
end;
$function$;

revoke all on function public.krim_internal_request_customer_quote(bigint,uuid) from public;
revoke all on function public.krim_internal_request_customer_quote(bigint,uuid) from anon;
revoke all on function public.krim_internal_request_customer_quote(bigint,uuid) from authenticated;
grant execute on function public.krim_internal_request_customer_quote(bigint,uuid) to service_role;

commit;
