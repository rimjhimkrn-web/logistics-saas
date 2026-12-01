# KRIM P0 — Country Catalogue Provenance and Staging Market Baseline Reconstruction

**Date:** 2026-12-01  
**Scope:** Read-only production/staging audit; reconstructed staging-only proposal.  
**Status:** Proposal only — NOT applied, NOT tested against a disposable copy, NOT a migration approval.

## Executive result

The three production-only country records are valid country-code identities and their published catalogue metadata can be traced to the repository's multi-source `datasets/country-codes` reference dataset and UN M49. The staging gap is consistent with missing October country-seed history, but the exact historical cause is not proven. The original September market seed remains unrecovered.

| ISO alpha-2 | Country | ISO alpha-3 | ISO numeric | M49 | Prod catalogue active | Staging |
|---|---|---|---:|---:|---:|---|
| DE | Germany | DEU | 276 | 276 | true | absent |
| SG | Singapore | SGP | 702 | 702 | true | absent |
| ZA | South Africa | ZAF | 710 | 710 | false | absent |

Independent reference checks:
- ISO 3166-1 identifies the alpha-2/alpha-3/numeric country code framework; ISO confirms the current 2020 edition remains current following 2025 review.
- UN Statistics Division M49 publishes the country/area name, M49 numeric code and ISO alpha-2/alpha-3 crosswalk.
- The `datasets/country-codes` CSV row for DE, SG and ZA matches the production records for alpha-2, alpha-3, numeric code, calling code, currency, M49 region/subregion, short country name, capital, TLD and language list. This is a compiled secondary dataset; individual field provenance is mixed (UN, ISO, SIX currency list, GeoNames/CLDR and other sources). Do not treat every field as an ISO-published value.
- Production records additionally include IANA-style default time zones. Those values are not established by the country-codes CSV alone; keep them out of the minimum country-row reconstruction unless separately checked against the IANA Time Zone Database.

## Why South Africa is missing from staging

- The current main-branch migration `20261025161000_seed_inactive_global_country_catalogue_baseline.sql` includes ZA / South Africa / ZAF and inserts new country rows inactive.
- The current main-branch migration `20261025162500_seed_complete_iso3166_alpha2_country_catalogue.sql` does not include DE or SG.
- Production's ZA row has `created_at=2026-10-25T14:42:25.10245Z`; the production migration ledger has a corresponding historical version prefix `20261025144225`, which does not match the current main filename prefix `20261025161000`. This is evidence of migration-history/source divergence, not proof that the current main file is the exact applied SQL.
- Staging has no October 2026 country-catalogue migration entries. Its country-related ledger records begin on 2026-11-17 (including `seed_country_governance_catalogue`), and the DE/SG/ZA rows are absent.
- Most likely explanation: the staging environment was created/reconciled from a later, incomplete migration baseline and never received the earlier country catalogue seed. A manual deletion or other out-of-band change cannot be excluded from the evidence available.

## Recovered seed semantics

1. The recovered country operating-pack migration inserts one pack per country with `ON CONFLICT (jurisdiction_code) DO NOTHING`.
2. It inserts 18 controls per pack with `ON CONFLICT (pack_id, control_code) DO NOTHING`; defaults are mandatory=true, applicability=unknown and review_status=pending. Source, evidence, reviewer and review timestamps remain null.
3. The recovered readiness registry migration inserts assessments by joining every existing market to global and country-specific requirements, with status=pending and `ON CONFLICT (market_id, requirement_id) DO NOTHING`.
4. With six markets and 22 requirements (12 global + 10 India-specific), the expected baseline is 82 pending assessments: 5 non-India markets × 12 plus India × 22.
5. The recovered market gate requires a separate activation-control row. Existing production controls for all six catalogue markets are `blocked`, with no request/approval/activation identity or timestamp. Catalogue `status='active'` and `is_active=true` do not mean operational activation.

## Reconstructed staging-only SQL outline

