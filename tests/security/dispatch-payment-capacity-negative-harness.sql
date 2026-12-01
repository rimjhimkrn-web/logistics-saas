-- Synthetic-only negative tests for dispatch/POD, actor spoofing, payment grants and capacity overlap.
-- This is a contract simulation, not a replay of KRIM's live schema or RPC definitions.
\set ON_ERROR_STOP on
BEGIN;
CREATE ROLE krim_test_partner NOLOGIN;
CREATE ROLE krim_test_driver NOLOGIN;
CREATE ROLE krim_test_customer NOLOGIN;
CREATE SCHEMA auth;
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

CREATE TABLE test_partner_memberships(user_id uuid, partner_org uuid, active boolean);
CREATE TABLE test_assignments(id uuid PRIMARY KEY, shipment_id uuid, partner_org uuid, status text);
CREATE TABLE test_verified_pods(assignment_id uuid PRIMARY KEY REFERENCES test_assignments(id), verified boolean NOT NULL);
CREATE TABLE test_dispatches(id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, assignment_id uuid NOT NULL REFERENCES test_assignments(id), partner_org uuid NOT NULL, status text NOT NULL);
CREATE TABLE test_payment_orders(id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, customer_user uuid NOT NULL, amount numeric NOT NULL, status text NOT NULL);
CREATE TABLE test_capacity_reservations(id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, resource_id uuid NOT NULL, starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL, CHECK(ends_at>starts_at));
CREATE EXTENSION IF NOT EXISTS btree_gist;
ALTER TABLE test_capacity_reservations ADD CONSTRAINT no_capacity_overlap
EXCLUDE USING gist(resource_id WITH =, tstzrange(starts_at,ends_at,'[)') WITH &&);

INSERT INTO test_partner_memberships VALUES
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','33333333-3333-4333-8333-333333333333',true),
('dddddddd-dddd-4ddd-8ddd-dddddddddddd','44444444-4444-4444-8444-444444444444',true);
INSERT INTO test_assignments VALUES
('aaaa1000-0000-4000-8000-000000000001','aaaa0000-0000-4000-8000-000000000001','33333333-3333-4333-8333-333333333333','accepted'),
('bbbb1000-0000-4000-8000-000000000002','bbbb0000-0000-4000-8000-000000000002','44444444-4444-4444-8444-444444444444','accepted');
INSERT INTO test_verified_pods VALUES ('aaaa1000-0000-4000-8000-000000000001',false);

ALTER TABLE test_partner_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_dispatches ENABLE ROW LEVEL SECURITY;
CREATE POLICY partner_membership_self ON test_partner_memberships FOR SELECT TO krim_test_partner
 USING(user_id=auth.uid() AND active);
CREATE POLICY partner_assignment_read ON test_assignments FOR SELECT TO krim_test_partner
 USING(EXISTS(SELECT 1 FROM test_partner_memberships m WHERE m.user_id=auth.uid() AND m.partner_org=test_assignments.partner_org AND m.active));
CREATE POLICY partner_dispatch_insert ON test_dispatches FOR INSERT TO krim_test_partner
 WITH CHECK(EXISTS(SELECT 1 FROM test_assignments a JOIN test_partner_memberships m ON m.partner_org=a.partner_org
 WHERE a.id=test_dispatches.assignment_id AND a.partner_org=test_dispatches.partner_org
 AND a.status IN('accepted','active') AND m.user_id=auth.uid() AND m.active));

CREATE FUNCTION test_guard_delivered_dispatch() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path=''
AS $$
BEGIN
 IF NEW.status='delivered' AND NOT EXISTS(
   SELECT 1 FROM public.test_verified_pods p WHERE p.assignment_id=NEW.assignment_id AND p.verified
 ) THEN RAISE EXCEPTION 'delivery requires independently verified POD'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER test_dispatch_pod_guard BEFORE INSERT OR UPDATE ON test_dispatches
 FOR EACH ROW EXECUTE FUNCTION test_guard_delivered_dispatch();

