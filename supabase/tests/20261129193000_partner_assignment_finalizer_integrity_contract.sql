-- KRIM assignment-finalizer regression contract
-- Run only against a disposable database with the matching KRIM schema.
-- These are definition-level guard assertions; they do NOT replace behavioural
-- tests with fixture shipments, quotes, assignments, legs and commitments.

begin;

do $$
declare
  v_def text;
begin
  select pg_get_functiondef('public.krim_internal_finalize_partner_assignment(bigint)'::regprocedure)
    into v_def;

  if position('SECURITY DEFINER' in v_def)=0 or position('SET search_path TO' in v_def)=0 then
    raise exception 'Finalizer security-definer/search_path contract missing';
  end if;

  -- These assertions are expected to fail against the currently deployed
  -- function until the remediation migration is applied.
  if position('capacity_unit' in v_def)=0 then
    raise exception 'Missing commitment unit validation';
  end if;
  if position('committed_quantity' in v_def)=0 then
    raise exception 'Missing commitment quantity validation';
  end if;
  if position('valid_until' in v_def)=0 then
    raise exception 'Missing commitment expiry validation';
  end if;
  if position('krim_partner_capability_covers_shipment_leg' in v_def)=0 then
    raise exception 'Missing exact-leg capability validation';
  end if;
  if position('pq.opportunity_id' in v_def)=0 then
    raise exception 'Missing accepted quote to opportunity binding';
  end if;

  if position('capacity_binding_id' in v_def)=0 then
    raise exception 'Missing physical capacity binding guard';
  end if;
  if position('krim_capacity_reservations' in v_def)=0 then
    raise exception 'Missing confirmed physical reservation guard';
  end if;
  if position('capacity_availability_id' in v_def)=0 then
    raise exception 'Missing capacity availability identity guard';
  end if;

  if position('capacity_commitment_id' in v_def)=0 then
    raise exception 'Missing binding-to-commitment relationship guard';
  end if;
  if position('bound_capacity' in v_def)=0 then
    raise exception 'Missing confirmed bound-capacity sufficiency guard';
  end if;

  if position('c.id=v_binding.capacity_commitment_id' in v_def)=0 then
    raise exception 'Finalized retry is not tied to the binding commitment';
  end if;
end $$;

rollback;

-- Required behavioural suite before deployment:
-- 1. Reject missing, wrong-partner, non-committed, non-kg, zero, insufficient,
--    and expired commitment rows.
-- 2. Reject stale/withdrawn/expired provider quote and mismatched shipment,
--    partner, opportunity, or leg.
-- 3. Reject leg capability mismatch for mode, endpoints, country, weight,
--    verification, or effective dates.
-- 4. Multi-leg readiness counts only each exact plan item/leg with a current
--    accepted assignment, valid commitment, and exact-leg capability.
-- 5. Idempotent retry succeeds only after the same integrity checks; repeated
--    invocation creates no duplicate audit event or state transition.
-- 6. Concurrent finalization serializes on assignment and shipment rows.
-- 7. Failure rolls back all assignment, leg, shipment, opportunity and audit
--    changes.
