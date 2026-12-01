# KRIM P0 — Exact Staging Market-Gate Disposable Contract Test Results

**Date:** 2026-12-01  
**Commit tested:** 57593665e9476ca49bdf531264ec588d17adf3dc  
**Workflow:** KRIM reconstructed market baseline PostgreSQL contract harness  
**Run ID:** 46614206506  
**Run number:** 13  
**Result:** SUCCESS

## Execution result

The PostgreSQL 17 disposable service initialized successfully. Checkout completed. The workflow executed both:

1. tests/market-baseline/reconstructed-market-baseline-contract.sql
2. tests/market-baseline/staging-market-activation-gate-contract.sql

The combined isolated contract step completed successfully. The second script installs the captured staging gate function body into a disposable test database and evaluates six active catalogue markets against deliberately incomplete operational evidence. It asserts that each market returns eligible=false and a non-empty blockers array.

This establishes that the captured gate body, when run against the fixture's incomplete state, fails closed for all six proposed catalogue markets. It does not execute the live Supabase RPC, and the fixture is not a complete staging-schema replay.

## Additional CI on the same commit

| Workflow | Run ID | Result |
|---|---:|---|
| Reconstructed market baseline PostgreSQL contract harness | 46614206506 | Success |
| Production smoke checks | 46614206276 | Success |
| Atomic shipment creation contract harness | 46614206189 | Success |
| Dispatch identity contract tests | 46614205335 | Success |
| Free tenant-isolation harness | 46614205453 | Success |
| RPC and endpoint source dependency scan | 46614206051 | Success |
| Legacy shipment dependency scan | 46614206945 | Success |
| Customer intake contract checks | 46614206842 | Success |
| Static link audit | 46614206004 | Success |

All listed jobs completed successfully. These checks are repository/static or synthetic isolated tests; none constitutes a live KRIM production/staging user-JWT integration test.

## Decision

The exact captured staging market-gate contract test is now PASS. The reconstructed baseline SQL contract is also PASS in disposable PostgreSQL.

**Migration decision remains NO-GO.** Before any staging seed is considered, the remaining required work is a fuller sanitized staging schema fixture including the gate's complete dependent object definitions, exact seed-body reconciliation, effective privilege/sequence verification, and an end-to-end dry run. This test result does not authorize live staging writes or market activation.

No live database objects, rows, grants, RLS policies, sequences, functions, markets, corridors, bookings, payments, refunds, or settlements were changed.