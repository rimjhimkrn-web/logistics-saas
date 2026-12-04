# KRIM P0 — Byte-Identical Staging Market-Gate Source Fixture Added

**Date:** 2026-12-01  
**Source environment:** KRIM Logistics Staging  
**Source function:** public.krim_internal_market_activation_gate(bigint)  
**Source prosrc MD5:** 48cb3cd9a80d398eb8acfb2dc0dec70d  
**Source pg_get_functiondef MD5:** ca2eaa5e0d0e8555542442e5adab8f87

## Source capture

The live function's `prosrc` was retrieved from staging as base64-encoded UTF-8, decoded in the audit runner, and measured at 7,344 characters. The MD5 matches the live catalog result. The source body has been stored in `tests/market-baseline/staging-market-activation-gate-exact-prosrc.sql` under a test-only function name.

The test SQL asserts that the compiled test function's `md5(prosrc)` equals the captured live source MD5 before executing any gate assertions. This guards against accidental source drift in the fixture.

## Disposable schema dependencies

The fixture defines the ten tables referenced by the captured PL/pgSQL source with the columns/types used by the gate: countries, markets, operating packs, pack controls, regulatory sources, locations, organizations, partner capabilities, readiness requirements, and readiness assessments. It does not connect to Supabase and contains no production/staging credentials or row data.

The fixture inserts six catalogue markets marked active, 18 pending/unknown controls per country, 12 global readiness requirements, 10 India-specific requirements, and corresponding pending assessments. It then executes the exact captured prosrc body against all six and requires `eligible=false` plus a non-empty blockers array for each.

## Workflow wiring

The PostgreSQL 17 workflow now runs three SQL files in order:

1. `reconstructed-market-baseline-contract.sql`
2. `staging-market-activation-gate-contract.sql` (older behavior-oriented adapted test; retained but not represented as exact source)
3. `staging-market-activation-gate-exact-prosrc.sql` (byte-identical captured prosrc with MD5 assertion)

The workflow result for the newest commit has not yet been returned. The exact-source test is therefore PENDING, not passed.

## Safety boundaries

- No live KRIM RPC was invoked.
- No staging or production DDL/DML was executed.
- No live rows, permissions, RLS, policies, sequences, functions, or deployment settings were changed.
- The fixture is a focused gate contract, not a complete sanitized staging database clone. It does not validate every dependent function, trigger, policy, or full market activation RPC chain.
- The existing two `krim_audit_events` rows in staging are organization-created/member-added system events. They are not copied into the disposable fixture and must be preserved.
- Staging admin RPC ACL drift remains: request/approve/suspend activation and set-readiness-assessment are not authenticated-executable in the inspected staging snapshot; review-country-pack-control and set-country-pack-status are authenticated-executable. No ACL changes were made.

## Decision

**NO-GO for live staging migration.** This exact-source test must pass in CI, then the full governance schema/activation RPC dependencies and country metadata provenance must be reconciled before a staging-only seed proposal can be considered.