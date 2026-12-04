-- Synthetic contract model for the proposed atomic KRIM shipment-creation API.
-- NOT the live KRIM schema, live RPC, or a production authorization test.
-- Runs in a disposable PostgreSQL 17 service and rolls all test objects back.
\set ON_ERROR_STOP on
BEGIN;

CREATE ROLE krim_test_customer NOLOGIN;
CREATE ROLE krim_test_partner NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA krim_test;

CREATE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

CREATE TABLE krim_test.organizations(
 id uuid PRIMARY KEY, org_type text NOT NULL, status text NOT NULL
);
CREATE TABLE krim_test.memberships(
 user_id uuid NOT NULL, org_id uuid NOT NULL REFERENCES krim_test.organizations(id), active boolean NOT NULL,
 can_create boolean NOT NULL, PRIMARY KEY(user_id,org_id)
);
CREATE TABLE krim_test.markets(id uuid PRIMARY KEY, country_code text NOT NULL, operational boolean NOT NULL);
CREATE TABLE krim_test.locations(
 id uuid PRIMARY KEY, market_id uuid NOT NULL REFERENCES krim_test.markets(id), is_active boolean NOT NULL
);
CREATE TABLE krim_test.corridors(
 origin_location_id uuid NOT NULL REFERENCES krim_test.locations(id),
 destination_location_id uuid NOT NULL REFERENCES krim_test.locations(id),
 active boolean NOT NULL, PRIMARY KEY(origin_location_id,destination_location_id)
);
CREATE TABLE krim_test.corridor_dossiers(
 origin_location_id uuid NOT NULL, destination_location_id uuid NOT NULL, mode text NOT NULL,
 approved boolean NOT NULL, controls_current boolean NOT NULL,
 PRIMARY KEY(origin_location_id,destination_location_id,mode),
 FOREIGN KEY(origin_location_id,destination_location_id)
 REFERENCES krim_test.corridors(origin_location_id,destination_location_id)
);
CREATE TABLE krim_test.shipments(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 customer_org_id uuid NOT NULL REFERENCES krim_test.organizations(id),
 booking_request_id uuid NOT NULL,
 payload_hash text NOT NULL,
 origin_location_id uuid NOT NULL REFERENCES krim_test.locations(id),
 destination_location_id uuid NOT NULL REFERENCES krim_test.locations(id),
 requested_transport_mode text NOT NULL,
 requested_route_type text NOT NULL,
 total_weight_kg numeric NOT NULL CHECK(total_weight_kg>0),
 status text NOT NULL DEFAULT 'draft',
 route_plan_state text NOT NULL DEFAULT 'ready',
 created_by uuid NOT NULL,
 UNIQUE(customer_org_id,booking_request_id)
);
CREATE TABLE krim_test.shipment_legs(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 shipment_id uuid NOT NULL REFERENCES krim_test.shipments(id),
 sequence_no integer NOT NULL,
 mode text NOT NULL,
 UNIQUE(shipment_id,sequence_no)
);
CREATE TABLE krim_test.events(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 shipment_id uuid NOT NULL REFERENCES krim_test.shipments(id),
 event_type text NOT NULL,
 UNIQUE(shipment_id,event_type)
);

