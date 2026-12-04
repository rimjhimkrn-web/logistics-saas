# KRIM P0 — Market-Gate Exact-Source Harness Failure and Boundary Fix

**Date:** 2026-12-01  
**Failed run:** `46615568008` (run 31)  
**Corrective commit:** `52db9892029cb46faa18fb1fc647b19352452a3f`

## Observed failure

The first exact-source harness attempt compiled the captured PL/pgSQL body but its test MD5 assertion failed:

`Captured source hash mismatch: ea27a9776626c0d80c9386ad5e4a2b71`

The failure occurred before any gate assertions. It was a fixture-boundary issue: the captured `prosrc` already included its leading and trailing newline bytes, while the SQL wrapper added an additional newline at both boundaries.

## Correction

The test wrapper was changed to preserve the captured source's original leading and trailing bytes exactly. The expected live staging `prosrc` MD5 remains `48cb3cd9a80d398eb8acfb2dc0dec70d`. The next workflow run is `46615720501` (run 35) and was in progress at the time of this report.

## Status

- First exact-source attempt: **FAILED** at source-hash assertion; no gate assertions executed.
- Corrected boundary fixture: committed; CI rerun **PENDING**.
- Exact recovered market seed DML replay: added to the same workflow; its execution is also pending because the earlier run stopped at the preceding exact-source test.

No KRIM database was accessed by this test. No staging/production data, schema, permissions, RLS, functions, sequences, market states, bookings, payments, refunds or settlements were changed.