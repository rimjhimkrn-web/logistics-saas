-- Disposable PostgreSQL harness for KRIM tenant-isolation test mechanics.
-- This is deliberately synthetic: it does not recreate or certify the live KRIM schema.
\set ON_ERROR_STOP on

BEGIN;

CREATE ROLE krim_test_authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;

CREATE TABLE public.krim_test_memberships (
  user_id uuid NOT NULL,
  organization_id uuid NOT NULL,
  active boolean NOT NULL DEFAULT true,
  PRIMARY KEY (user_id, organization_id)
);

CREATE TABLE public.krim_test_shipments (
  id uuid PRIMARY KEY,
  customer_organization_id uuid NOT NULL,
  description text NOT NULL
);

INSERT INTO public.krim_test_memberships VALUES
('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111',true),
('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','22222222-2222-4222-8222-222222222222',true);

INSERT INTO public.krim_test_shipments VALUES
('aaaa0000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','tenant A synthetic shipment'),
('bbbb0000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222','tenant B synthetic shipment');

ALTER TABLE public.krim_test_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.krim_test_shipments ENABLE ROW LEVEL SECURITY;

CREATE POLICY membership_self_read ON public.krim_test_memberships
  FOR SELECT TO krim_test_authenticated
  USING (user_id = auth.uid() AND active);

CREATE POLICY shipment_customer_isolation ON public.krim_test_shipments
  FOR SELECT TO krim_test_authenticated
  USING (EXISTS (
    SELECT 1 FROM public.krim_test_memberships m
    WHERE m.user_id = auth.uid()
      AND m.organization_id = customer_organization_id
      AND m.active
  ));

GRANT USAGE ON SCHEMA public, auth TO krim_test_authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO krim_test_authenticated;
GRANT SELECT ON public.krim_test_memberships, public.krim_test_shipments TO krim_test_authenticated;

SET ROLE krim_test_authenticated;
SELECT set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);

DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.krim_test_shipments;
  IF n <> 1 THEN RAISE EXCEPTION 'AUTH-002 failed: Customer A saw % shipments, expected 1', n; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_test_shipments WHERE id='bbbb0000-0000-4000-8000-000000000002') THEN
    RAISE EXCEPTION 'AUTH-002 failed: Customer A read Customer B shipment';
  END IF;
END $$;

RESET ROLE;
SET ROLE krim_test_authenticated;
SELECT set_config('request.jwt.claim.sub','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true);

DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM public.krim_test_shipments;
  IF n <> 1 THEN RAISE EXCEPTION 'AUTH-002 failed: Customer B saw % shipments, expected 1', n; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_test_shipments WHERE id='aaaa0000-0000-4000-8000-000000000001') THEN
    RAISE EXCEPTION 'AUTH-002 failed: Customer B read Customer A shipment';
  END IF;
END $$;

RESET ROLE;
ROLLBACK;
