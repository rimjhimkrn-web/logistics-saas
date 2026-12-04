# KRIM P0 — Reconstructed driver trip-event authorization SQL proposal

Date: 2026-12-03  
Status: **PROPOSAL ONLY — NOT EXECUTED**

## Scope

A paired remediation proposal was prepared for the driver trip-event RPC and a new private exact-driver authorization helper. The existing shared four-argument dispatch helper is intentionally unchanged because it is called by dispatch authorization, trip-event recording, operations readiness, and partner exception resolution.

## Changes proposed

1. Add `private.krim_driver_trip_event_authorization_is_current(..., p_driver_assignment_id, p_driver_user_id)`.
2. The new helper first requires the existing generic exact-leg dispatch authorization helper to pass.
3. It then independently verifies the exact driver assignment ID and user ID against partner assignment, shipment, leg and organization.
4. It checks active driver membership, accepted assignment, verified driver, current licence, accepted front/back/identity documents, verified active vehicle, active driver-vehicle binding, and required current vehicle documents.
5. The trip-event RPC calls the new helper for every ROAD pickup and transit event.
6. Early idempotent returns are moved until after current assignment, shipment, leg, partner assignment and exact-driver authorization checks.
7. Exception reporting remains outside the dispatch authorization gate; delivery remains prohibited and POD-only.

## Caller compatibility

The existing generic helper remains unchanged. Existing callers in dispatch authorization, operations readiness, and partner exception resolution retain their current signature and behavior.

## Important limitations

- This is reconstructed from current Staging function definitions, not recovered original migration SQL.
- The SQL proposal preserves the existing public RPC body except for the helper call and idempotency ordering, but still requires full SQL diff review.
- It assumes the listed driver/vehicle document schema remains unchanged. Verify all columns and enum/status values in both environments before deployment.
- It does not resolve the separate Production dispatch-authorization composite-FK gap.
- It has not been executed against a complete disposable KRIM schema. Existing PostgreSQL fixture covers only the separate driver-assignment composite-FK schema contract.
- Static/synthetic tests cannot certify live JWT/RLS, SQL concurrency, or production authorization.

## Required next validation

1. Build a disposable schema with the actual required table definitions and helper dependencies, not simplified guessed columns.
2. Apply this paired SQL proposal there.
3. Add SQL/JWT tests proving another driver's verified profile cannot authorize this driver's event.
4. Test stale retries after authorization revocation; they must fail instead of returning success.
5. Test exception reporting while dispatch is stale and ensure it remains available to the assigned driver.
6. Test concurrent duplicate pickup/transit and ensure only one event is written.
7. Verify function owner, SECURITY DEFINER, search_path, volatility, and exact grants.
8. Review the generated function diff line by line before any staging deployment.

## Release decision

**NO-GO.** This is not a migration and has not been deployed. No live database objects, permissions, rows or workflows were changed.


## Follow-up schema binding review — 2026-12-03

A read-only Staging catalog inspection confirmed the relevant columns exist for the proposed exact bindings. The proposal was hardened to require:

- The active vehicle-driver binding's `driver_profile_id` to equal the exact verified profile.
- Each driver verification document to match the exact profile, user and organization.
- Each required vehicle document to match the vehicle's organization as well as vehicle ID and document type.
- An unknown or NULL transport-mode code to fail closed rather than pass a SQL `<>` comparison.

This was a schema-column inspection only. It does not compile or execute the function body, prove that all status values are semantically correct, or replace full disposable-schema/JWT/concurrency tests.


## Constraint-alignment correction and first executable SQL fixture

A direct inspection of Staging CHECK constraints found that `krim_driver_profiles.verification_status` permits `pending`, `in_review`, `verified`, `rejected`, and `expired`—not `approved`. The proposed exact-driver helper was corrected to require exactly `verified`. Vehicle documents separately permit `approved`, while driver evidence documents permit `accepted`; those distinct states remain intentionally distinct.

Added a disposable PostgreSQL 17 fixture that:
- Creates a minimal isolated schema with the actual inspected column names and relevant status constraints represented.
- Applies the paired proposal SQL through psql.
- Executes the new SQL helper with two drivers attached to the same partner assignment.
- Verifies exact driver succeeds, cross-driver substitution fails, rejected driver evidence fails, and revoked vehicle binding fails.

Scope: this fixture compiles the SQL helper against representative disposable tables and creates the paired PL/pgSQL RPC, but does not execute the full RPC body, exercise real Supabase JWT/RLS, or reproduce all production triggers, grants, indexes, or dependencies. It is a focused SQL contract fixture, not a full KRIM clone.


### Extended public RPC execution fixture

The disposable PostgreSQL fixture was extended to execute the proposed public RPC as well as the exact-driver helper. Its test dispatch-authorization dependency is a controllable fixture stub, not the live KRIM helper. It verifies:
- a current authorized ROAD pickup is recorded once;
- after the fixture revokes dispatch authorization, a duplicate pickup retry raises an authorization error rather than returning idempotent success or creating another event;
- an exception can still be reported by the assigned driver while dispatch authorization is stale.

Latest run: GitHub Actions `47096847929`, PostgreSQL 17 disposable fixture, **SUCCESS** at branch head `bee49999`. All seven relevant workflows at that head completed successfully.

This improves SQL execution confidence but does not validate the actual shared dispatch helper, live Supabase JWT/RLS, real table triggers/constraints, or concurrent transaction behavior.


### Concurrent duplicate-pickup SQL test

Added a PostgreSQL 17 two-session race test. A disposable trigger delays the first pickup insert while its transaction holds the driver-assignment row lock. Two independent psql sessions then invoke the same pickup RPC for the same driver assignment. Both calls complete successfully; the second waits for the first transaction, observes the committed pickup state/event, and follows the post-authorization idempotent return. A final assertion confirms exactly one pickup event and assignment status `pickup_complete`.

Latest run: GitHub Actions `47097232847`, **SUCCESS**, head `e7831d7d`. Log confirms the two concurrent calls returned and the one-event assertion passed.

This test validates same-assignment duplicate pickup serialization in the isolated PostgreSQL fixture. It does not prove behavior under Supabase JWT/RLS, actual KRIM triggers and full schema, multiple database nodes, transaction isolation changes, or concurrent revocation of capacity/authorization rows. Transit concurrency and cross-event races remain untested. The fixture dispatch-authorization dependency is still a controlled stub.


### Authorization revocation race and transit retry tests

A new race scenario revokes the fixture dispatch authorization from a trigger during the first pickup transaction, while that transaction holds the driver-assignment row lock. A second independent psql session submits the same pickup. The test asserts exactly one request succeeds, the competing request fails closed after it acquires the assignment lock and re-checks authorization, one pickup event exists, the assignment remains `pickup_complete`, and authorization is now revoked.

Latest run: `47097529011`, **SUCCESS**, code head `3d4a67c0`. Logs show one expected authorization error for the competing session and the final one-event/revoked-authorization assertion passed.

The SQL fixture was then expanded to execute an authorized pickup followed by an authorized `in_transit` event, and to verify that duplicate pickup and duplicate transit retries both fail closed after dispatch authorization is revoked. Latest fixture run: `47097704197`, **SUCCESS**, code head `bd9a1960`.

Coverage remains limited to the disposable PostgreSQL contract model. The authorization helper is a controllable table-backed stub; the race revokes authorization at the fixture trigger boundary rather than testing the live helper's internal capacity/partner rows. No true simultaneous transit race or production JWT/RLS concurrency is claimed. Real Staging/Production remain untouched.
