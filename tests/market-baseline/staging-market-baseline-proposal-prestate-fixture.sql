\set ON_ERROR_STOP on
-- Synthetic disposable pre-state approximating the live staging governance tables.
-- This fixture is designed to execute the exact guarded proposal SQL afterward.
-- It contains no KRIM user, shipment, partner, payment, secret, or provider data.

CREATE TABLE public.krim_countries (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 code varchar(2) NOT NULL UNIQUE,
 name text NOT NULL,
 iso3_code varchar(3),
 phone_code text,
 default_currency_code varchar(3),
 default_timezone text,
 is_active boolean NOT NULL DEFAULT true,
 created_at timestamptz NOT NULL DEFAULT now(),
 iso2_code varchar(2),
 iso_numeric_code varchar(3),
 m49_region_code varchar(3),
 m49_subregion_code varchar(3),
 region_name text,
 subregion_name text,
 capital_city text,
 official_languages text[] NOT NULL DEFAULT '{}'::text[],
 internet_domain text,
 reference_source text,
 reference_updated_at date
);

CREATE TABLE public.krim_markets (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 country_id bigint REFERENCES public.krim_countries(id),
 code text NOT NULL UNIQUE,
 name text NOT NULL,
 currency_code varchar(3),
 timezone text,
 is_active boolean NOT NULL DEFAULT true,
 created_at timestamptz NOT NULL DEFAULT now(),
 status text DEFAULT 'active'
);

