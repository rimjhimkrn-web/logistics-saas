# Driver POD exact-leg integrity remediation — implementation gate

**Date:** 2026-11-29  
**Branch:** `fix/driver-pod-exact-leg-2026-11-29`  
**Status:** Draft specification only. No executable migration or hosted database changes.

## What was inspected

Read-only source inspection of:

- `supabase/migrations/20261106001500_add_authenticated_driver_pod_submission.sql`
- `supabase/migrations/20261115150904_support_leg_scoped_delivery_pod_and_completion.sql`
- `supabase/migrations/20261115210000_harden_delivery_pod_idempotency_and_search_path.sql`
- `supabase/migrations/20261115210100_correct_pod_coalesce_resolution.sql`
- `supabase/migrations/20261115210200_stabilize_driver_pod_evidence_order.sql`
- `app/driver/module-10-proof-of-delivery.html`
- `app/driver/staging/page-11-proof-of-delivery.html`
- `docs/remediation-pending/2026-11-16-driver-pod-exact-leg-evidence-binding.md`

## Confirmed critical gap

The authenticated wrapper `public.krim_driver_submit_delivery_pod(uuid,text,text,text)`:

1. Resolves a driver assignment owned by `auth.uid()`.
2. Requires active driver membership and `in_transit` state.
3. Resolves its partner assignment using partner assignment ID, shipment ID, partner organization and accepted/active status.
4. **Does not compare `partner_assignment.shipment_leg_id` with `driver_assignment.shipment_leg_id`.**
5. Builds driver evidence metadata and passes it to the internal POD creator.

The internal function `public.krim_internal_submit_delivery_pod(bigint,text,text,text,jsonb)` independently resolves and locks the partner assignment, shipment and partner leg, but treats `driver_assignment_id` and `driver_evidence` inside caller-supplied JSON as sufficient proof. It does not independently resolve the driver assignment and prove the same exact shipment, leg, partner organization and submitting user.

Consequently, the wrapper can associate a driver's assignment for one leg with a different partner assignment leg if the remaining shipment and organization conditions match. The internal helper does not independently close that gap.

This is a **cross-leg evidence binding defect**, not a broken HTML link.

## Required code correction

### A. Authenticated driver wrapper

- Lock and validate the driver assignment.
- Require non-null driver-assignment `shipment_leg_id`.
- Resolve and lock the linked partner assignment.
- Require exact equality of:
  - partner assignment ID;
  - shipment ID;
  - shipment leg ID (non-null on both sides);
  - partner organization / driver organization.
- Require partner assignment accepted/active and driver assignment still eligible/in-transit.
- Resolve the exact leg and require its shipment and partner organization match.
- Preserve active driver membership and caller ownership checks.
- Derive evidence records from database rows and storage ownership, not browser-supplied metadata.

### B. Internal POD creator

Do not trust `driver_assignment_id` or evidence JSON as authorization. Independently:

- Parse and validate the driver assignment UUID.
- Lock the driver assignment and verify its linked partner assignment, shipment, exact non-null leg and organization match the POD assignment.
- Verify driver assignment user equals the authenticated submitting user for the public driver path; if service-role/internal submission is needed, use an explicit, narrow trusted-principal contract rather than trusting JSON.
- Query `krim_driver_delivery_evidence` and `storage.objects` to prove each submitted object exists in the private `krim-driver-evidence` bucket, is owned by the submitting user, and belongs to this exact driver assignment.
- Validate registered MIME type, byte size, canonical object path and evidence type from persisted rows.
- Build the immutable evidence snapshot server-side in deterministic order.
- Keep exact leg, active route-plan item, in-transit state, recipient-field bounds and current lifecycle guards.
- Keep internal helper EXECUTE unavailable to `anon` and `authenticated`; preserve service-role/postgres-only trust boundaries.

### C. Retry and lifecycle

- Same assignment, leg, recipient and evidence snapshot returns the existing POD idempotently.
- Changed driver assignment, leg, evidence object, recipient or signature is a conflicting retry.
- A cancelled, reassigned or non-transit driver/partner assignment cannot create a new POD.
- Do not change a submitted/verified POD or its evidence during retry.
- Keep submission separate from verification and delivery authorization. A submitted POD must never itself mark a shipment delivered.

## Required behavioural test matrix

| Scenario | Expected result |
|---|---|
| Driver assignment leg A + partner assignment leg B | Reject in public wrapper |
| Same mismatch, direct internal helper call with forged JSON | Reject |
| Null driver or partner leg | Reject |
| Different shipment IDs | Reject |
| Different partner/driver organization | Reject |
| Correct exact-leg pair + owned private evidence | Accept in isolated staging |
| Evidence path fabricated or no storage object | Reject |
| Evidence object owned by another driver | Reject |
| Wrong bucket, assignment path, MIME or oversized object | Reject |
| Forged evidence JSON without matching DB evidence rows | Reject |
| Active multi-leg plan but leg is not current plan item | Reject |
| Driver assignment cancelled/reassigned before submission | Reject |
| Same exact payload retry | Return same POD ID; no duplicate events |
| Same retry key/pair with changed evidence or recipient | Conflict |
| Two concurrent identical submissions | One POD record and one event set |
| Driver attempts to verify own POD | Reject |
| Authenticated/anon direct EXECUTE on internal helpers | Privilege test fails |
| Verified POD without delivery authorization | Shipment remains not delivered |
| Authorized verified POD on final leg | Existing exact-leg delivery state machine proceeds once |

Tests must assert persisted POD, evidence references, tracking event, partner execution event, audit event, reviewer identity and final shipment/leg status. Include rollback assertions when any insert or event write fails.

## UI state

The current driver POD page explicitly says submission is paused and does not expose an active upload/submit action. Keep it fail-closed until the backend correction and tests are complete. Do not present the current static preview as a working submission journey.

## Release gate

Do not enable POD submission or delivery completion until:

1. migration history is reconciled and the patch is based on the verified current schema;
2. function owners, grants, RLS and storage policies are inspected;
3. SQL compiles in a disposable database;
4. all behavioural tests above pass, including cross-leg forged metadata and concurrency;
5. the same suite passes in staging with synthetic driver/partner/leg/evidence fixtures;
6. browser E2E verifies the authenticated UI, file upload, submission, review and delivery authorization.

## Safety decision

POD submission remains **PAUSED / NO-GO**. This branch contains specification only. No production or staging rows, schema, storage objects or function definitions were changed.
