# KRIM P0 — Exact Recovered Market Seed DML Replay Harness Added

**Date:** 2026-12-01  
**Source migrations:**
- `20261104220000_krim_global_country_operating_pack_engine.sql`
- `20261104205000_krim_global_market_readiness_registry.sql`

## What was added

Added `tests/market-baseline/recovered-market-seed-exact-dml.sql`. The test extracts and embeds the exact original INSERT seed statements from the two recovered migration files, rather than re-implementing their values in a hand-written seed.

The disposable PostgreSQL fixture models the relevant tables, identity columns, primary/unique constraints, foreign keys and status defaults. It seeds six synthetic countries and six active catalogue markets, then runs the recovered DML.

Assertions require:
- 6 country operating packs, each `research_pending`.
- 108 country-pack controls (18 per pack), mandatory, `unknown`, `pending`, and without source/reviewer evidence.
- 22 readiness requirements, all `draft` and without source provenance.
- 82 market readiness assessments, all `pending` and without evidence/reviewer identity.
- A second execution of the exact same seed DML leaves all four counts unchanged, proving idempotency for this fixture.

All test work is inside a transaction and ends with ROLLBACK. No KRIM production/staging credentials or live row data are used.

## Workflow

Updated `.github/workflows/krim-market-baseline-contract-harness.yml` to run this exact recovered-DML replay after the baseline and gate tests, including the exact captured staging gate prosrc test.

Commit containing the exact DML test: `a93b25f04afccc4359c68b2922e4220e8af350cd`. Workflow wiring commit: `2fff49933e9c616a233c2413342f2e0f8051f4b9`.

## Scope and safety

This is a focused disposable seed replay using the recovered original DML and a minimal fixture schema. It is not a complete KRIM staging schema clone; it does not validate all live constraints, RLS, grants, activation controls, or administrative RPC runtime. The exact staging market-gate test remains a separate captured-source contract.

No production or staging database was changed. No live migrations, seed SQL, grants, RLS, market activations, corridor activations, bookings, payments, refunds, or settlements were executed.

**Live staging migration remains NO-GO pending CI success, full schema/ACL reconciliation, country metadata provenance closure, and reviewed rollback-ready staging migration.**