CREATE FUNCTION test_bound_actor_action(p_actor uuid, p_assignment uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
BEGIN
 IF auth.uid() IS NULL OR p_actor IS DISTINCT FROM auth.uid() THEN
   RAISE EXCEPTION 'actor identity must match authenticated subject';
 END IF;
 RETURN EXISTS(SELECT 1 FROM public.test_assignments a JOIN public.test_partner_memberships m
 ON m.partner_org=a.partner_org WHERE a.id=p_assignment AND a.status IN('accepted','active')
 AND m.user_id=auth.uid() AND m.active);
END $$;

GRANT USAGE ON SCHEMA public,auth TO krim_test_partner,krim_test_customer;
GRANT EXECUTE ON FUNCTION auth.uid(),test_bound_actor_action(uuid,uuid) TO krim_test_partner;
GRANT SELECT ON test_partner_memberships,test_assignments TO krim_test_partner;
GRANT INSERT(assignment_id,partner_org,status) ON test_dispatches TO krim_test_partner;
GRANT SELECT ON test_dispatches TO krim_test_partner;
-- Intentionally no direct payment order write grant to either customer or partner.

SET ROLE krim_test_partner;
SELECT set_config('request.jwt.claim.sub','cccccccc-cccc-4ccc-8ccc-cccccccccccc',true);
DO $$ BEGIN
 IF NOT test_bound_actor_action(auth.uid(),'aaaa1000-0000-4000-8000-000000000001') THEN
  RAISE EXCEPTION 'valid actor/assignment positive control failed'; END IF;
 BEGIN
  PERFORM test_bound_actor_action('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaa1000-0000-4000-8000-000000000001');
  RAISE EXCEPTION 'AUTH-012 spoofed actor ID unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-012 spoofed actor ID unexpectedly succeeded' THEN RAISE; END IF;
 END;
 BEGIN
  INSERT INTO test_dispatches(assignment_id,partner_org,status)
  VALUES('bbbb1000-0000-4000-8000-000000000002','44444444-4444-4444-8444-444444444444','in_transit');
  RAISE EXCEPTION 'AUTH-020 cross-partner dispatch insert unexpectedly succeeded';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  INSERT INTO test_dispatches(assignment_id,partner_org,status)
  VALUES('aaaa1000-0000-4000-8000-000000000001','33333333-3333-4333-8333-333333333333','delivered');
  RAISE EXCEPTION 'AUTH-021 delivered without verified POD unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='AUTH-021 delivered without verified POD unexpectedly succeeded' THEN RAISE; END IF;
 END;
 BEGIN
  INSERT INTO test_payment_orders(customer_user,amount,status)
  VALUES(auth.uid(),100,'paid');
  RAISE EXCEPTION 'AUTH-024 direct payment write unexpectedly succeeded';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;

-- Capacity overlap positive and negative controls: same resource cannot overlap.
INSERT INTO test_capacity_reservations(resource_id,starts_at,ends_at)
VALUES('99999999-9999-4999-8999-999999999999','2026-12-01T10:00:00Z','2026-12-01T11:00:00Z');
DO $$ BEGIN
 BEGIN
  INSERT INTO test_capacity_reservations(resource_id,starts_at,ends_at)
  VALUES('99999999-9999-4999-8999-999999999999','2026-12-01T10:30:00Z','2026-12-01T11:30:00Z');
  RAISE EXCEPTION 'CAP-003 overlapping capacity reservation unexpectedly succeeded';
 EXCEPTION WHEN exclusion_violation THEN NULL; END;
 INSERT INTO test_capacity_reservations(resource_id,starts_at,ends_at)
 VALUES('99999999-9999-4999-8999-999999999999','2026-12-01T11:00:00Z','2026-12-01T12:00:00Z');
END $$;
ROLLBACK;
