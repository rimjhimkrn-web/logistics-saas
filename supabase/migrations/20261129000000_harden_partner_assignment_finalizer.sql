-- Draft remediation for KRIM partner assignment finalization.
-- Source body was captured read-only from production on 2026-11-29.
-- Apply only after migration-ledger reconciliation and isolated staging behavioural tests.
-- No grants are changed here; verify existing ACLs remain intact after deployment.

CREATE OR REPLACE FUNCTION public.krim_internal_finalize_partner_assignment(p_assignment_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_assignment public.krim_shipment_partner_assignments%rowtype;
  v_shipment public.krim_shipments%rowtype;
  v_commitment public.krim_partner_shipment_capacity_commitments%rowtype;
  v_binding public.krim_capacity_leg_bindings%rowtype;
  v_reservation public.krim_capacity_reservations%rowtype;
  v_opportunity public.krim_partner_opportunities%rowtype;
  v_plan public.krim_shipment_leg_plans%rowtype;
  v_required_legs integer;
  v_ready_legs integer;
begin
  select * into v_assignment
  from public.krim_shipment_partner_assignments
  where id=p_assignment_id
  for update;
  if not found then
    raise exception 'Partner assignment % not found',p_assignment_id;
  end if;

  select * into v_shipment
  from public.krim_shipments
  where id=v_assignment.shipment_id
  for update;
  if not found then
    raise exception 'Shipment % not found',v_assignment.shipment_id;
  end if;

  -- A confirmed physical reservation is mandatory before finalization.
  -- Lock assignment, binding and reservation so expiry/release cannot race this transition.
  if v_assignment.capacity_binding_id is null then
    raise exception 'Assignment % has no capacity binding',v_assignment.id;
  end if;

  select * into v_binding
  from public.krim_capacity_leg_bindings
  where id=v_assignment.capacity_binding_id
  for update;
  if not found then
    raise exception 'Assignment % references a missing capacity binding',v_assignment.id;
  end if;

  if v_binding.status <> 'confirmed'
     or v_binding.reservation_id is null
     or v_binding.shipment_id is distinct from v_assignment.shipment_id
     or v_binding.shipment_leg_id is distinct from v_assignment.shipment_leg_id
     or v_binding.capacity_commitment_id is null
     or v_binding.requested_capacity is null
     or v_binding.requested_capacity <= 0
     or v_binding.bound_capacity is null
     or v_binding.bound_capacity < v_binding.requested_capacity
     or lower(coalesce(v_binding.capacity_unit,'')) <> 'kg' then
    raise exception 'Assignment % capacity binding is not confirmed or does not match its shipment leg',v_assignment.id;
  end if;

  select * into v_reservation
  from public.krim_capacity_reservations
  where id=v_binding.reservation_id
  for update;
  if not found then
    raise exception 'Capacity binding % has no linked reservation',v_binding.id;
  end if;

  if v_reservation.status <> 'confirmed'
     or v_reservation.shipment_id is distinct from v_assignment.shipment_id
     or v_reservation.shipment_leg_id is distinct from v_assignment.shipment_leg_id
     or v_reservation.organization_id is distinct from v_assignment.partner_organization_id
     or v_reservation.capacity_availability_id is distinct from v_binding.capacity_availability_id
     or v_reservation.capacity_commitment_id is distinct from v_binding.capacity_commitment_id
     or v_reservation.requested_capacity is null
     or v_reservation.requested_capacity < v_binding.requested_capacity
     or lower(coalesce(v_reservation.capacity_unit,'')) <> lower(coalesce(v_binding.capacity_unit,'')) then
    raise exception 'Capacity reservation % does not match assignment %, shipment leg and partner',v_reservation.id,v_assignment.id;
  end if;

  if not exists (
    select 1 from public.krim_shipment_legs l
    where l.id=v_assignment.shipment_leg_id
      and l.shipment_id=v_assignment.shipment_id
      and l.partner_organization_id=v_assignment.partner_organization_id
  ) then
    raise exception 'Assignment % shipment leg does not belong to its shipment and partner',v_assignment.id;
  end if;

  -- A finalized retry is read-only. Confirm that its durable relationship
  -- records still exist, but do not invalidate a completed assignment merely
  -- because the original quote's time window has subsequently elapsed.
  if v_shipment.status='assigned'
     and v_assignment.status in ('active','completed') then
    if v_assignment.partner_quote_id is null then
      raise exception 'Finalized assignment % has no partner quote',v_assignment.id;
    end if;

    if not exists (
      select 1
      from public.krim_partner_quotes pq
      where pq.id=v_assignment.partner_quote_id
        and pq.shipment_id=v_assignment.shipment_id
        and pq.partner_organization_id=v_assignment.partner_organization_id
        and pq.status='accepted'
    ) then
      raise exception 'Finalized assignment % has no matching accepted partner quote',v_assignment.id;
    end if;

    if not exists (
      select 1
      from public.krim_partner_shipment_capacity_commitments c
      where c.id=v_binding.capacity_commitment_id
        and c.assignment_id=v_assignment.id
        and c.partner_organization_id=v_assignment.partner_organization_id
        and c.status='committed'
        and lower(coalesce(c.capacity_unit,''))='kg'
        and c.committed_quantity > 0
        and c.committed_quantity >= coalesce(v_shipment.total_weight_kg,0)
    ) then
      raise exception 'Finalized assignment % has no matching valid capacity commitment',v_assignment.id;
    end if;

    return jsonb_build_object(
      'assigned',true,'idempotent',true,
      'assignment_id',v_assignment.id,
      'shipment_id',v_shipment.id,
      'shipment_number',v_shipment.shipment_number,
      'status','assigned',
      'partner_organization_id',v_assignment.partner_organization_id,
      'next_step','dispatch'
    );
  end if;

  if v_shipment.status <> 'confirmed' then
    raise exception 'Shipment % must be confirmed before partner assignment; current status %',v_shipment.id,v_shipment.status;
  end if;

  if v_assignment.status <> 'accepted' then
    raise exception 'Partner assignment % must be accepted; current status %',v_assignment.id,v_assignment.status;
  end if;

  if v_assignment.partner_quote_id is null then
    raise exception 'Accepted assignment % has no partner quote',v_assignment.id;
  end if;

  select * into v_commitment
  from public.krim_partner_shipment_capacity_commitments
  where assignment_id=v_assignment.id
  for update;
  if not found then
    raise exception 'Assignment % has no capacity commitment',v_assignment.id;
  end if;

  if v_commitment.id is distinct from v_binding.capacity_commitment_id
     or v_commitment.partner_organization_id is distinct from v_assignment.partner_organization_id
     or v_commitment.status <> 'committed'
     or lower(coalesce(v_commitment.capacity_unit,'')) <> 'kg'
     or v_commitment.committed_quantity is null
     or v_commitment.committed_quantity <= 0
     or v_commitment.committed_quantity < coalesce(v_shipment.total_weight_kg,0)
     or (v_commitment.valid_until is not null and v_commitment.valid_until <= now()) then
    raise exception 'Assignment % capacity commitment is invalid, insufficient, or expired',v_assignment.id;
  end if;

  -- Bind finalization to the exact accepted quote, shipment, partner and
  -- opportunity. A newer unrelated opportunity must never be awarded.
  select o.* into v_opportunity
  from public.krim_partner_opportunities o
  join public.krim_partner_quotes pq on pq.opportunity_id=o.id
  where pq.id=v_assignment.partner_quote_id
    and pq.shipment_id=v_assignment.shipment_id
    and pq.partner_organization_id=v_assignment.partner_organization_id
    and pq.status='accepted'
    and (pq.valid_until is null or pq.valid_until > now())
    and (pq.shipment_leg_id is null or pq.shipment_leg_id=v_assignment.shipment_leg_id)
    and o.shipment_id=v_assignment.shipment_id
    and o.status not in ('cancelled','expired')
    and (o.shipment_leg_id is null or o.shipment_leg_id=v_assignment.shipment_leg_id)
  for update of o,pq;

  if not found then
    raise exception 'Assignment % has no matching active opportunity for its accepted quote',v_assignment.id;
  end if;

  if v_assignment.shipment_leg_id is not null then
    if not private.krim_partner_capability_covers_shipment_leg(
      v_assignment.partner_organization_id,v_assignment.shipment_leg_id
    ) then
      raise exception 'Partner capability does not cover assignment leg %',v_assignment.shipment_leg_id;
    end if;
  elsif not private.krim_partner_capability_covers_shipment(
    v_assignment.partner_organization_id,v_assignment.shipment_id
  ) then
    raise exception 'Partner capability does not cover shipment %',v_assignment.shipment_id;
  end if;

  select * into v_plan
  from public.krim_shipment_leg_plans
  where shipment_id=v_assignment.shipment_id
    and status='active'
    and total_legs>1
  order by plan_version desc
  limit 1
  for update;

  if found then
    if v_assignment.shipment_leg_id is null then
      raise exception 'Multi-leg assignment % is not bound to an exact shipment leg',v_assignment.id;
    end if;

    if not exists (
      select 1
      from public.krim_shipment_leg_plan_items pi
      join public.krim_shipment_legs l
        on l.leg_plan_item_id=pi.id
       and l.shipment_id=v_assignment.shipment_id
      where pi.plan_id=v_plan.id
        and l.id=v_assignment.shipment_leg_id
    ) then
      raise exception 'Assignment % leg is not part of active plan %',v_assignment.id,v_plan.id;
    end if;

    update public.krim_shipment_partner_assignments
    set status='active',accepted_at=coalesce(accepted_at,now()),updated_at=now()
    where id=v_assignment.id
    returning * into v_assignment;

    update public.krim_shipment_legs
    set partner_organization_id=v_assignment.partner_organization_id,
        assignment_status='active',
        status='assigned',
        updated_at=now()
    where id=v_assignment.shipment_leg_id
      and shipment_id=v_assignment.shipment_id;

    if not found then
      raise exception 'Multi-leg assignment % references a missing shipment leg',v_assignment.id;
    end if;

    select count(*)::integer into v_required_legs
    from public.krim_shipment_leg_plan_items
    where plan_id=v_plan.id;

    if v_required_legs<>v_plan.total_legs then
      raise exception 'Active route plan % has an inconsistent leg count',v_plan.id;
    end if;

    select count(distinct pi.id)::integer into v_ready_legs
    from public.krim_shipment_leg_plan_items pi
    join public.krim_shipment_legs l
      on l.leg_plan_item_id=pi.id
     and l.shipment_id=v_assignment.shipment_id
    join public.krim_shipment_partner_assignments a
      on a.shipment_leg_id=l.id
     and a.shipment_id=l.shipment_id
     and a.partner_organization_id=l.partner_organization_id
     and a.status in ('active','completed')
    join public.krim_partner_quotes pq
      on pq.id=a.partner_quote_id
     and pq.shipment_id=a.shipment_id
     and pq.partner_organization_id=a.partner_organization_id
     and pq.status='accepted'
     and (pq.valid_until is null or pq.valid_until > now())
     and (pq.shipment_leg_id is null or pq.shipment_leg_id=l.id)
    join public.krim_partner_opportunities o
      on o.id=pq.opportunity_id
     and o.shipment_id=a.shipment_id
     and o.status not in ('cancelled','expired')
     and (o.shipment_leg_id is null or o.shipment_leg_id=l.id)
    join public.krim_partner_shipment_capacity_commitments c
      on c.assignment_id=a.id
     and c.partner_organization_id=a.partner_organization_id
     and c.status='committed'
     and lower(coalesce(c.capacity_unit,''))='kg'
     and c.committed_quantity > 0
     and c.committed_quantity >= coalesce(v_shipment.total_weight_kg,0)
     and (c.valid_until is null or c.valid_until > now())
    join public.krim_capacity_leg_bindings b
      on b.id=a.capacity_binding_id
     and b.shipment_id=a.shipment_id
     and b.shipment_leg_id=a.shipment_leg_id
     and b.status='confirmed'
     and b.capacity_commitment_id=c.id
     and b.requested_capacity > 0
     and b.bound_capacity >= b.requested_capacity
     and lower(coalesce(b.capacity_unit,''))='kg'
    join public.krim_capacity_reservations r
      on r.id=b.reservation_id
     and r.shipment_id=a.shipment_id
     and r.shipment_leg_id=a.shipment_leg_id
     and r.organization_id=a.partner_organization_id
     and r.capacity_availability_id=b.capacity_availability_id
     and r.capacity_commitment_id=c.id
     and r.requested_capacity >= b.requested_capacity
     and lower(coalesce(r.capacity_unit,''))='kg'
     and r.status='confirmed'
    where pi.plan_id=v_plan.id
      and private.krim_partner_capability_covers_shipment_leg(a.partner_organization_id,l.id);

    if v_ready_legs=v_required_legs then
      update public.krim_shipments
      set status='assigned',updated_at=now()
      where id=v_shipment.id;

      insert into public.krim_audit_events
        (actor_user_id,organization_id,event_type,entity_type,entity_id,source,metadata,previous_state,new_state,created_at)
      values
        (null,v_shipment.customer_organization_id,'shipment.partner_assigned','shipment',v_shipment.id::text,'partner_network',
         jsonb_build_object('multi_leg_plan_id',v_plan.id,'assigned_legs',v_ready_legs,'required_legs',v_required_legs),
         jsonb_build_object('status','confirmed'),jsonb_build_object('status','assigned'),now());

      return jsonb_build_object(
        'assigned',true,'partial',false,'multi_leg',true,
        'shipment_id',v_shipment.id,'shipment_number',v_shipment.shipment_number,
        'status','assigned','assigned_legs',v_ready_legs,'required_legs',v_required_legs,
        'next_step','dispatch_first_ready_leg'
      );
    end if;

    insert into public.krim_audit_events
      (actor_user_id,organization_id,event_type,entity_type,entity_id,source,metadata,previous_state,new_state,created_at)
    values
      (null,v_shipment.customer_organization_id,'shipment.partner_leg_assigned','shipment_leg',v_assignment.shipment_leg_id::text,'partner_network',
       jsonb_build_object('assignment_id',v_assignment.id,'multi_leg_plan_id',v_plan.id,
         'assigned_legs',v_ready_legs,'required_legs',v_required_legs),
       jsonb_build_object('assignment_status','accepted'),jsonb_build_object('assignment_status','active'),now());

    return jsonb_build_object(
      'assigned',false,'partial',true,'multi_leg',true,
      'assignment_id',v_assignment.id,'shipment_id',v_shipment.id,
      'status',v_shipment.status,'assigned_legs',v_ready_legs,'required_legs',v_required_legs,
      'next_step','source_and_confirm_remaining_legs'
    );
  end if;

  update public.krim_partner_opportunities
  set status='awarded',
      awarded_partner_organization_id=v_assignment.partner_organization_id,
      awarded_at=coalesce(awarded_at,now()),
      updated_at=now()
  where id=v_opportunity.id;

  update public.krim_shipment_partner_assignments
  set status='active',accepted_at=coalesce(accepted_at,now()),updated_at=now()
  where id=v_assignment.id;

  update public.krim_shipments
  set status='assigned',updated_at=now()
  where id=v_shipment.id;

  insert into public.krim_audit_events
    (actor_user_id,organization_id,event_type,entity_type,entity_id,source,metadata,previous_state,new_state,created_at)
  values
    (null,v_shipment.customer_organization_id,'shipment.partner_assigned','shipment',v_shipment.id::text,'partner_network',
     jsonb_build_object('assignment_id',v_assignment.id,'partner_organization_id',v_assignment.partner_organization_id,
       'partner_quote_id',v_assignment.partner_quote_id,'capacity_commitment_id',v_commitment.id,
       'opportunity_id',v_opportunity.id),
     jsonb_build_object('status','confirmed'),jsonb_build_object('status','assigned',
       'partner_organization_id',v_assignment.partner_organization_id),now());

  return jsonb_build_object(
    'assigned',true,'idempotent',false,'assignment_id',v_assignment.id,
    'shipment_id',v_shipment.id,'shipment_number',v_shipment.shipment_number,
    'status','assigned','partner_organization_id',v_assignment.partner_organization_id,
    'capacity_commitment_id',v_commitment.id,'next_step','dispatch'
  );
end;
$function$;

-- Intentionally preserve existing ACLs. Compare pg_proc.proacl before and
-- after deployment, and verify EXECUTE remains limited to intended callers.
