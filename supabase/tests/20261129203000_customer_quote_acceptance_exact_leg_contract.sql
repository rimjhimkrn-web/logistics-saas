-- Customer quote acceptance exact-leg definition contract.
-- Run only after the forward-only acceptance RPC migration is applied to
-- a disposable database. This is not a behavioural integration suite.
BEGIN;
DO $$
DECLARE
  v_def text;
BEGIN
  SELECT pg_get_functiondef(
    'public.krim_accept_global_quote(bigint)'::regprocedure
  ) INTO v_def;

  IF position('krim_partner_capability_covers_shipment_leg' IN v_def)=0 THEN
    RAISE EXCEPTION 'Customer acceptance must call the exact-leg capability helper';
  END IF;
  IF position('pq.shipment_leg_id = a.shipment_leg_id' IN v_def)=0 THEN
    RAISE EXCEPTION 'Provider quote must match the assignment shipment leg';
  END IF;
  IF position('krim_shipment_leg_plan_items' IN v_def)=0 THEN
    RAISE EXCEPTION 'Acceptance must verify membership in the active multi-leg plan';
  END IF;
  IF position('krim_partner_capability_covers_shipment(o.id, v_shipment.id)' IN v_def)>0 THEN
    RAISE EXCEPTION 'Shipment-wide capability helper must not authorize a leg-bound assignment';
  END IF;
END $$;
ROLLBACK;

-- Behavioural fixtures still required; see the paired remediation note.
