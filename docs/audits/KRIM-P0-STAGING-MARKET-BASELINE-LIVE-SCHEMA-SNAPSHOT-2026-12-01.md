# KRIM P0 — Staging Market-Baseline Schema Snapshot and Contract Verification

**Date:** 2026-12-01  
**Environment:** KRIM Logistics Staging (qrpcivhdxobiaofppbkl)  
**Database:** PostgreSQL 17.11.0.018  
**Method:** Read-only Supabase schema inventory and SELECT-only catalog/data inspection. No migrations or writes were executed.

## Executive result

The staging database is reachable and healthy. A live schema snapshot has now been obtained for the eight country/market governance tables required by the proposed baseline reconstruction. This is a materially stronger basis than the earlier synthetic-only contract harness, but it is not a full database dump and does not yet permit a safe full-schema replay.

The GitHub Actions reconstructed market-baseline contract harness passed on run 46613313024 (run number 4). Its PostgreSQL 17 disposable service completed all steps successfully. That test remains a synthetic contract test; it does not load the KRIM staging schema or actual production seed migration bodies.

## Live staging project and table state

Project status: ACTIVE_HEALTHY. PostgreSQL engine: 17.

| Table | Rows |
|---|---:|
| krim_countries | 246 |
| krim_markets | 0 |
| krim_market_activation_controls | 0 |
| krim_market_readiness_requirements | 22 |
| krim_market_readiness_assessments | 0 |
| krim_country_operating_packs | 246 |
| krim_country_pack_controls | 4,428 |
| krim_market_regulatory_sources | 0 |

The 22 readiness requirements comprise 12 global and 10 India-specific mandatory requirements. All 22 currently have source_review_status='draft'.

## Schema facts verified from live staging

- All eight tables have RLS enabled.
- krim_country_operating_packs and krim_country_pack_controls have FORCE RLS enabled.
- krim_countries has a unique code, primary key id, and ISO2 lookup index.
- krim_markets has a unique code, generated identity primary key, country FK, and country/status indexes.
- krim_market_activation_controls has a primary key/FK on market_id; allowed operational statuses are blocked, pending_second_approval, active, and suspended; default is blocked.
- krim_market_readiness_assessments has unique (market_id, requirement_id), foreign keys to markets and requirements, and status default pending.
- krim_country_operating_packs has unique jurisdiction_code, pack status default research_pending.
- krim_country_pack_controls has unique (pack_id, control_code), mandatory default true, applicability default unknown, review status default pending; source FK is RESTRICT.
- krim_market_regulatory_sources has requirement FK, source-kind/review-status/effective-date/HTTPS/SHA-256 checks.
- The two public catalogue tables krim_countries and krim_markets have authenticated SELECT policies with USING (true). No other policies were returned for the six governance tables in this query. This is a policy snapshot, not a complete effective-privilege or API-exposure analysis.
- No user-defined triggers were found on these eight tables in the live staging snapshot.

## Corrected reconstruction scope

The three missing country rows are not the only work item, but existing staging country packs and controls already cover all 246 current country rows. The expected result after adding DE, SG, and ZA is:

| Item | Current | Expected after a carefully scoped staging reconstruction |
|---|---:|---:|
| Countries | 246 | 249 |
| Country operating packs | 246 | 249 |
| Country-pack controls | 4,428 | 4,482 |
| Markets | 0 | 6 |
| Market activation controls | 0 | 6, all blocked |
| Readiness requirements | 22 | 22, unchanged |
| Readiness assessments | 0 | 82, all pending |
| Regulatory sources | 0 | 0, unchanged |

The six proposed catalogue markets are AE, DE, GB, IN, SG, and US. Market rows must resolve country_id by ISO code in the target environment and omit the identity id. The three missing country records must be inserted by ISO code without copying production IDs. Country metadata must be validated against authoritative sources and existing production metadata before any SQL is prepared.

The country-pack and control baseline seed must be applied only for the three missing jurisdictions, using the recovered original engine migration's definitions and conflict keys. Do not re-seed existing packs or controls wholesale.

## Safety and limitations

- Read-only live staging inspection only; no SQL DDL/DML, RPC invocation, migration, grant, policy, or RLS change.
- Production was not accessed or changed in this pass.
- The snapshot covers the eight relevant tables, not all 391 public tables or every dependency schema.
- Effective grants, sequence privileges, API exposure settings, and all dependent foreign-key references still need to be captured before a replayable staging fixture can be called complete.
- The market contract harness passed, but it is synthetic and does not prove live KRIM runtime behavior.
- No staging market activation, corridor activation, booking, payment, refund, or partner settlement is authorized by this report.

## Next required work

1. Capture effective table/sequence grants and all FKs referencing country/market rows.
2. Capture exact definitions of the recovered country-pack and readiness migrations, then map their inserts to the live staging constraints/defaults.
3. Build a disposable PostgreSQL fixture from a sanitized staging schema export (schema only, no row data) and replay the proposed inserts there.
4. Add negative assertions that every market remains blocked, every assessment remains pending, all country packs remain research_pending, all controls remain pending, and the operational market gate rejects all six.
5. Only after those checks, prepare—not apply—a staging-only migration proposal and rollback plan.