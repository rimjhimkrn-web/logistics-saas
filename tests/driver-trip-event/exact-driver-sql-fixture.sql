-- Disposable PostgreSQL contract fixture for the reconstructed exact-driver helper.
-- No KRIM Production/Staging connection or data is used.
CREATE SCHEMA auth;
CREATE SCHEMA private;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role; END IF;
END $$;

CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $uid$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $uid$;

CREATE TABLE public.krim_driver_assignments (
 id uuid PRIMARY KEY, user_id uuid NOT NULL, organization_id bigint NOT NULL,
 shipment_id bigint, shipment_leg_id bigint, partner_assignment_id bigint,
 vehicle_id uuid, status text NOT NULL, accepted_by uuid, accepted_at timestamptz, updated_at timestamptz DEFAULT now()
);
CREATE TABLE public.krim_driver_profiles (
 id uuid PRIMARY KEY, user_id uuid NOT NULL, organization_id bigint NOT NULL,
 verification_status text NOT NULL, licence_number text NOT NULL, licence_expiry_date date
);
CREATE TABLE public.krim_vehicles (
 id uuid PRIMARY KEY, organization_id bigint NOT NULL, verification_status text NOT NULL,
 operational_status text NOT NULL, registration_country_code text NOT NULL, vehicle_category text NOT NULL
);
CREATE TABLE public.krim_vehicle_driver_bindings (
 driver_user_id uuid NOT NULL, vehicle_id uuid NOT NULL, organization_id bigint NOT NULL,
 driver_profile_id uuid NOT NULL, status text NOT NULL
);
CREATE TABLE public.krim_organization_members (
 user_id uuid NOT NULL, organization_id bigint NOT NULL, role text NOT NULL, status text NOT NULL
);
CREATE TABLE public.krim_driver_verification_documents (
 profile_id uuid NOT NULL, user_id uuid NOT NULL, organization_id bigint NOT NULL,
 document_type text NOT NULL, review_status text NOT NULL
);
CREATE TABLE public.krim_vehicle_document_requirements (
 registration_country_code text NOT NULL, vehicle_category text NOT NULL,
 is_required boolean NOT NULL, document_type text NOT NULL
);
CREATE TABLE public.krim_vehicle_documents (
 vehicle_id uuid NOT NULL, organization_id bigint NOT NULL, document_type text NOT NULL,
 review_status text NOT NULL, expires_at date
);

CREATE TABLE public.test_dispatch_authorization(shipment_id bigint,leg_id bigint,partner_assignment_id bigint,partner_org_id bigint,allowed boolean NOT NULL);
CREATE FUNCTION private.krim_leg_dispatch_authorization_is_current(p_shipment_id bigint,p_leg_id bigint,p_partner_assignment_id bigint,p_partner_org_id bigint)
RETURNS boolean LANGUAGE sql STABLE AS $authz$ SELECT coalesce((SELECT allowed FROM public.test_dispatch_authorization WHERE shipment_id=p_shipment_id AND leg_id=p_leg_id AND partner_assignment_id=p_partner_assignment_id AND partner_org_id=p_partner_org_id),false) $authz$;

-- Minimal row types needed to compile the paired public RPC proposal.
CREATE TABLE public.krim_shipment_legs(id bigint,shipment_id bigint,status text,transport_mode_id bigint,actual_departure timestamptz,updated_at timestamptz);
CREATE TABLE public.krim_shipments(id bigint,status text,updated_at timestamptz);
CREATE TABLE public.krim_shipment_partner_assignments(id bigint,shipment_id bigint,partner_organization_id bigint,shipment_leg_id bigint,status text);
CREATE TABLE public.krim_transport_modes(id bigint,code text);
CREATE TABLE public.krim_driver_trip_events(assignment_id uuid,user_id uuid,event_type text,notes text);
CREATE TABLE public.krim_tracking_events(shipment_id bigint,shipment_leg_id bigint,event_type text,event_time timestamptz,source_type text,source_reference text,metadata jsonb,partner_organization_id bigint,assignment_id bigint,created_at timestamptz);
CREATE TABLE public.krim_partner_execution_events(assignment_id bigint,shipment_id bigint,shipment_leg_id bigint,partner_organization_id bigint,event_type text,event_time timestamptz,notes text,metadata jsonb,created_by uuid,created_at timestamptz);

