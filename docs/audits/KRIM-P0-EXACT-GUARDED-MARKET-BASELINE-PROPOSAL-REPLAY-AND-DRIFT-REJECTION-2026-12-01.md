# KRIM P0 — Exact Guarded Market Baseline Proposal Replay and Drift Rejection

**Date:** 2026-12-01  
**CI:** `46619067189` (run 68), job `postgres-contract` — **PASS**.

## What was tested

The exact proposal file `docs/proposals/krim-staging-market-baseline-reconstruction-2026-12-01.sql` was executed against a disposable PostgreSQL 17 database after constructing a staging-shaped synthetic pre-state. The fixture models the relevant live table columns, identity columns, principal PK/unique/FK/check constraints, the eight target governance tables and the three event tables used by the proposal's guard checks.

Pre-state modeled:
- 246 countries, including AE/GB/IN/US.
- 246 operating packs and 4,428 controls (18 per pack).
- 22 existing readiness requirements (12 global, 10 India).
- Zero markets, readiness assessments, activation controls, regulatory sources and governance events.

## Positive replay result

The exact proposal ran successfully and its internal assertions observed:
- 249 countries after adding DE/SG/ZA.
- Six catalogue markets (AE, DE, GB, IN, SG, US); ZA remains inactive and is not a market.
- 249 country packs and 4,482 controls.
- 82 pending readiness assessments.
- Six blocked activation controls.
- Zero regulatory sources and zero fabricated governance events.

The proposal's explicit `ROLLBACK` executed. A separate post-rollback assertion verified that the database returned to the exact pre-state counts: 246 countries, zero markets, 246 packs, 4,428 controls, zero assessments and zero activation controls.

## Negative drift-rejection result

A second test inserted one synthetic unexpected market (`ZZ`) into the disposable database, then attempted to run the proposal again. The proposal rejected the changed pre-state with the expected `STOP: staging baseline changed` guard. A follow-up assertion confirmed the failed attempt did not modify the drifted fixture: it retained exactly one market, 246 countries, 246 packs and 4,428 controls.

## CI details

- Workflow: `KRIM reconstructed market baseline PostgreSQL contract harness`.
- Run: `46619067189` (run number 68).
- Steps passed: existing reconstructed baseline tests; exact guarded proposal replay; exact rollback pre-state assertion; drifted pre-state rejection; drifted-state immutability assertion.
- Earlier attempts exposed two harness-only quoting/terminator errors after the proposal itself had already replayed and rolled back successfully. Those workflow issues were corrected; the final run above is the verified pass.

## Limitations

This is a staging-shaped synthetic fixture, not a complete clone of the live KRIM staging database. It models the target tables' relevant columns and principal constraints but does not replay every live schema object, all dependent tables/FKs, RLS/ACLs, indexes, triggers or production/staging RPC definitions. It does not prove live backup/restore or live staging migration safety.

## Decision

**Exact proposal replay in the synthetic staging-shaped fixture: PASS.**  
**Live staging migration: still NO-GO.**

Before live execution, still required: full-schema staging clone/replay or an equivalently complete disposable environment; verified backup and restore; final source review for optional country metadata; dependent-row and rollback analysis; and explicit owner authorization.

No live staging or production data, sequences, permissions, policies, functions or activation state were changed by this test.