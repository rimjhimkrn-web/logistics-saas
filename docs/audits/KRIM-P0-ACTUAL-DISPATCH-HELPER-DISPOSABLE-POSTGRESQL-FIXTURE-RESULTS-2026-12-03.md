# KRIM P0 — Actual Dispatch Helper Disposable PostgreSQL Fixture Results
Date: 2026-12-03

## Result
The disposable PostgreSQL 17 execution fixture passed on PR #283 and was expanded with additional fail-closed assertions.

- Expanded workflow run: `47121851750`
- Tested commit: `a2b3a4c0137e8b38ef7e1f28e92efa080ebe71c9`
- All eight returned PR workflows at this commit completed successfully.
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

## Important fidelity and scope limits
- The fixture is a minimal-schema executable port of the live Staging SQL predicates, not a byte-for-byte installation of the full production schema/function environment. Formatting and schema scaffolding differ; this workflow does not assert identical function-definition hashes.
- The positive path remains a single-leg AIR path. It does not yet exercise ROAD driver/vehicle eligibility, multi-leg plan item validation, subsequent-leg custody, or full concurrency/revocation races.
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
1. Add a ROAD positive case with exact driver assignment, profile, licence evidence, vehicle, binding and required vehicle documents.
2. Add multi-leg first-leg and subsequent-leg cases, including accepted custody transfer.
3. Add remaining negative cases for capability, operating pack, market/location coverage, evidence ownership and custody identity.
4. Add concurrency/revocation tests for capacity binding, reservation, partner assignment, compliance, service area, handover and custody.
5. Keep exact-driver trip-event wrapper testing separate and then combine it with the actual helper in the same disposable environment.
6. Perform separate live JWT/RLS certification only in a controlled non-production test environment.

## Safety decision
This is a successful initial disposable fixture milestone, not a deployment gate pass. Keep PR #283 draft/unmerged. Do not deploy helper changes to Staging or Production based on this test alone.
