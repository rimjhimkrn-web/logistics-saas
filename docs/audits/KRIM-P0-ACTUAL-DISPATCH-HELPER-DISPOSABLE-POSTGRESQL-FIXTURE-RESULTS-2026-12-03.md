# KRIM P0 — Actual Dispatch Helper Disposable PostgreSQL Fixture Results
Date: 2026-12-03

## Result
The disposable PostgreSQL 17 execution fixture passed on PR #283 and was expanded with additional fail-closed assertions.

- Expanded AIR/negative-case workflow run: `47121851750` (success)
- ROAD positive/negative-case workflow run: `47122045646` (success)
- ROAD tested commit: `508ebef3de77e2a2c88eea3aef24ff9dd3264b6c`
- All eight returned PR workflows at the ROAD-tested commit completed successfully.
- Multi-leg custody fixture commit: `0b35ea6282b6a31b705d2b4fcb5b19558f80fc1e` (success; workflow run `47122239298`).
- All eight PR workflows at the multi-leg tested commit completed successfully.
- Result: SUCCESS
- Database: ephemeral GitHub Actions PostgreSQL 17 service container.
- Live Supabase writes: none.

## What executed
The fixture created a minimal synthetic relational schema and loaded the Staging dispatch authorization business predicates and dependency logic derived from the live Staging function definitions:
- `private.krim_leg_dispatch_authorization_is_current`
- `private.krim_partner_compliance_is_current`
- `private.krim_dispatch_handover_is_current`
- `private.krim_partner_capability_covers_shipment_leg`
- `private.krim_partner_has_active_service_area_for_location`

The fixture includes a synthetic `storage.objects` catalog with owner and metadata columns. This is a test boundary, not Supabase Storage authorization.

## Passing assertions
1. Valid constrained single-leg AIR dispatch authorization passes.
2. Removing the partner service-area coverage makes authorization fail.
3. Invalid warehouse evidence path makes authorization fail.
4. Cancelled capacity reservation makes authorization fail.
5. Expired partner compliance makes authorization fail.
6. Wrong shipment, leg, assignment and partner identity tuples all fail.
7. Origin-only service-area coverage fails the destination coverage requirement.
8. A remaining reserved warehouse allocation or absence of a picked allocation fails handover.
9. Unsupported evidence MIME type, oversized evidence object, and missing storage object all fail.

The SQL fixture first failed due to a missing closing parenthesis in the nested ROAD vehicle-document predicate. The failure was inspected from the actual GitHub Actions job log, corrected, and the workflow was rerun successfully.


## Supplemental revalidation — 2026-12-03

The fixture was extended after the earlier report snapshot. At commit `ffe6f80a5bbcd7a9a04d683f38f550d2a1a24990`, the actual dispatch-helper disposable PostgreSQL workflow run `47123286580` completed successfully. Its job log emitted a PASS notice covering:
- Inactive partner capability rejected.
- Suspended country operating pack rejected.
- Inactive market rejected; active market coverage independently verified for both origin and destination endpoints.
- Evidence record creator mismatch rejected.
- Storage object owner mismatch rejected.
- Existing AIR/ROAD, multi-leg custody, revocation, assignment, compliance, reservation, warehouse handover, evidence path, MIME and size assertions retained.

The first market-positive assertion incorrectly expected the entire dispatch authorization to pass while only market coverage had been changed; diagnostics showed both endpoint service-area predicates and the combined partner capability predicate were true. The assertion was narrowed to the intended service-area boundary. The corrected fixture passed. This does not establish full dispatch authorization for an otherwise incomplete scenario.

At the same commit, the Driver Assignment Identity PostgreSQL Fixture and staging Supabase isolation contract also completed successfully. The Exact Driver SQL Disposable PostgreSQL Fixture was still in progress at the time of this report update; do not describe all eight workflows as passed for this commit.

## Capability and service-area boundary expansion — 2026-12-03

At commit `b1b661a2c146e090f51a4bbb1835baab407ef9d8`, the actual dispatch-helper disposable PostgreSQL workflow run `47123655474` passed. Additional assertions now reject:
- Future-dated and expired partner capabilities.
- Capability maximum weight below the shipment's declared weight.
- Capability region mismatch.
- Service-area service type without a matching verified capability.
- Future-dated and expired partner service areas.
- Country operating packs whose next-review deadline has passed.

All eight workflows associated with the commit's push completed successfully: actual dispatch helper, exact-driver SQL fixture, driver assignment identity fixture, staging isolation contract, trip-event contract harness, trip-event SQL proposal structure, static link audit and driver HTML dependency audit. The actual-helper PASS log confirms the expanded boundary assertions executed. No live Supabase writes or deployments occurred.

