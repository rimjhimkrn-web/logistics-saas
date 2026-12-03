-- RECONSTRUCTED PROPOSAL ONLY — NOT FOR DIRECT EXECUTION.
-- No Production or Staging changes have been made.
-- Based on Staging function definitions inspected 2026-12-03.
-- Review all dependent object names, privileges, and full migration lineage before use.
-- Helper and RPC must be installed in the same transaction; do not deploy helper alone.
-- The existing shared four-argument helper is intentionally unchanged to preserve
-- dispatch authorization, operations readiness, and partner exception callers.

BEGIN;

CREATE OR REPLACE FUNCTION private.krim_driver_trip_event_authorization_is_current(
  p_shipment_id bigint,
  p_shipment_leg_id bigint,
  p_partner_assignment_id bigint,
  p_partner_organization_id bigint,
  p_driver_assignment_id uuid,
  p_driver_user_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT
    p_driver_user_id IS NOT NULL
    AND p_driver_assignment_id IS NOT NULL
    AND private.krim_leg_dispatch_authorization_is_current(
      p_shipment_id,p_shipment_leg_id,p_partner_assignment_id,p_partner_organization_id
    ) IS TRUE
    AND EXISTS (
      SELECT 1
      FROM public.krim_driver_assignments da
      JOIN public.krim_driver_profiles dp
        ON dp.user_id=da.user_id AND dp.organization_id=da.organization_id
      JOIN public.krim_vehicles vehicle
        ON vehicle.id=da.vehicle_id AND vehicle.organization_id=da.organization_id
      JOIN public.krim_vehicle_driver_bindings vb
        ON vb.driver_user_id=da.user_id AND vb.vehicle_id=da.vehicle_id
       AND vb.organization_id=da.organization_id AND vb.driver_profile_id=dp.id AND vb.status='active'
      JOIN public.krim_organization_members member
        ON member.user_id=da.user_id AND member.organization_id=da.organization_id
       AND lower(member.role)='driver' AND lower(member.status)='active'
      WHERE da.id=p_driver_assignment_id
        AND da.user_id=p_driver_user_id
        AND da.partner_assignment_id=p_partner_assignment_id
        AND da.shipment_id=p_shipment_id
        AND da.shipment_leg_id=p_shipment_leg_id
        AND da.organization_id=p_partner_organization_id
        AND da.status IN ('accepted','pickup_complete','in_transit','exception')
        AND da.accepted_by=da.user_id
        AND da.accepted_at IS NOT NULL
        AND dp.verification_status IN ('verified','approved')
        AND nullif(btrim(dp.licence_number),'') IS NOT NULL
        AND dp.licence_expiry_date>current_date
        AND vehicle.verification_status='verified'
        AND vehicle.operational_status='active'
        AND EXISTS (
          SELECT 1 FROM public.krim_driver_verification_documents doc
          WHERE doc.profile_id=dp.id AND doc.user_id=dp.user_id AND doc.organization_id=dp.organization_id AND doc.document_type='licence_front'
            AND doc.review_status='accepted'
        )
        AND EXISTS (
          SELECT 1 FROM public.krim_driver_verification_documents doc
          WHERE doc.profile_id=dp.id AND doc.user_id=dp.user_id AND doc.organization_id=dp.organization_id AND doc.document_type='licence_back'
            AND doc.review_status='accepted'
        )
        AND EXISTS (
          SELECT 1 FROM public.krim_driver_verification_documents doc
          WHERE doc.profile_id=dp.id AND doc.user_id=dp.user_id AND doc.organization_id=dp.organization_id AND doc.document_type='identity_document'
            AND doc.review_status='accepted'
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.krim_vehicle_document_requirements req
          WHERE req.registration_country_code=vehicle.registration_country_code
            AND lower(req.vehicle_category)=lower(vehicle.vehicle_category)
            AND req.is_required
            AND NOT EXISTS (
              SELECT 1 FROM public.krim_vehicle_documents vd
              WHERE vd.vehicle_id=vehicle.id AND vd.organization_id=vehicle.organization_id AND vd.document_type=req.document_type
                AND vd.review_status='approved'
                AND (vd.expires_at IS NULL OR vd.expires_at>=current_date)
            )
        )
    );
$function$;

-- Restrict helper execution to trusted function owners/service execution only.
REVOKE ALL ON FUNCTION private.krim_driver_trip_event_authorization_is_current(bigint,bigint,bigint,bigint,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.krim_driver_trip_event_authorization_is_current(bigint,bigint,bigint,bigint,uuid,uuid) TO postgres, service_role;


CREATE OR REPLACE FUNCTION public.krim_driver_record_trip_event(p_assignment_id uuid, p_event_type text, p_notes text DEFAULT ''::text)
 RETURNS krim_driver_assignments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
 v_user uuid:=auth.uid();
 v_assignment public.krim_driver_assignments%ROWTYPE;
 v_leg public.krim_shipment_legs%ROWTYPE;
 v_shipment public.krim_shipments%ROWTYPE;
 v_partner_assignment public.krim_shipment_partner_assignments%ROWTYPE;
 v_next_status text; v_tracking_type text; v_partner_event_type text;
 v_event_notes text:=left(btrim(coalesce(p_notes,'')),1000);
 v_transport_mode text;
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION USING errcode='28000',message='Authentication required'; END IF;
 IF p_event_type NOT IN ('pickup','in_transit','exception') THEN
  RAISE EXCEPTION USING errcode='22023',message='Unsupported trip event. Delivery completion is recorded only after authorized POD verification.';
 END IF;
 SELECT a.* INTO v_assignment FROM public.krim_driver_assignments a
 WHERE a.id=p_assignment_id AND a.user_id=v_user
  AND EXISTS(SELECT 1 FROM public.krim_organization_members m WHERE m.user_id=v_user
   AND m.organization_id=a.organization_id AND lower(m.role)='driver' AND lower(m.status)='active')
 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION USING errcode='42501',message='Assignment not found or active driver access is unavailable'; END IF;
 IF v_assignment.status IN ('delivered','cancelled','declined') THEN RAISE EXCEPTION USING errcode='55000',message='This assignment is already closed'; END IF;
 IF v_assignment.shipment_id IS NULL OR v_assignment.shipment_leg_id IS NULL OR v_assignment.partner_assignment_id IS NULL THEN
  RAISE EXCEPTION USING errcode='55000',message='Assignment is not linked to an executable shipment leg';
 END IF;
 SELECT pa.* INTO v_partner_assignment FROM public.krim_shipment_partner_assignments pa
 WHERE pa.id=v_assignment.partner_assignment_id AND pa.shipment_id=v_assignment.shipment_id
  AND pa.partner_organization_id=v_assignment.organization_id AND pa.shipment_leg_id=v_assignment.shipment_leg_id FOR UPDATE;
 IF NOT FOUND OR v_partner_assignment.status NOT IN ('accepted','active') THEN
  RAISE EXCEPTION USING errcode='55000',message='Linked partner assignment is missing, mismatched or no longer commercially active';
 END IF;
 SELECT l.* INTO v_leg FROM public.krim_shipment_legs l
 WHERE l.id=v_assignment.shipment_leg_id AND l.shipment_id=v_assignment.shipment_id FOR UPDATE;
 IF NOT FOUND OR v_leg.status IN ('completed','cancelled','delivered') THEN
  RAISE EXCEPTION USING errcode='55000',message='Linked shipment leg was not found or is already terminal';
 END IF;
 SELECT s.* INTO v_shipment FROM public.krim_shipments s WHERE s.id=v_assignment.shipment_id FOR UPDATE;
 IF NOT FOUND OR v_shipment.status IN ('delivered','closed','cancelled') THEN
  RAISE EXCEPTION USING errcode='55000',message='Shipment is missing or already terminal';
 END IF;
 SELECT tm.code INTO v_transport_mode FROM public.krim_transport_modes tm WHERE tm.id=v_leg.transport_mode_id;
 IF p_event_type IN ('pickup','in_transit') THEN
  IF v_transport_mode IS DISTINCT FROM 'ROAD' THEN RAISE EXCEPTION USING errcode='55000',message='Driver pickup and transit events are restricted to ROAD legs'; END IF;
  IF NOT private.krim_driver_trip_event_authorization_is_current(
    v_shipment.id,v_leg.id,v_partner_assignment.id,v_assignment.organization_id,p_assignment_id,v_user
  ) THEN
   RAISE EXCEPTION USING errcode='55000',message='Current exact-leg dispatch authorization and this exact driver, licence, evidence, vehicle and capacity are required';
  END IF;
 END IF;
 -- Idempotent success is allowed only after revalidating the exact driver,
 -- live dispatch authorization, linked commercial assignment and nonterminal
 -- shipment/leg state above. A stale/revoked authorization cannot be masked.
 IF p_event_type='pickup' AND v_assignment.status IN ('pickup_complete','in_transit','exception')
  AND EXISTS(SELECT 1 FROM public.krim_driver_trip_events e WHERE e.assignment_id=p_assignment_id AND e.user_id=v_user AND e.event_type='pickup') THEN
  RETURN v_assignment;
 END IF;
 IF p_event_type='in_transit' AND v_assignment.status IN ('in_transit','exception')
  AND EXISTS(SELECT 1 FROM public.krim_driver_trip_events e WHERE e.assignment_id=p_assignment_id AND e.user_id=v_user AND e.event_type='in_transit') THEN
  RETURN v_assignment;
 END IF;
 IF p_event_type='pickup' THEN
  IF v_assignment.status<>'accepted' OR v_assignment.accepted_at IS NULL OR v_assignment.accepted_by IS DISTINCT FROM v_user THEN
   RAISE EXCEPTION USING errcode='55000',message='Accept the driver assignment before recording pickup';
  END IF;
  IF v_shipment.status NOT IN ('dispatched','in_transit') OR v_leg.status NOT IN ('assigned','in_transit') THEN
   RAISE EXCEPTION USING errcode='55000',message='Shipment must be dispatched and the linked leg assigned before pickup can be recorded';
  END IF;
  v_next_status:='pickup_complete';v_tracking_type:='picked_up';v_partner_event_type:='picked_up';
 ELSIF p_event_type='in_transit' THEN
  IF v_assignment.status<>'pickup_complete' THEN RAISE EXCEPTION USING errcode='55000',message='Record pickup before transit'; END IF;
  IF v_shipment.status NOT IN ('dispatched','in_transit') OR v_leg.status NOT IN ('assigned','in_transit') THEN
   RAISE EXCEPTION USING errcode='55000',message='Shipment must be dispatched and the linked leg must be executable before transit can be recorded';
  END IF;
  v_next_status:='in_transit';v_tracking_type:='in_transit';v_partner_event_type:='in_transit';
 ELSE
  IF length(v_event_notes)<3 THEN RAISE EXCEPTION USING errcode='22023',message='Please provide details for an exception'; END IF;
  IF v_assignment.status NOT IN ('accepted','pickup_complete','in_transit','exception') THEN
   RAISE EXCEPTION USING errcode='55000',message='Assignment is not active for exception reporting';
  END IF;
  v_next_status:='exception';v_tracking_type:='exception';v_partner_event_type:='exception_reported';
 END IF;
 INSERT INTO public.krim_driver_trip_events(assignment_id,user_id,event_type,notes) VALUES(p_assignment_id,v_user,p_event_type,v_event_notes);
 UPDATE public.krim_driver_assignments SET status=v_next_status,updated_at=pg_catalog.now() WHERE id=p_assignment_id RETURNING * INTO v_assignment;
 IF p_event_type='in_transit' THEN
  UPDATE public.krim_shipment_legs SET status='in_transit',actual_departure=coalesce(actual_departure,pg_catalog.now()),updated_at=pg_catalog.now() WHERE id=v_leg.id;
  UPDATE public.krim_shipments SET status=CASE WHEN status='dispatched' THEN 'in_transit' ELSE status END,updated_at=pg_catalog.now() WHERE id=v_shipment.id;
 END IF;
 INSERT INTO public.krim_tracking_events(shipment_id,shipment_leg_id,event_type,event_time,source_type,source_reference,metadata,partner_organization_id,assignment_id,created_at)
 VALUES(v_shipment.id,v_leg.id,v_tracking_type,pg_catalog.now(),'driver',p_assignment_id::text,
  pg_catalog.jsonb_build_object('driver_user_id',v_user,'driver_assignment_id',p_assignment_id,'partner_assignment_id',v_assignment.partner_assignment_id,'driver_event_type',p_event_type,'notes',v_event_notes,'exact_leg_dispatch_authorization_required',p_event_type IN ('pickup','in_transit')),
  v_assignment.organization_id,v_assignment.partner_assignment_id,pg_catalog.now());
 INSERT INTO public.krim_partner_execution_events(assignment_id,shipment_id,shipment_leg_id,partner_organization_id,event_type,event_time,notes,metadata,created_by,created_at)
 VALUES(v_assignment.partner_assignment_id,v_shipment.id,v_leg.id,v_assignment.organization_id,v_partner_event_type,pg_catalog.now(),nullif(v_event_notes,''),
  pg_catalog.jsonb_build_object('driver_assignment_id',p_assignment_id,'driver_user_id',v_user,'source','driver_trip_event','exact_leg_dispatch_authorization_required',p_event_type IN ('pickup','in_transit')),
  v_user,pg_catalog.now());
 RETURN v_assignment;
END;
$function$


-- Preserve the existing RPC execution contract explicitly; verify these grants
-- against the live catalog immediately before any approved deployment.
REVOKE ALL ON FUNCTION public.krim_driver_record_trip_event(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.krim_driver_record_trip_event(uuid,text,text) TO authenticated, service_role;

COMMIT;

-- POST-DEPLOY VERIFICATION (run separately):
-- 1. Verify owner, SECURITY DEFINER, empty search_path, volatility, and grants.
-- 2. Verify the new private helper is not executable by anon/authenticated.
-- 3. Verify function hashes and all four shared helper callers.
-- 4. Execute JWT tests for exact-driver positive/negative, stale idempotent retry,
--    exception while stale, single-leg, multi-leg, ROAD docs, terminal state,
--    concurrent duplicate events, and transaction rollback.
-- 5. Roll back by restoring the prior exact RPC definition and dropping only the
--    new private helper, after confirming no new callers/dependencies.