CREATE TABLE public.krim_country_operating_packs (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 jurisdiction_code text NOT NULL UNIQUE CHECK(jurisdiction_code ~ '^[A-Z]{2}$'),
 country_name text NOT NULL,
 pack_version integer NOT NULL DEFAULT 1 CHECK(pack_version>0),
 pack_status text NOT NULL DEFAULT 'research_pending'
   CHECK(pack_status IN ('research_pending','in_review','approved','suspended')),
 legal_owner text,
 next_review_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.krim_market_regulatory_sources (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 requirement_id bigint NOT NULL,
 jurisdiction_code text NOT NULL,
 source_kind text NOT NULL CHECK(source_kind IN ('official_primary','official_secondary','qualified_legal_opinion','qualified_tax_opinion','licensed_provider_evidence','other')),
 title text NOT NULL,
 issuer text NOT NULL,
 source_url text CHECK(source_url IS NULL OR source_url ~ '^https://'),
 version_label text,
 published_at date,
 effective_from date,
 effective_until date CHECK(effective_until IS NULL OR effective_from IS NULL OR effective_until>=effective_from),
 retrieved_at timestamptz NOT NULL DEFAULT now(),
 sha256 text CHECK(sha256 IS NULL OR sha256 ~ '^[A-Fa-f0-9]{64}$'),
 evidence_reference text,
 reviewer_notes text,
 review_status text NOT NULL DEFAULT 'pending' CHECK(review_status IN ('pending','source_checked','legal_review_pending','legal_reviewed','rejected','retired')),
 reviewed_by uuid,
 reviewed_at timestamptz,
 created_by uuid NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.krim_country_pack_controls (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 pack_id bigint NOT NULL REFERENCES public.krim_country_operating_packs(id) ON DELETE RESTRICT,
 control_code text NOT NULL,
 domain text NOT NULL,
 title text NOT NULL,
 service_scopes text[] NOT NULL DEFAULT ARRAY['platform']::text[],
 mandatory boolean NOT NULL DEFAULT true,
 applicability text NOT NULL DEFAULT 'unknown' CHECK(applicability IN ('yes','no','conditional','unknown')),
 review_status text NOT NULL DEFAULT 'pending' CHECK(review_status IN ('pending','in_review','approved','rejected','suspended')),
 source_id bigint REFERENCES public.krim_market_regulatory_sources(id) ON DELETE RESTRICT,
 evidence_reference text,
 reviewer_note text,
 reviewed_by uuid,
 reviewed_at timestamptz,
 expires_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(pack_id,control_code),
 CHECK(expires_at IS NULL OR reviewed_at IS NULL OR expires_at>reviewed_at)
);

CREATE TABLE public.krim_market_readiness_requirements (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 requirement_code text NOT NULL UNIQUE CHECK(requirement_code ~ '^[A-Z0-9][A-Z0-9_-]{2,79}$'),
 jurisdiction_code text NOT NULL DEFAULT '*' CHECK(jurisdiction_code='*' OR jurisdiction_code ~ '^[A-Z0-9_-]{2,12}$'),
 category text NOT NULL,
 title text NOT NULL,
 description text NOT NULL,
 applies_to text[] NOT NULL DEFAULT ARRAY['platform']::text[],
 mandatory boolean NOT NULL DEFAULT true,
 source_reference text,
 source_title text,
 source_issuer text,
 source_url text,
 source_published_at date,
 effective_from date,
 effective_until date,
 source_review_status text NOT NULL DEFAULT 'draft' CHECK(source_review_status IN ('draft','source_checked','legal_review_pending','legal_reviewed','retired')),
 source_checked_at timestamptz,
 next_review_at timestamptz,
 metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
 created_by uuid,
 updated_by uuid,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.krim_market_readiness_assessments (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 market_id bigint NOT NULL REFERENCES public.krim_markets(id) ON DELETE RESTRICT,
 requirement_id bigint NOT NULL REFERENCES public.krim_market_readiness_requirements(id) ON DELETE RESTRICT,
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','in_review','approved','rejected','not_applicable')),
 evidence_reference text,
 reviewer_note text,
 reviewed_by uuid,
 reviewed_at timestamptz,
 expires_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(market_id,requirement_id)
);

CREATE TABLE public.krim_market_activation_controls (
 market_id bigint PRIMARY KEY REFERENCES public.krim_markets(id) ON DELETE RESTRICT,
 operational_status text NOT NULL DEFAULT 'blocked' CHECK(operational_status IN ('blocked','pending_second_approval','active','suspended')),
 activation_requested_by uuid,
 activation_requested_at timestamptz,
 activated_by uuid,
 activated_at timestamptz,
 suspended_by uuid,
 suspended_at timestamptz,
 last_decision_note text,
 updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.krim_market_readiness_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 assessment_id bigint NOT NULL REFERENCES public.krim_market_readiness_assessments(id) ON DELETE RESTRICT,
 market_id bigint NOT NULL REFERENCES public.krim_markets(id) ON DELETE RESTRICT,
 requirement_code text NOT NULL,
 actor_user_id uuid NOT NULL,
 previous_status text,
 new_status text NOT NULL,
 reason text NOT NULL,
 evidence_reference text,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.krim_market_activation_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 market_id bigint NOT NULL REFERENCES public.krim_markets(id) ON DELETE RESTRICT,
 actor_user_id uuid NOT NULL,
 event_type text NOT NULL CHECK(event_type IN ('activation_requested','activation_approved','activation_rejected','market_suspended','market_reblocked')),
 rationale text NOT NULL,
 gate_snapshot jsonb NOT NULL DEFAULT '{}'::jsonb,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.krim_country_pack_control_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 control_id bigint NOT NULL REFERENCES public.krim_country_pack_controls(id) ON DELETE RESTRICT,
 actor_user_id uuid,
 old_status text,
 new_status text NOT NULL,
 applicability text NOT NULL,
 rationale text NOT NULL,
 evidence_reference text,
 source_id bigint,
 created_at timestamptz NOT NULL DEFAULT now()
);

-- Build 246 pre-existing countries, including the four current market-country
-- records, while excluding the three missing target countries.
INSERT INTO public.krim_countries(code,name,iso2_code)
VALUES ('AE','United Arab Emirates','AE'),('GB','United Kingdom','GB'),
       ('IN','India','IN'),('US','United States','US');
INSERT INTO public.krim_countries(code,name,iso2_code)
SELECT code,'Synthetic existing catalogue country '||code,code
FROM (
 SELECT chr(65+a.n)||chr(65+b.n) AS code
 FROM generate_series(0,25) a(n) CROSS JOIN generate_series(0,25) b(n)
) codes
WHERE code NOT IN ('AE','DE','GB','IN','SG','US','ZA')
ORDER BY code LIMIT 242;

INSERT INTO public.krim_country_operating_packs(jurisdiction_code,country_name)
SELECT upper(code),name FROM public.krim_countries;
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
FROM public.krim_country_operating_packs p CROSS JOIN d;

INSERT INTO public.krim_market_readiness_requirements(requirement_code,jurisdiction_code,category,title,description)
SELECT 'GLOBAL-'||lpad(n::text,2,'0'),'*','global','Global requirement '||n,'Synthetic fixture requirement.'
FROM generate_series(1,12) n;
INSERT INTO public.krim_market_readiness_requirements(requirement_code,jurisdiction_code,category,title,description)
SELECT 'INDIA-'||lpad(n::text,2,'0'),'IN','india','India requirement '||n,'Synthetic fixture requirement.'
FROM generate_series(1,10) n;

DO $$
BEGIN
 IF (SELECT count(*) FROM public.krim_countries)<>246 THEN RAISE EXCEPTION 'fixture country baseline invalid'; END IF;
 IF (SELECT count(*) FROM public.krim_country_operating_packs)<>246 THEN RAISE EXCEPTION 'fixture pack baseline invalid'; END IF;
 IF (SELECT count(*) FROM public.krim_country_pack_controls)<>4428 THEN RAISE EXCEPTION 'fixture control baseline invalid'; END IF;
 IF (SELECT count(*) FROM public.krim_market_readiness_requirements)<>22 THEN RAISE EXCEPTION 'fixture requirement baseline invalid'; END IF;
END $$;