## Capacity and route-reference revalidation expansion — 2026-12-03

At commit `b05c2853a11546e22117c833af0f2aeea15aed63`, all eight push-triggered PR workflows completed successfully. The actual dispatch-helper disposable PostgreSQL workflow run `47123968566` passed and its log confirmed the additional assertions:
- A released capacity binding blocks dispatch revalidation.
- A reservation owned by another organization blocks dispatch.
- A capacity binding linked to a different reservation blocks dispatch.
- A reservation reassigned to another shipment leg blocks dispatch.
- Null or zero shipment weight is rejected by capability validation.
- Inactive transport mode, destination location or route country is rejected.

These are sequential state-change checks inside one disposable PostgreSQL transaction. They do not simulate concurrent sessions, prove race-free locking, or certify production/Staging database behavior. No live Supabase writes or deployments occurred.

## Two-session PostgreSQL lock contract — 2026-12-03

The workflow at commit `e56a064a102d0fc1f33d59f7511b18c95acc1a95` completed all eight returned PR workflows successfully. The actual dispatch-helper workflow run `47124584661` executed `tests/dispatch-helper/concurrency-lock-contract.sql` and logged PASS for two independent PostgreSQL sessions:

- Session A holds a capacity resource row lock; session B's `FOR UPDATE SKIP LOCKED` query does not select that locked row, and the row becomes selectable after A rolls back.
- Session A holds a custody-style transaction advisory lock; session B cannot acquire the same key until A commits, and can acquire it after release.

The separate exact-driver SQL disposable fixture also completed its two-process pickup/revocation race assertion: exactly one pickup event remained and the concurrent retry failed closed after authorization was revoked. This tests the driver trip-event fixture scenario, not capacity reservation or custody RPC races.

**Scope limitation:** the new lock-contract test exercises PostgreSQL primitives with a synthetic capacity table and advisory lock key. It does not execute the complete KRIM capacity reservation or custody mutation RPC bodies, nor prove their full-schema invariants, isolation behavior, or production race safety. A next-stage integration fixture must install the reviewed mutation functions and their dependent schema in disposable PostgreSQL, then race the actual RPC calls. No live Production/Staging database writes, migrations, deployments, or merge occurred.

## Important fidelity and scope limits
- The fixture is a minimal-schema executable port of the live Staging SQL predicates, not a byte-for-byte installation of the full production schema/function environment. Formatting and schema scaffolding differ; this workflow does not assert identical function-definition hashes.
- Positive paths now include single-leg AIR and ROAD. ROAD eligibility has a passing disposable fixture with exact assigned driver, accepted licence documents, active vehicle binding and required approved vehicle document. Multi-leg plan and subsequent-leg custody tests passed in disposable PostgreSQL: first leg authorized; second leg denied without custody; second leg allowed after accepted custody; wrong receiving partner rejected. Full concurrency/revocation races remain untested.
- The `storage.objects` table is synthetic. Real Supabase Storage object ownership/authorization and storage API behavior are not tested.
- It does not exercise Supabase JWT, RLS, PostgREST, live triggers, real foreign keys, or live database transaction behavior.
- It is not a Production positive-path test and does not prove the Production helper is safe.
- The helper dependency definitions were inspected from Staging, but no functions or data were installed into the live Staging or Production projects.

## CI
At the tested commit, all eight returned PR workflow runs completed successfully:
- Actual dispatch helper disposable PostgreSQL fixture — `47099046061`
- Exact-driver SQL disposable PostgreSQL fixture — `47099046072`
- Driver assignment identity PostgreSQL fixture — `47099046069`
- Driver trip-event contract harness — `47099046249`
- Driver HTML Supabase dependency audit — `47099046051`
- Driver staging Supabase isolation contract — `47099046095`
- Static link audit — `47099046050`
- Driver trip-event SQL proposal structure — `47099046079`

## Next required tests
1. Add additional revocation/revalidation assertions for accepted custody and partner assignment state.
2. Add true multi-session concurrency tests for competing capacity claims and custody revocation/acceptance; document required locking/atomicity semantics before proposing any runtime change.
3. Build true concurrent transaction/race tests for capacity binding, reservation, partner assignment, compliance, service area, handover and custody.
4. Keep exact-driver trip-event wrapper testing separate and then combine it with the actual helper in the same disposable environment.
5. Perform separate live JWT/RLS certification only in a controlled non-production test environment.

## Safety decision
This is a successful initial disposable fixture milestone, not a deployment gate pass. Keep PR #283 draft/unmerged. Do not deploy helper changes to Staging or Production based on this test alone.