CREATE FUNCTION krim_test.guard_shipment_before_write() RETURNS trigger
LANGUAGE plpgsql SET search_path=''
AS $$
DECLARE om uuid; dm uuid; corridor_ok boolean; dossier_ok boolean;
BEGIN
 IF NEW.requested_transport_mode IS NULL OR NEW.requested_transport_mode='' THEN
   RAISE EXCEPTION 'transport mode required before insert';
 END IF;
 IF NEW.requested_route_type IS NULL OR NEW.requested_route_type='' THEN
   RAISE EXCEPTION 'route type required before insert';
 END IF;
 SELECT l.market_id INTO om FROM krim_test.locations l WHERE l.id=NEW.origin_location_id AND l.is_active;
 SELECT l.market_id INTO dm FROM krim_test.locations l WHERE l.id=NEW.destination_location_id AND l.is_active;
 IF om IS NULL OR dm IS NULL THEN RAISE EXCEPTION 'active origin and destination required'; END IF;
 IF NOT (SELECT operational FROM krim_test.markets WHERE id=om)
 OR NOT (SELECT operational FROM krim_test.markets WHERE id=dm) THEN
   RAISE EXCEPTION 'origin and destination markets must be operational';
 END IF;
 SELECT EXISTS(SELECT 1 FROM krim_test.corridors c WHERE c.origin_location_id=NEW.origin_location_id
   AND c.destination_location_id=NEW.destination_location_id AND c.active) INTO corridor_ok;
 SELECT EXISTS(SELECT 1 FROM krim_test.corridor_dossiers d WHERE d.origin_location_id=NEW.origin_location_id
   AND d.destination_location_id=NEW.destination_location_id AND d.mode=NEW.requested_transport_mode
   AND d.approved AND d.controls_current) INTO dossier_ok;
 IF NOT corridor_ok OR NOT dossier_ok THEN RAISE EXCEPTION 'exact active corridor and approved current mode dossier required'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER shipment_gate BEFORE INSERT ON krim_test.shipments
FOR EACH ROW EXECUTE FUNCTION krim_test.guard_shipment_before_write();

CREATE FUNCTION krim_test.create_initial_leg_and_event() RETURNS trigger
LANGUAGE plpgsql SET search_path=''
AS $$
BEGIN
 IF NEW.requested_transport_mode IN ('ROAD','RAIL','OCEAN','AIR','WAREHOUSE') THEN
   INSERT INTO krim_test.shipment_legs(shipment_id,sequence_no,mode)
   VALUES(NEW.id,1,NEW.requested_transport_mode);
 ELSIF NEW.requested_transport_mode IN ('MULTIMODAL','SPECIALIST') THEN
   UPDATE krim_test.shipments SET route_plan_state='planning' WHERE id=NEW.id;
 ELSE
   RAISE EXCEPTION 'unsupported transport mode';
 END IF;
 INSERT INTO krim_test.events(shipment_id,event_type) VALUES(NEW.id,'shipment.created');
 RETURN NEW;
END $$;
CREATE TRIGGER shipment_after_insert AFTER INSERT ON krim_test.shipments
FOR EACH ROW EXECUTE FUNCTION krim_test.create_initial_leg_and_event();

CREATE FUNCTION krim_test.create_shipment_idempotent(
 p_org uuid,p_booking uuid,p_origin uuid,p_destination uuid,p_mode text,p_route_type text,p_weight numeric,p_goods text
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE actor uuid; old_id uuid; old_hash text; new_hash text; result_id uuid;
BEGIN
 actor:=auth.uid();
 IF actor IS NULL THEN RAISE EXCEPTION 'authentication required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM krim_test.memberships m JOIN krim_test.organizations o ON o.id=m.org_id
   WHERE m.user_id=actor AND m.org_id=p_org AND m.active AND m.can_create
   AND o.org_type IN('customer','shipper') AND o.status='active') THEN
   RAISE EXCEPTION 'active customer/shipper membership and shipment.create required';
 END IF;
 IF p_weight IS NULL OR p_weight<=0 OR p_weight::text IN('NaN','Infinity','-Infinity') THEN
   RAISE EXCEPTION 'weight must be finite and positive';
 END IF;
 IF p_mode NOT IN('ROAD','RAIL','OCEAN','AIR','WAREHOUSE','MULTIMODAL','SPECIALIST') THEN
   RAISE EXCEPTION 'unsupported transport mode';
 END IF;
 IF p_route_type NOT IN('domestic','international','multimodal','specialist') THEN
   RAISE EXCEPTION 'unsupported route type';
 END IF;
 IF p_booking IS NULL THEN RAISE EXCEPTION 'booking request UUID required'; END IF;
 new_hash:=md5(jsonb_build_object('origin',p_origin,'destination',p_destination,'mode',p_mode,
   'route_type',p_route_type,'weight',p_weight,'goods',p_goods)::text);
 PERFORM pg_advisory_xact_lock(hashtextextended(p_org::text||':'||p_booking::text,0));
 SELECT s.id,s.payload_hash INTO old_id,old_hash FROM krim_test.shipments s
 WHERE s.customer_org_id=p_org AND s.booking_request_id=p_booking FOR UPDATE;
 IF old_id IS NOT NULL THEN
   IF old_hash<>new_hash THEN RAISE EXCEPTION 'booking UUID reused with changed payload'; END IF;
   RETURN old_id;
 END IF;
 INSERT INTO krim_test.shipments(customer_org_id,booking_request_id,payload_hash,origin_location_id,
   destination_location_id,requested_transport_mode,requested_route_type,total_weight_kg,created_by)
 VALUES(p_org,p_booking,new_hash,p_origin,p_destination,p_mode,p_route_type,p_weight,actor)
 RETURNING id INTO result_id;
 RETURN result_id;
