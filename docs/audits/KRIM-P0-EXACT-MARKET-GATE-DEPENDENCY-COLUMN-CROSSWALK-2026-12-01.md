# KRIM P0 — Exact Market-Gate Dependency Column Crosswalk

**Date:** 2026-12-01  
**Environment:** KRIM Logistics Staging  
**Source function:** `public.krim_internal_market_activation_gate(bigint)`  
**Source prosrc MD5:** `48cb3cd9a80d398eb8acfb2dc0dec70d`

## Live source dependency verification

The captured 7,344-character PL/pgSQL body was split into source lines and its explicit `public.<table>` references were reconciled against live staging catalog columns. Ten public tables are referenced:

1. `krim_markets` — rowtype plus id, country_id, code, name, status, is_active.
2. `krim_countries` — id, iso2_code.
3. `krim_country_operating_packs` — id, pack_status, jurisdiction_code, pack_version.
4. `krim_country_pack_controls` — pack_id, mandatory, review_status, applicability, evidence_reference, reviewer_note, reviewed_by, expires_at, source_id.
5. `krim_market_regulatory_sources` — id, jurisdiction_code, review_status, effective_from, effective_until, created_by, reviewed_by, requirement_id, source_kind, evidence_reference.
6. `krim_locations` — country_id, is_active.
7. `krim_partner_capabilities` — coverage_country_id, organization_id, active, verification_status, effective_from, effective_until.
8. `krim_organizations` — id, status.
9. `krim_market_readiness_requirements` — id, mandatory, jurisdiction_code, requirement_code, category.
10. `krim_market_readiness_assessments` — market_id, requirement_id, status, evidence_reference, reviewer_note, expires_at.

Every referenced relation and every explicitly referenced column exists in live staging. The exact-source fixture defines all referenced columns, plus the referenced foreign-key relationships needed for its inserted baseline fixture rows. The test compiles the captured body against the fixture and asserts the compiled function's `prosrc` MD5 matches the live capture.

## Important interpretation

This verifies source/table-column compatibility for the gate's direct PL/pgSQL references. It does not prove full schema parity, RLS behavior, function privilege behavior, administrative RPC correctness, or the full market activation transaction. It is a focused disposable contract fixture.

The live function's gate logic uses `upper(v_market.code)` for market-readiness jurisdiction matching and `upper(krim_countries.iso2_code)` for country-pack matching. The fixture preserves this distinction; market code and country ISO2 code must remain consistent for each test market.

## Decision

The source dependency crosswalk is complete for the gate's ten direct table references. The exact-source CI result remains pending until GitHub reports the latest workflow run. No live database state was changed.