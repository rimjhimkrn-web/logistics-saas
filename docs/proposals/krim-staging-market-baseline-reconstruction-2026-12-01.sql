-- PROPOSAL ONLY — DO NOT APPLY OR MOVE INTO supabase/migrations WITHOUT APPROVAL.
-- KRIM staging market catalogue baseline reconstruction.
-- Target: KRIM STAGING ONLY (qrpcivhdxobiaofppbkl).
-- This file is deliberately stored under docs/proposals, not supabase/migrations.
-- No production project, live API, permissions, policies, functions or activation are changed.
--
-- Expected pre-state (re-check immediately before any approved execution):
-- countries=246; markets=0; packs=246; pack_controls=4428;
-- readiness_requirements=22; assessments=0; activation_controls=0;
-- regulatory_sources=0.
--
-- All inserts omit identity IDs. Never copy production IDs.
-- Catalogue rows are not operating permission: six markets stay BLOCKED.
-- ZA is planned, not a catalogue market, and remains inactive.

BEGIN;

DO $preflight$
DECLARE
  v_countries bigint;
  v_markets bigint;
  v_packs bigint;
  v_controls bigint;
  v_requirements bigint;
  v_assessments bigint;
  v_activation bigint;
  v_sources bigint;
  v_readiness_events bigint;
  v_activation_events bigint;
  v_control_events bigint;