END $$;

INSERT INTO krim_test.organizations VALUES
('10000000-0000-4000-8000-000000000001','customer','active'),
('10000000-0000-4000-8000-000000000002','partner','active'),
('10000000-0000-4000-8000-000000000003','customer','suspended');
INSERT INTO krim_test.memberships VALUES
('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001',true,true),
('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002',true,true),
('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001',false,true),
('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000003',true,true);
INSERT INTO krim_test.markets VALUES
('30000000-0000-4000-8000-000000000001','IN',true),
('30000000-0000-4000-8000-000000000002','AE',true),
('30000000-0000-4000-8000-000000000003','US',false);
INSERT INTO krim_test.locations VALUES
('40000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',true),
('40000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000002',true),
('40000000-0000-4000-8000-000000000003','30000000-0000-4000-8000-000000000003',true);
INSERT INTO krim_test.corridors VALUES
('40000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000002',true);
INSERT INTO krim_test.corridor_dossiers VALUES
('40000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000002','ROAD',true,true),
('40000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000002','AIR',true,true),
('40000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000002','MULTIMODAL',true,true);

GRANT USAGE ON SCHEMA auth,krim_test TO krim_test_customer,krim_test_partner;
GRANT EXECUTE ON FUNCTION auth.uid(),krim_test.create_shipment_idempotent(uuid,uuid,uuid,uuid,text,text,numeric,text)
TO krim_test_customer,krim_test_partner;
GRANT SELECT ON krim_test.shipments,krim_test.shipment_legs,krim_test.events TO krim_test_customer;

