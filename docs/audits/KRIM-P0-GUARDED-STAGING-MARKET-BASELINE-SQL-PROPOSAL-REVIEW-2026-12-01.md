# KRIM P0 — Guarded Staging Market Baseline SQL Proposal Review

**Date:** 2026-12-01  
**Target:** staging only; proposal file under `docs/proposals/`, not a Supabase migration.

## Deliverable

Added `docs/proposals/krim-staging-market-baseline-reconstruction-2026-12-01.sql` as a guarded rehearsal script. It begins a transaction and ends with `ROLLBACK`; it is deliberately not stored in `supabase/migrations/` and must not be treated as an applied migration.

## Proposed changes

1. Add only three country catalogue rows: DE, SG and ZA. Use UN M49-backed ISO identity/region fields. ZA remains `is_active=false`. Optional country metadata remains unset.
2. Recreate the recovered country-pack baseline idempotently: one pack per country and the original 18 control definitions per pack. All controls remain mandatory, applicability unknown, review pending, with no source/evidence/reviewer.
3. Add six catalogue markets matching `config/markets.js`: AE, DE, GB, IN, SG and US. ZA is intentionally excluded because it is listed in `plannedMarkets`, not `catalogMarkets`. Currency and timezone are NULL pending independent ISO 4217/IANA validation.
4. Reuse the 22 existing staging readiness requirements; do not insert or modify requirement records. Add the expected 82 market assessments, all pending and without evidence/reviewer.
5. Add six explicit market activation-control rows, all `blocked`, with no request/approval/suspension identity or timestamps.
6. Insert no regulatory sources and no event history. Do not alter functions, RLS, grants, policies, triggers or sequences.

## Guard rails

- Exact pre-state row-count checks for all eight baseline tables.
- Stop if target country codes already exist, markets are no longer empty, governance event history is nonempty, country/pack jurisdictions are not one-to-one, mandatory readiness requirement counts differ, or any existing country pack/control is no longer in the pending baseline.
- All generated IDs are omitted; no production IDs or sequence resets.
- Post-insert checks require 249 countries, 6 catalogue markets, 249 packs, 4,482 pending controls, 22 requirements, 82 pending assessments, 6 blocked activation controls, zero regulatory sources and zero fabricated events.
- Any unexpected row, evidence state or activation state raises an exception and rolls back.

## Source cross-check

The proposed 18 control codes and definitions were compared against recovered source migration `20261104220000_krim_global_country_operating_pack_engine.sql`; all 18 codes match in order and their titles/domains/service scopes were copied from that source. The readiness requirements are already present in staging (22 rows); the recovered original seed migration `20261104205000_krim_global_market_readiness_registry.sql` is used as the source for the assessment relationship semantics, not to overwrite the existing requirement registry.

Market codes and country names follow `config/markets.js`. Market currency/timezone fields are deliberately NULL rather than copying unproven production metadata.

## Test coverage and limitations

The full-scope synthetic baseline fixture passed CI run `46617267933`, and the exact captured staging gate source test and exact recovered seed DML replay passed in the same market-baseline workflow. Those tests do not execute this exact proposal file against a complete KRIM schema clone.

Before any live staging execution, still required:
- Parse/replay this exact proposal against a disposable clone of the actual staging schema, including all real constraints, indexes, RLS/force-RLS, ACLs, sequences and event dependencies.
- Verify current staging backup/export and restore capability.
- Validate DE/SG/ZA field-level provenance and six market names; independently validate currency/timezone before populating those optional fields.
- Produce a tested rollback that deletes only rows attributable to this seed, after proving no operational dependents exist.
- Separate staging admin access tests and a fresh gate test after seed.

## Decision

**Proposal prepared; live migration remains NO-GO.** The script is a rollback-only rehearsal proposal, not an applied migration. No staging or production data, grants, RLS, functions, activation controls or sequences were changed. Market activation, corridor activation, booking, payments, refunds and partner settlement remain disabled.