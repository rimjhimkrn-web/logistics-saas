# KRIM P0 — Market-Gate Fixture Variable Collision Corrected

**Date:** 2026-12-01  
**Failed run:** `46615875908` (run 38)  
**Correction commit:** `f461419d6c2b4523d615d3dcb91fbc47d3e0e315`

## Failure

The exact staging gate source hash assertion passed after the source-boundary correction. The test then failed while inserting readiness assessments:

`record "m" is not assigned yet`

The fixture's PL/pgSQL DO block declared a record variable `m` for later gate iteration. The recovered seed-like assessment INSERT also used `m` as a SQL table alias. PL/pgSQL resolved that alias as the unassigned record variable.

## Correction

Renamed the SQL table alias from `m` to `mk` in the assessment fixture INSERT. This changes only fixture SQL, not the captured gate function body. A fresh byte-for-byte comparison against staging `prosrc` confirmed the test function source remains exactly 7,344 characters and matches the live source.

## Verification status

- Exact source hash: **passed in run 38** (the test progressed beyond the hash assertion).
- Gate behavior assertions: not yet executed in that run because fixture setup failed first.
- Recovered original seed DML replay: not reached in that run.
- Corrected workflow rerun: pending.

No live staging or production objects, records, grants, RLS policies, functions, or migration ledgers were modified.