\ir ../../docs/proposals/KRIM-P0-DRIVER-TRIP-EVENT-EXACT-DRIVER-AUTHORIZATION-REMEDIATION-2026-12-03.sql

INSERT INTO public.krim_driver_profiles VALUES
 ('00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000001',500,'verified','LIC-A',current_date+30),
 ('00000000-0000-0000-0000-000000000102','00000000-0000-0000-0000-000000000002',500,'verified','LIC-B',current_date+30);
INSERT INTO public.krim_vehicles VALUES
 ('00000000-0000-0000-0000-000000000201',500,'verified','active','IN','truck'),
 ('00000000-0000-0000-0000-000000000202',500,'verified','active','IN','truck');
INSERT INTO public.krim_driver_assignments VALUES
 ('00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000001',500,100,1000,10,'00000000-0000-0000-0000-000000000201','accepted','00000000-0000-0000-0000-000000000001',now()),
 ('00000000-0000-0000-0000-000000000302','00000000-0000-0000-0000-000000000002',500,100,1000,10,'00000000-0000-0000-0000-000000000202','accepted','00000000-0000-0000-0000-000000000002',now());
INSERT INTO public.krim_organization_members VALUES
 ('00000000-0000-0000-0000-000000000001',500,'driver','active'),
 ('00000000-0000-0000-0000-000000000002',500,'driver','active');
INSERT INTO public.krim_vehicle_driver_bindings VALUES
 ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000201',500,'00000000-0000-0000-0000-000000000101','active'),
 ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000202',500,'00000000-0000-0000-0000-000000000102','active');
INSERT INTO public.krim_driver_verification_documents
SELECT profile_id,user_id,500,doc,'accepted'
FROM (VALUES
 ('00000000-0000-0000-0000-000000000101'::uuid,'00000000-0000-0000-0000-000000000001'::uuid),
 ('00000000-0000-0000-0000-000000000102'::uuid,'00000000-0000-0000-0000-000000000002'::uuid)
) p(profile_id,user_id)
CROSS JOIN (VALUES('licence_front'),('licence_back'),('identity_document')) d(doc);
INSERT INTO public.test_dispatch_authorization VALUES(100,1000,10,500,true);

DO $$
DECLARE ok boolean;
BEGIN
 SELECT private.krim_driver_trip_event_authorization_is_current(
  100,1000,10,500,'00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000001'
 ) INTO ok;
 IF ok IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAIL: exact assigned driver should pass'; END IF;

 SELECT private.krim_driver_trip_event_authorization_is_current(
  100,1000,10,500,'00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000002'
 ) INTO ok;
 IF ok IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL: another driver must not satisfy exact assignment'; END IF;

 UPDATE public.krim_driver_verification_documents SET review_status='rejected'
 WHERE profile_id='00000000-0000-0000-0000-000000000101' AND document_type='licence_front';
 SELECT private.krim_driver_trip_event_authorization_is_current(
  100,1000,10,500,'00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000001'
 ) INTO ok;
 IF ok IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL: rejected driver evidence must fail'; END IF;

 UPDATE public.krim_driver_verification_documents SET review_status='accepted'
 WHERE profile_id='00000000-0000-0000-0000-000000000101' AND document_type='licence_front';
 UPDATE public.krim_vehicle_driver_bindings SET status='revoked'
 WHERE driver_user_id='00000000-0000-0000-0000-000000000001';
 SELECT private.krim_driver_trip_event_authorization_is_current(
  100,1000,10,500,'00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000001'
 ) INTO ok;
 IF ok IS DISTINCT FROM false THEN RAISE EXCEPTION 'FAIL: revoked vehicle binding must fail'; END IF;
 RAISE NOTICE 'PASS: exact driver accepted; cross-driver substitution, rejected licence evidence and revoked vehicle binding denied.';
END $$;