BEGIN
  SELECT count(*) INTO v_countries FROM public.krim_countries;
  SELECT count(*) INTO v_markets FROM public.krim_markets;
  SELECT count(*) INTO v_packs FROM public.krim_country_operating_packs;
  SELECT count(*) INTO v_controls FROM public.krim_country_pack_controls;
  SELECT count(*) INTO v_requirements FROM public.krim_market_readiness_requirements;
  SELECT count(*) INTO v_assessments FROM public.krim_market_readiness_assessments;
  SELECT count(*) INTO v_activation FROM public.krim_market_activation_controls;
  SELECT count(*) INTO v_sources FROM public.krim_market_regulatory_sources;
  SELECT count(*) INTO v_readiness_events FROM public.krim_market_readiness_events;
  SELECT count(*) INTO v_activation_events FROM public.krim_market_activation_events;
  SELECT count(*) INTO v_control_events FROM public.krim_country_pack_control_events;

  IF (v_countries,v_markets,v_packs,v_controls,v_requirements,v_assessments,v_activation,v_sources)
     IS DISTINCT FROM (246::bigint,0::bigint,246::bigint,4428::bigint,22::bigint,0::bigint,0::bigint,0::bigint) THEN
    RAISE EXCEPTION 'STOP: staging baseline changed; observed counts countries %, markets %, packs %, controls %, requirements %, assessments %, activation %, sources %',
      v_countries,v_markets,v_packs,v_controls,v_requirements,v_assessments,v_activation,v_sources;
  END IF;

  IF EXISTS (SELECT 1 FROM public.krim_countries WHERE code IN ('DE','SG','ZA')) THEN
    RAISE EXCEPTION 'STOP: one or more target country codes already exist; reconcile rather than overwrite';
  END IF;
  IF EXISTS (SELECT 1 FROM public.krim_markets) THEN
    RAISE EXCEPTION 'STOP: market catalogue is no longer empty';
  END IF;
  IF v_readiness_events <> 0 OR v_activation_events <> 0 OR v_control_events <> 0 THEN
    RAISE EXCEPTION 'STOP: governance event history is no longer empty';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.krim_countries c
    LEFT JOIN public.krim_country_operating_packs p ON p.jurisdiction_code=upper(c.code)
    WHERE p.id IS NULL
  ) OR EXISTS (
    SELECT 1 FROM public.krim_country_operating_packs p
    LEFT JOIN public.krim_countries c ON upper(c.code)=p.jurisdiction_code
    WHERE c.id IS NULL
  ) THEN
    RAISE EXCEPTION 'STOP: country catalogue and operating-pack jurisdictions are not one-to-one';
  END IF;
  IF (SELECT count(*) FROM public.krim_market_readiness_requirements WHERE jurisdiction_code='*' AND mandatory) <> 12
     OR (SELECT count(*) FROM public.krim_market_readiness_requirements WHERE jurisdiction_code='IN' AND mandatory) <> 10 THEN
    RAISE EXCEPTION 'STOP: readiness requirement baseline differs from recovered migration';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.krim_country_operating_packs p
    WHERE p.pack_status <> 'research_pending'
  ) OR EXISTS (
    SELECT 1 FROM public.krim_country_pack_controls c
    WHERE NOT c.mandatory OR c.applicability <> 'unknown' OR c.review_status <> 'pending'
       OR c.source_id IS NOT NULL OR c.evidence_reference IS NOT NULL
       OR c.reviewed_by IS NOT NULL OR c.reviewed_at IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'STOP: existing country pack baseline contains reviewed/non-pending data';
  END IF;
END
$preflight$;

-- Sparse, source-backed country identity fields only.
-- UN M49 source: https://unstats.un.org/unsd/methodology/m49/overview/
-- Optional phone/currency/timezone/capital/language/domain fields intentionally remain NULL/default.
INSERT INTO public.krim_countries
  (code,name,iso3_code,iso2_code,iso_numeric_code,m49_region_code,m49_subregion_code,region_name,subregion_name,is_active,reference_source,reference_updated_at)
VALUES
  ('DE','Germany','DEU','DE','276','150','155','Europe','Western Europe',true,'UN Statistics Division M49','2026-12-01'),
  ('SG','Singapore','SGP','SG','702','142','035','Asia','South-eastern Asia',true,'UN Statistics Division M49','2026-12-01'),
  ('ZA','South Africa','ZAF','ZA','710','002','202','Africa','Sub-Saharan Africa',false,'UN Statistics Division M49','2026-12-01');

-- Recovered original country-pack engine semantics:
-- one pack per country; 18 mandatory controls; all remain pending/unknown.
INSERT INTO public.krim_country_operating_packs (jurisdiction_code,country_name)
SELECT upper(code),name
FROM public.krim_countries
ON CONFLICT (jurisdiction_code) DO NOTHING;

WITH d(control_code,domain,title,service_scopes) AS (VALUES
('ENTITY_PRESENCE','entity','Entity form, foreign ownership and local presence',ARRAY['platform','marketplace']::text[]),
('BUSINESS_LICENSING','licensing','Business and sector licensing boundaries',ARRAY['platform','road','rail','ocean','air','warehouse','customs']::text[]),
('TRANSPORT_MODES','transport','Mode-specific operator permits and safety requirements',ARRAY['road','rail','ocean','air','multimodal']::text[]),
('TAX_INVOICING','tax','Tax registrations, invoicing and statutory reporting',ARRAY['platform','marketplace','payments','finance']::text[]),
('PAYMENTS_FX','payments','Payment collection, custody, settlement and FX',ARRAY['payments','finance','marketplace']::text[]),
('CUSTOMS_TRADE','customs','Customs, import/export and trade controls',ARRAY['ocean','air','customs','freight_forwarding']::text[]),
('CARGO_ADMISSIBILITY','cargo','Restricted goods and dangerous-goods admissibility',ARRAY['road','rail','ocean','air','warehouse','customs']::text[]),
('PRIVACY_DATA','privacy','Privacy, data residency and international transfers',ARRAY['platform','all_workspaces','ai']::text[]),
('CONSUMER_MARKETPLACE','consumer','Consumer protection, marketplace disclosures and complaints',ARRAY['platform','marketplace','customer']::text[]),
('WORKFORCE_SAFETY','workforce','Employment, contractor and occupational safety',ARRAY['platform','road','rail','ocean','air','warehouse']::text[]),
('INSURANCE_LIABILITY','insurance','Compulsory insurance, cargo liability and claims',ARRAY['road','rail','ocean','air','warehouse','marketplace']::text[]),
('CONTRACTS_DISPUTES','contracts','Contract enforceability, signatures and dispute resolution',ARRAY['platform','marketplace','all_services']::text[]),
('COMPETITION_INTEGRITY','competition','Competition, anti-bribery and marketplace integrity',ARRAY['platform','marketplace','all_services']::text[]),
('CYBER_RESILIENCE','cybersecurity','Cybersecurity, incident reporting and continuity',ARRAY['platform','all_workspaces','ai']::text[]),
('ENVIRONMENT_FACILITIES','environment','Environmental, facility, fire and hazardous-storage controls',ARRAY['road','rail','ocean','air','warehouse']::text[]),
('LANGUAGE_ACCESSIBILITY','accessibility','Mandatory language, accessibility and record formats',ARRAY['platform','all_workspaces','customer']::text[]),
('LOCAL_OPERATIONS','operations','Local provider, facility, support and emergency readiness',ARRAY['all_services']::text[]),
('REGULATORY_MONITORING','regulatory_change','Official-source monitoring and regulatory change ownership',ARRAY['platform','all_services']::text[])
)
INSERT INTO public.krim_country_pack_controls(pack_id,control_code,domain,title,service_scopes)
SELECT p.id,d.control_code,d.domain,d.title,d.service_scopes
FROM public.krim_country_operating_packs p
CROSS JOIN d
ON CONFLICT (pack_id,control_code) DO NOTHING;

-- Six catalogue markets only; ZA remains planned and is intentionally excluded.
-- Catalogue metadata is not commercial activation. Operational controls below are blocked.
-- Currency and timezone remain NULL until independently validated against ISO 4217
-- and IANA TZDB datasets; production values are not blindly copied.
INSERT INTO public.krim_markets(country_id,code,name,currency_code,timezone,is_active,status)
SELECT c.id,v.code,v.name,NULL::varchar(3),NULL::text,true,'active'
FROM (VALUES
  ('AE','United Arab Emirates'),
  ('DE','Germany'),
  ('GB','United Kingdom'),
  ('IN','India'),
  ('SG','Singapore'),
  ('US','United States')
) AS v(code,name)
JOIN public.krim_countries c ON c.code=v.code;

-- Recovered original readiness semantics: 12 global + 10 India-specific requirements
-- already exist in this staging database. Create 82 pending market assessments.
INSERT INTO public.krim_market_readiness_assessments(market_id,requirement_id,status)
SELECT m.id,r.id,'pending'
FROM public.krim_markets m
JOIN public.krim_countries c ON c.id=m.country_id
JOIN public.krim_market_readiness_requirements r
  ON r.jurisdiction_code='*' OR r.jurisdiction_code=c.code
ON CONFLICT (market_id,requirement_id) DO NOTHING;

-- Explicit operational block for every catalogue market.
INSERT INTO public.krim_market_activation_controls(market_id,operational_status)
SELECT id,'blocked'
FROM public.krim_markets;

-- Fail closed if any row count, evidence state, or activation invariant is unexpected.
DO $verify$
BEGIN
  IF (SELECT count(*) FROM public.krim_countries) <> 249 THEN RAISE EXCEPTION 'Verification failed: country count'; END IF;
  IF (SELECT count(*) FROM public.krim_markets) <> 6 THEN RAISE EXCEPTION 'Verification failed: market count'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_markets WHERE code NOT IN ('AE','DE','GB','IN','SG','US')) THEN RAISE EXCEPTION 'Verification failed: unexpected market'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_markets WHERE code='ZA') THEN RAISE EXCEPTION 'Verification failed: ZA must not be a market'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_countries WHERE code='ZA' AND is_active) THEN RAISE EXCEPTION 'Verification failed: ZA must remain inactive'; END IF;
  IF (SELECT count(*) FROM public.krim_country_operating_packs) <> 249 THEN RAISE EXCEPTION 'Verification failed: pack count'; END IF;
  IF (SELECT count(*) FROM public.krim_country_pack_controls) <> 4482 THEN RAISE EXCEPTION 'Verification failed: pack control count'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_country_operating_packs WHERE pack_status <> 'research_pending') THEN RAISE EXCEPTION 'Verification failed: pack status'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_country_pack_controls WHERE NOT mandatory OR applicability <> 'unknown' OR review_status <> 'pending' OR source_id IS NOT NULL OR evidence_reference IS NOT NULL OR reviewed_by IS NOT NULL OR reviewed_at IS NOT NULL) THEN RAISE EXCEPTION 'Verification failed: country control evidence/status'; END IF;
  IF (SELECT count(*) FROM public.krim_market_readiness_requirements) <> 22 THEN RAISE EXCEPTION 'Verification failed: requirement count'; END IF;
  IF (SELECT count(*) FROM public.krim_market_readiness_assessments) <> 82 THEN RAISE EXCEPTION 'Verification failed: assessment count'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_market_readiness_assessments WHERE status <> 'pending' OR evidence_reference IS NOT NULL OR reviewer_note IS NOT NULL OR reviewed_by IS NOT NULL OR reviewed_at IS NOT NULL OR expires_at IS NOT NULL) THEN RAISE EXCEPTION 'Verification failed: assessment evidence/status'; END IF;
  IF (SELECT count(*) FROM public.krim_market_activation_controls) <> 6 THEN RAISE EXCEPTION 'Verification failed: activation-control count'; END IF;
  IF EXISTS (SELECT 1 FROM public.krim_market_activation_controls WHERE operational_status <> 'blocked' OR activation_requested_by IS NOT NULL OR activation_requested_at IS NOT NULL OR activated_by IS NOT NULL OR activated_at IS NOT NULL OR suspended_by IS NOT NULL OR suspended_at IS NOT NULL) THEN RAISE EXCEPTION 'Verification failed: activation control must remain blocked'; END IF;
  IF (SELECT count(*) FROM public.krim_market_regulatory_sources) <> 0 THEN RAISE EXCEPTION 'Verification failed: no regulatory sources may be invented'; END IF;
  IF (SELECT count(*) FROM public.krim_market_readiness_events) <> 0 THEN RAISE EXCEPTION 'Verification failed: seed must not fabricate readiness events'; END IF;
  IF (SELECT count(*) FROM public.krim_market_activation_events) <> 0 THEN RAISE EXCEPTION 'Verification failed: seed must not fabricate activation events'; END IF;
  IF (SELECT count(*) FROM public.krim_country_pack_control_events) <> 0 THEN RAISE EXCEPTION 'Verification failed: seed must not fabricate control events'; END IF;
END
$verify$;

-- Proposal remains uncommitted. For any future approved rehearsal, use a fresh
-- staging backup and a disposable full-schema clone first. This transaction
-- must be rolled back during rehearsal; never point this proposal at production.
ROLLBACK;