This is a review outline, not a ready-to-run deployment script. It intentionally omits generated IDs and uses ISO codes for all joins. A complete implementation must be replayed on a disposable PostgreSQL copy of the staging schema first.

```sql
begin;

-- A. Fail closed on unexpected existing codes or conflicting market metadata.
do $$
begin
  if exists (
    select 1 from public.krim_countries
    where upper(code) in ('DE','SG','ZA')
      and not (
        (upper(code)='DE' and name='Germany' and iso3_code='DEU' and iso2_code='DE')
        or (upper(code)='SG' and name='Singapore' and iso3_code='SGP' and iso2_code='SG')
        or (upper(code)='ZA' and name='South Africa' and iso3_code='ZAF' and iso2_code='ZA')
      )
  ) then
    raise exception 'Country code exists with conflicting identity metadata; stop';
  end if;

  if exists (
    select 1 from public.krim_market_activation_controls
    where operational_status <> 'blocked'
  ) then
    raise exception 'Unexpected non-blocked market activation control; stop';
  end if;
end $$;

-- B. Add only the missing ISO identity fields. Do not copy production IDs.
-- Country catalogue flags match production: DE/SG active catalogue, ZA inactive.
insert into public.krim_countries
  (code,name,iso3_code,iso2_code,is_active,phone_code,default_currency_code,
   iso_numeric_code,m49_region_code,m49_subregion_code,region_name,
   subregion_name,capital_city,internet_domain,reference_source)
values
  ('DE','Germany','DEU','DE',true,'+49','EUR','276','150','155',
   'Europe','Western Europe','Berlin','.de',
   'ISO 3166-1; UN M49; datasets/country-codes'),
  ('SG','Singapore','SGP','SG',true,'+65','SGD','702','142','035',
   'Asia','South-eastern Asia','Singapore','.sg',
   'ISO 3166-1; UN M49; datasets/country-codes'),
  ('ZA','South Africa','ZAF','ZA',false,'+27','ZAR','710','002','202',
   'Africa','Sub-Saharan Africa','Pretoria','.za',
   'ISO 3166-1; UN M49; datasets/country-codes')
on conflict (code) do nothing;

-- C. Reuse only the recovered idempotent pack/control INSERT statements:
--    one pack per country; exactly 18 controls per pack;
--    defaults remain research_pending / unknown / pending.
--    Do not replay the entire historical migration (DDL/functions/grants).

-- D. Seed the six market catalogue rows using country-code joins.
--    Omit market.id and country_id literals; the market ID is generated.
insert into public.krim_markets
  (country_id,code,name,currency_code,timezone,status,is_active)
select c.id,v.code,v.name,v.currency_code,v.timezone,'active',true
from (values
  ('AE','United Arab Emirates','AED','Asia/Dubai'),
  ('DE','Germany','EUR','Europe/Berlin'),
  ('GB','United Kingdom','GBP','Europe/London'),
  ('IN','India','INR','Asia/Kolkata'),
  ('SG','Singapore','SGD','Asia/Singapore'),
  ('US','United States','USD','America/New_York')
) v(code,name,currency_code,timezone)
join public.krim_countries c on upper(c.code)=v.code
on conflict (code) do nothing;

-- E. Every catalogue market receives a blocked control. Never activate here.
insert into public.krim_market_activation_controls
  (market_id,operational_status,last_decision_note)
select m.id,'blocked',
       'Reconstructed staging baseline; no operational activation evidence approved.'
from public.krim_markets m
where m.code in ('AE','DE','GB','IN','SG','US')
on conflict (market_id) do nothing;

-- F. Reuse the recovered readiness seed semantics; all new assessments pending.
insert into public.krim_market_readiness_assessments(market_id,requirement_id,status)
select m.id,r.id,'pending'
from public.krim_markets m
join public.krim_countries c on c.id=m.country_id
join public.krim_market_readiness_requirements r
  on r.jurisdiction_code='*' or r.jurisdiction_code=c.code
where m.code in ('AE','DE','GB','IN','SG','US')
on conflict (market_id,requirement_id) do nothing;

-- G. Mandatory postconditions before commit:
--    249 country rows; 249 country packs; 4,482 pack controls;
--    6 market rows; 6 activation controls, all blocked;
--    82 assessments, all pending, with no evidence/reviewer fields.
--    Re-run the live market gate read-only for all six markets and require
--    eligible=false. Roll back if any count, FK or state differs.
rollback; -- dry-run only; replace with COMMIT only after disposable replay/review.
```