-- Exercise the public RPC for fresh authorization, stale duplicate retry, and
-- exception reporting while dispatch authorization is stale.
UPDATE public.krim_vehicle_driver_bindings SET status='active'
WHERE driver_user_id='00000000-0000-0000-0000-000000000001';
UPDATE public.test_dispatch_authorization SET allowed=true WHERE shipment_id=100 AND leg_id=1000 AND partner_assignment_id=10 AND partner_org_id=500;
INSERT INTO public.krim_shipment_partner_assignments VALUES(10,100,500,1000,'accepted');
INSERT INTO public.krim_shipment_legs VALUES(1000,100,'assigned',1,NULL,now());
INSERT INTO public.krim_shipments VALUES(100,'dispatched',now());
INSERT INTO public.krim_transport_modes VALUES(1,'ROAD');
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false);

DO $$
DECLARE caught boolean:=false; n integer; st text;
BEGIN
  PERFORM public.krim_driver_record_trip_event(
    '00000000-0000-0000-0000-000000000301','pickup','fixture pickup'
  );
  SELECT count(*) INTO n FROM public.krim_driver_trip_events WHERE event_type='pickup';
  IF n<>1 THEN RAISE EXCEPTION 'FAIL: first pickup event should be recorded exactly once'; END IF;

  PERFORM public.krim_driver_record_trip_event(
    '00000000-0000-0000-0000-000000000301','in_transit','fixture transit'
  );
  SELECT count(*) INTO n FROM public.krim_driver_trip_events WHERE event_type='in_transit';
  SELECT status INTO st FROM public.krim_driver_assignments
   WHERE id='00000000-0000-0000-0000-000000000301';
  IF n<>1 OR st<>'in_transit' THEN
    RAISE EXCEPTION 'FAIL: authorized transit event should advance assignment exactly once';
  END IF;

  UPDATE public.test_dispatch_authorization SET allowed=false
  WHERE shipment_id=100 AND leg_id=1000 AND partner_assignment_id=10 AND partner_org_id=500;
  BEGIN
    PERFORM public.krim_driver_record_trip_event(
      '00000000-0000-0000-0000-000000000301','pickup','stale duplicate'
    );
  EXCEPTION WHEN SQLSTATE '55000' THEN caught:=true;
  END;
  IF NOT caught THEN RAISE EXCEPTION 'FAIL: stale duplicate pickup must not return idempotent success'; END IF;
  SELECT count(*) INTO n FROM public.krim_driver_trip_events WHERE event_type='pickup';
  IF n<>1 THEN RAISE EXCEPTION 'FAIL: stale duplicate must not create a second pickup event'; END IF;

  caught:=false;
  BEGIN
    PERFORM public.krim_driver_record_trip_event(
      '00000000-0000-0000-0000-000000000301','in_transit','stale transit retry'
    );
  EXCEPTION WHEN SQLSTATE '55000' THEN caught:=true;
  END;
  IF NOT caught THEN RAISE EXCEPTION 'FAIL: stale duplicate transit must not return idempotent success'; END IF;
  SELECT count(*) INTO n FROM public.krim_driver_trip_events WHERE event_type='in_transit';
  IF n<>1 THEN RAISE EXCEPTION 'FAIL: stale transit retry must not create a second event'; END IF;

  -- Exception reporting is deliberately not blocked by stale dispatch/capacity.
  PERFORM public.krim_driver_record_trip_event(
    '00000000-0000-0000-0000-000000000301','exception','vehicle issue reported'
  );
  SELECT count(*) INTO n FROM public.krim_driver_trip_events WHERE event_type='exception';
  SELECT status INTO st FROM public.krim_driver_assignments
   WHERE id='00000000-0000-0000-0000-000000000301';
  IF n<>1 OR st<>'exception' THEN
    RAISE EXCEPTION 'FAIL: exception should remain reportable while dispatch authorization is stale';
  END IF;
  RAISE NOTICE 'PASS: public RPC records authorized pickup once, rejects stale duplicate retry, and permits driver exception reporting while dispatch is stale.';
END $$;