-- Customer positive control: complete attributes are present at BEFORE INSERT time.
SET ROLE krim_test_customer;
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
DO $$
DECLARE a uuid; b uuid;
BEGIN
 a:=krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
 '50000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001',
 '40000000-0000-4000-8000-000000000002','ROAD','international',1250,'synthetic cargo');
 b:=krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
 '50000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001',
 '40000000-0000-4000-8000-000000000002','ROAD','international',1250,'synthetic cargo');
 IF a<>b THEN RAISE EXCEPTION 'IDEMP-001 exact retry returned a different shipment'; END IF;
 IF (SELECT count(*) FROM krim_test.shipments WHERE booking_request_id='50000000-0000-4000-8000-000000000001')<>1 THEN
  RAISE EXCEPTION 'IDEMP-002 duplicate shipment created'; END IF;
 IF (SELECT count(*) FROM krim_test.shipment_legs WHERE shipment_id=a)<>1 THEN
  RAISE EXCEPTION 'LEG-001 single-mode shipment must have one initial leg'; END IF;
 IF (SELECT count(*) FROM krim_test.events WHERE shipment_id=a AND event_type='shipment.created')<>1 THEN
  RAISE EXCEPTION 'EVENT-001 created event must be emitted once'; END IF;
 -- A repeated request must not emit a duplicate event or initial leg.
 IF (SELECT count(*) FROM krim_test.shipment_legs WHERE shipment_id=a)<>1 OR
    (SELECT count(*) FROM krim_test.events WHERE shipment_id=a AND event_type='shipment.created')<>1 THEN
  RAISE EXCEPTION 'IDEMP-004 retry duplicated child records'; END IF;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',1300,'changed cargo');
  RAISE EXCEPTION 'IDEMP-003 changed payload reuse unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='IDEMP-003 changed payload reuse unexpectedly succeeded' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000002',
  '50000000-0000-4000-8000-000000000002','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',100,'partner spoof');
  RAISE EXCEPTION 'AUTH-ORG-001 partner organization unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-ORG-001 partner organization unexpectedly accepted' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000003',
  '50000000-0000-4000-8000-000000000003','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',100,'suspended org');
  RAISE EXCEPTION 'AUTH-ORG-002 suspended org unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-ORG-002 suspended org unexpectedly accepted' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000004','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',0,'zero weight');
  RAISE EXCEPTION 'VALID-001 zero weight unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='VALID-001 zero weight unexpectedly accepted' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000005','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','SEA','international',100,'unsupported mode');
  RAISE EXCEPTION 'VALID-002 unsupported mode unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='VALID-002 unsupported mode unexpectedly accepted' THEN RAISE; END IF;
 END;
 PERFORM set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000003',true);
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000011','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',100,'revoked membership');
  RAISE EXCEPTION 'AUTH-MEMBER-001 revoked membership unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-MEMBER-001 revoked membership unexpectedly accepted' THEN RAISE; END IF;
 END;
 PERFORM set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
END $$;
RESET ROLE;

-- Partner cannot create a customer booking even with an active partner membership.
SET ROLE krim_test_partner;
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000002',true);
DO $$ BEGIN
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000002',
  '50000000-0000-4000-8000-000000000006','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','ROAD','international',100,'partner');
  RAISE EXCEPTION 'AUTH-ORG-003 partner booking unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-ORG-003 partner booking unexpectedly accepted' THEN RAISE; END IF;
 END;
END $$;
RESET ROLE;

-- Market/corridor/mode gates and multimodal planning state.
SET ROLE krim_test_customer;
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
DO $$
DECLARE x uuid;
BEGIN
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000007','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000003','ROAD','international',100,'blocked market');
  RAISE EXCEPTION 'MARKET-001 inactive destination unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='MARKET-001 inactive destination unexpectedly accepted' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000008','40000000-0000-4000-8000-000000000002',
  '40000000-0000-4000-8000-000000000001','ROAD','international',100,'no reverse corridor');
  RAISE EXCEPTION 'CORRIDOR-001 missing exact corridor unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='CORRIDOR-001 missing exact corridor unexpectedly accepted' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
  '50000000-0000-4000-8000-000000000009','40000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000002','SEA','international',100,'mode dossier mismatch');
  RAISE EXCEPTION 'CORRIDOR-002 mode without approved dossier unexpectedly accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='CORRIDOR-002 mode without approved dossier unexpectedly accepted' THEN RAISE; END IF;
 END;
 x:=krim_test.create_shipment_idempotent('10000000-0000-4000-8000-000000000001',
 '50000000-0000-4000-8000-000000000010','40000000-0000-4000-8000-000000000001',
 '40000000-0000-4000-8000-000000000002','MULTIMODAL','multimodal',100,'multimodal planning');
 IF (SELECT route_plan_state FROM krim_test.shipments WHERE id=x)<>'planning' THEN
  RAISE EXCEPTION 'LEG-002 multimodal must remain planning until route plan exists'; END IF;
 IF EXISTS(SELECT 1 FROM krim_test.shipment_legs WHERE shipment_id=x) THEN
  RAISE EXCEPTION 'LEG-003 multimodal must not fabricate a single leg'; END IF;
END $$;
RESET ROLE;

ROLLBACK;