**Important:** The outline is not yet execution-safe. It still needs stronger preflight checks for duplicate `iso2_code`, conflicting existing market codes/attributes, country-pack/control counts, readiness assessment evidence, FK/unique/index definitions and market-gate outputs. The final script must be generated as a new reconstructed migration, not represented as the original September seed.

## Required next gates

1. Recover immutable commit/blob provenance for the DataHub CSV snapshot and verify timezone identifiers separately against IANA tzdb.
2. Reconcile staging migration history around `seed_country_governance_catalogue`, the two duplicate `align_country_pack_readiness_gates` ledger entries, and the missing October catalogue seed.
3. Build a disposable PostgreSQL test database from a verified staging schema-only snapshot; run the complete candidate script there, then assert all six markets remain blocked and every gate returns ineligible.
4. Only after disposable replay, backup/restore verification and explicit review, consider a staging-only migration. Never apply this to production.
5. Do not add regulatory sources, approvals, assessments marked approved, corridor activation, bookings, payment/refund/settlement enablement or partner operating permissions as part of catalogue seeding.

## References

- ISO 3166-1 current standard: https://www.iso.org/standard/72482.html
- ISO 3166 country-code maintenance overview: https://committee.iso.org/iso-3166-country-codes.html
- UN Statistics Division M49: https://unstats.un.org/unsd/methodology/M49
- DataHub country-code dataset: https://github.com/datasets/country-codes (data/country-codes.csv; compiled from multiple named sources)
- Recovered KRIM migrations:
  - `supabase/migrations/20261025161000_seed_inactive_global_country_catalogue_baseline.sql`
  - `supabase/migrations/20261104220000_krim_global_country_operating_pack_engine.sql`
  - `supabase/migrations/20261104205000_krim_global_market_readiness_registry.sql`
  - `supabase/migrations/20261104230000_krim_unify_market_activation_booking_gate.sql`


## Isolated PostgreSQL contract harness added (2026-12-01)

- Added `tests/market-baseline/reconstructed-market-baseline-contract.sql` and `.github/workflows/krim-market-baseline-contract-harness.yml`.
- Workflow provisions a disposable PostgreSQL 17 service in GitHub Actions. It has no Supabase credentials, no production/staging database URL, no secrets and no external write access.
- The SQL creates a minimal synthetic schema, starts from four existing market-country rows with deliberately non-sequential IDs, adds DE/SG/ZA without hardcoded IDs, creates the six markets by country-code join, inserts 18 pending controls per country, six blocked activation controls and 82 pending assessments, then repeats inserts to test idempotency.
- Assertions cover uniqueness/foreign-key joins, catalogue active flags (DE/SG true, ZA false), 18 controls per synthetic country, all controls unknown/pending, six markets, six blocked controls with no activation actor/timestamps, 82 pending assessments with no evidence/reviewer data. The test rolls back.
- **Scope limitation:** this is a contract simulation of the recovered seed semantics, not a restore of KRIM's full staging schema and not execution of the actual historical migrations or live market-gate function. It cannot prove the reconstructed script is safe on staging. The full staging schema disposable replay remains mandatory.
- The workflow is attached to PR #277 via path-filtered pull_request and branch push triggers. At the time of this report update, GitHub had not yet returned a workflow run or commit status for the latest commit; execution remains pending/unverified.
