-- Synthetic-only extension: partner, driver and independent-admin authorization mechanics.
-- Does not reproduce or certify KRIM production policies, RPCs, JWT configuration or schema.
\set ON_ERROR_STOP on
BEGIN;
CREATE ROLE krim_test_partner NOLOGIN;
CREATE ROLE krim_test_driver NOLOGIN;
CREATE ROLE krim_test_admin NOLOGIN;
CREATE SCHEMA auth;
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

CREATE TABLE test_memberships(user_id uuid, org_id uuid, role_name text, active boolean DEFAULT true);
CREATE TABLE test_partner_assignments(id uuid PRIMARY KEY, partner_org uuid, status text);
CREATE TABLE test_driver_assignments(id uuid PRIMARY KEY, driver_user uuid, partner_assignment_id uuid);
CREATE TABLE test_driver_evidence(id uuid PRIMARY KEY, driver_user uuid, assignment_id uuid, object_key text);
CREATE TABLE test_review_cases(id uuid PRIMARY KEY, submitted_by uuid, reviewer uuid, decision text DEFAULT 'pending');

INSERT INTO test_memberships VALUES
('cccccccc-cccc-4ccc-8ccc-cccccccccccc','33333333-3333-4333-8333-333333333333','partner',true),
('dddddddd-dddd-4ddd-8ddd-dddddddddddd','44444444-4444-4444-8444-444444444444','partner',true),
('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','55555555-5555-4555-8555-555555555555','driver',true);
INSERT INTO test_partner_assignments VALUES
('aaaa1000-0000-4000-8000-000000000001','33333333-3333-4333-8333-333333333333','accepted'),
('bbbb1000-0000-4000-8000-000000000002','44444444-4444-4444-8444-444444444444','accepted');
INSERT INTO test_driver_assignments VALUES
('aaaa2000-0000-4000-8000-000000000001','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaa1000-0000-4000-8000-000000000001');
INSERT INTO test_driver_evidence VALUES
('aaaa3000-0000-4000-8000-000000000001','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaa2000-0000-4000-8000-000000000001','private/driver-a/pod.pdf');
INSERT INTO test_review_cases VALUES
('aaaa4000-0000-4000-8000-000000000001','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',NULL,'pending');

ALTER TABLE test_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_partner_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_driver_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_driver_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE test_review_cases ENABLE ROW LEVEL SECURITY;
CREATE POLICY partner_membership_self ON test_memberships FOR SELECT TO krim_test_partner
 USING(user_id=auth.uid() AND active AND role_name='partner');
CREATE POLICY partner_assignment_scope ON test_partner_assignments FOR SELECT TO krim_test_partner
 USING(EXISTS(SELECT 1 FROM test_memberships m WHERE m.user_id=auth.uid() AND m.org_id=partner_org AND m.role_name='partner' AND m.active));
CREATE POLICY driver_assignment_self ON test_driver_assignments FOR SELECT TO krim_test_driver USING(driver_user=auth.uid());
CREATE POLICY driver_evidence_self ON test_driver_evidence FOR SELECT TO krim_test_driver USING(driver_user=auth.uid());
CREATE POLICY review_select ON test_review_cases FOR SELECT TO krim_test_admin USING(true);
CREATE POLICY review_update_independent ON test_review_cases FOR UPDATE TO krim_test_admin
 USING(submitted_by<>auth.uid())
 WITH CHECK(submitted_by<>auth.uid() AND reviewer=auth.uid() AND decision IN('approved','rejected'));

GRANT USAGE ON SCHEMA public,auth TO krim_test_partner,krim_test_driver,krim_test_admin;
GRANT EXECUTE ON FUNCTION auth.uid() TO krim_test_partner,krim_test_driver,krim_test_admin;
GRANT SELECT ON test_memberships,test_partner_assignments,test_driver_assignments,test_driver_evidence,test_review_cases
 TO krim_test_partner,krim_test_driver,krim_test_admin;
GRANT UPDATE(reviewer,decision) ON test_review_cases TO krim_test_admin;

SET ROLE krim_test_partner;
SELECT set_config('request.jwt.claim.sub','cccccccc-cccc-4ccc-8ccc-cccccccccccc',true);
DO $$ DECLARE n int; BEGIN
 SELECT count(*) INTO n FROM test_partner_assignments;
 IF n<>1 OR EXISTS(SELECT 1 FROM test_partner_assignments WHERE partner_org='44444444-4444-4444-8444-444444444444')
 THEN RAISE EXCEPTION 'AUTH-004 partner cross-tenant isolation failed'; END IF;
 BEGIN
  UPDATE test_partner_assignments SET status='delivered' WHERE id='aaaa1000-0000-4000-8000-000000000001';
  RAISE EXCEPTION 'AUTH-007 direct partner write unexpectedly succeeded';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;

SET ROLE krim_test_driver;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',true);
DO $$ DECLARE n int; BEGIN
 SELECT count(*) INTO n FROM test_driver_assignments;
 IF n<>1 THEN RAISE EXCEPTION 'AUTH-008 driver assignment isolation failed'; END IF;
 SELECT count(*) INTO n FROM test_driver_evidence;
 IF n<>1 THEN RAISE EXCEPTION 'AUTH-009 driver evidence ownership failed'; END IF;
END $$;
RESET ROLE;

SET ROLE krim_test_admin;
SELECT set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
DO $$ BEGIN
 UPDATE test_review_cases SET reviewer=auth.uid(),decision='approved'
 WHERE id='aaaa4000-0000-4000-8000-000000000001';
 IF FOUND THEN RAISE EXCEPTION 'AUTH-017 self-review unexpectedly succeeded'; END IF;
END $$;
SELECT set_config('request.jwt.claim.sub','ffffffff-ffff-4fff-8fff-ffffffffffff',true);
UPDATE test_review_cases SET reviewer=auth.uid(),decision='approved'
WHERE id='aaaa4000-0000-4000-8000-000000000001';
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM test_review_cases WHERE reviewer=auth.uid() AND decision='approved')
 THEN RAISE EXCEPTION 'Independent reviewer positive control failed'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
