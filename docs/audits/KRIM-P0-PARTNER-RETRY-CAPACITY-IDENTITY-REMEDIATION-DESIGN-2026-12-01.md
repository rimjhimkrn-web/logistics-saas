# KRIM P0 Partner Assignment Retry and Capacity Identity Remediation Design — 2026-12-01

## Status

Design-only remediation specification based on read-only production catalog and function-body review. This is not executable migration SQL. No production or staging schema, grants, rows or functions were changed.

## A. Partner assignment idempotency must revalidate current eligibility

Target RPC: `public.krim_respond_to_partner_assignment(bigint, boolean, text)`.

### Required control flow

1. Authenticate and bind actor to `auth.uid()`; require active membership and `shipment.update` as currently implemented.
2. Lock the assignment, shipment, exact shipment leg, partner organization, quote and opportunity in a deterministic lock order.
3. Validate exact identity tuple: assignment ID, shipment ID, shipment_leg_id, partner_organization_id, partner_quote_id, quote/opportunity, route-plan item and customer ownership must agree. Do not select the first leg or create a fallback leg when the assignment leg is absent; fail closed and repair data through a separate audited operation.
4. Revalidate partner organization is active, registered business, identity verified and approved; require `private.krim_partner_compliance_is_current(partner_organization_id)`.
5. Revalidate exact-leg capability and currently active approved service-area coverage for the leg's mode and endpoint countries/locations. Capability alone is not a substitute for service-area, lane or capacity validation.
6. Revalidate quote/opportunity status, validity/deadline, assignment response deadline, shipment state and cancellation/terminal state.
7. Require the canonical reservation and capacity binding for this exact assignment, shipment, leg and partner before finalization. The legacy synthetic `krim_partner_shipment_capacity_commitments` row is not sufficient proof of physical capacity.
8. Only after all checks pass may the function return an idempotent success or invoke a finalizer. If already accepted/active but current eligibility has expired or been revoked, return a stable failure code; do not silently repair/finalize.
9. The finalizer itself must repeat critical checks because it is privileged and has more than one caller. Prefer making it accept the exact assignment and reservation/binding identifiers and revalidate them transactionally.
10. Emit an audit event for rejected stale retries without disclosing another organization's compliance state.

### Invariants

- A retry never upgrades or finalizes an assignment that is no longer currently eligible.
- Idempotency means safe repetition of the same authorized operation, not a bypass around current authorization.
- No missing-leg fallback, inferred leg, or arbitrary first-leg selection.
- No finalization from legacy synthetic capacity commitment alone.
- The assignment's `capacity_binding_id` must equal the exact binding whose reservation is confirmed and belongs to the same partner, shipment and leg.

## B. Capacity reservation reuse must validate the complete identity tuple

Target RPC: `public.krim_partner_reserve_shipment_leg_capacity(bigint, timestamptz, timestamptz, text)`.

### Required tuple for every reuse path

Lock and join the current assignment, shipment, leg, binding, reservation, availability and physical resource. Require all applicable relationships to match:

- assignment.id = requested assignment ID;
- assignment.shipment_id = leg.shipment_id = binding.shipment_id = reservation.shipment_id;
- assignment.shipment_leg_id = leg.id = binding.shipment_leg_id = reservation.shipment_leg_id;
- assignment.partner_organization_id = reservation.organization_id = availability.organization_id = resource.organization_id;
- assignment.capacity_binding_id = binding.id, and binding.reservation_id = reservation.id;
- binding.capacity_availability_id = reservation.capacity_availability_id = availability.id;
- availability.capacity_resource_id = resource.id (where resource-backed availability is used);
- reservation and binding are in mutually consistent held/confirmed states and neither is released, expired or cancelled;
- reservation hold expiry is null only where the reservation state/policy explicitly permits it; held reservations must have a future non-null expiry;
- requested start/end interval is valid and contained by availability and resource booking windows;
- capacity amount and unit match the shipment leg requirement and the availability/resource unit;
- current partner organization, compliance, capability, service area and lane checks still pass.

Never select a binding using `shipment_leg_id` alone and then attach it to a new assignment. If a binding already belongs to another assignment, return conflict and require a separate reviewed reassignment flow. Never mutate an old reservation's identity to make it fit a new request.

### Idempotency-key semantics

- Scope keys to the authenticated partner organization and canonical operation.
- Persist or derive a request fingerprint covering assignment, shipment, leg, availability/resource, requested capacity/unit and requested interval.
- Exact replay with identical fingerprint returns the same reservation/binding.
- Reuse of the same key with any changed tuple returns an idempotency conflict.
- Re-read and lock the linked binding/reservation before returning the replay result; do not trust a key match alone.

## C. Production relational integrity changes to prepare after reconciliation

Production currently has single-column foreign keys for binding → shipment, leg, reservation, availability and assignment → binding. The reviewed staging environment has stronger composite identity constraints. Production currently lacks the corresponding composite constraints.

Candidate constraints, subject to exact type/unique-key verification and duplicate/orphan preflight:

1. `krim_shipment_legs`: unique `(id, shipment_id)`.
2. `krim_capacity_reservations`: unique `(id, shipment_id, shipment_leg_id)` and (if needed) unique `(id, organization_id, shipment_id, shipment_leg_id, capacity_availability_id)`; nullable fields require careful MATCH semantics and should not be blindly added.
3. `krim_capacity_leg_bindings`: unique `(id, shipment_id, shipment_leg_id, reservation_id)` only if the intended cardinality and nullability permit it; prefer exact staging definitions after source recovery.
4. Binding `(shipment_leg_id, shipment_id)` → leg `(id, shipment_id)`.
5. Binding `(reservation_id, shipment_id, shipment_leg_id)` → reservation `(id, shipment_id, shipment_leg_id)`.
6. Assignment `(shipment_leg_id, shipment_id)` → leg `(id, shipment_id)`.
7. Assignment `(capacity_binding_id, shipment_id, shipment_leg_id)` → binding `(id, shipment_id, shipment_leg_id)`.
8. Reservation `(shipment_leg_id, shipment_id)` → leg `(id, shipment_id)`.
9. Reservation `(capacity_availability_id, organization_id)` → availability `(id, organization_id)`.

Do not implement this candidate list as-is. First recover the exact staging migration definitions, verify referenced unique keys and nullable semantics, run duplicate/orphan preflight queries, and replay on a disposable PostgreSQL database. Add constraints NOT VALID only where operationally safe, validate separately, and plan lock/statement timeout windows.

## D. Required real-schema runtime test matrix

| ID | Scenario | Expected result |
|---|---|---|
| PARTNER-RETRY-001 | Same accepted assignment, still eligible, exact same reservation/binding | Idempotent success; no duplicate commitment/event |
| PARTNER-RETRY-002 | Retry after partner compliance expiry | Reject; no finalization |
| PARTNER-RETRY-003 | Retry after partner organization suspension | Reject; no finalization |
| PARTNER-RETRY-004 | Retry after capability suspension/expiry | Reject; no finalization |
| PARTNER-RETRY-005 | Retry after service area expiry/revocation | Reject; no finalization |
| PARTNER-RETRY-006 | Retry after quote/opportunity expiry or cancellation | Reject; no finalization |
| PARTNER-RETRY-007 | Assignment points to another shipment's leg | Reject; no mutation |
| PARTNER-RETRY-008 | Assignment has null leg | Reject; no auto-create/first-leg fallback |
| CAP-REUSE-001 | Exact same assignment/reservation/binding tuple replay | Return same binding and reservation |
| CAP-REUSE-002 | Binding leg matches but shipment differs | Reject |
| CAP-REUSE-003 | Binding leg/shipment match but partner differs | Reject |
| CAP-REUSE-004 | Reservation shipment or leg differs from binding | Reject |
| CAP-REUSE-005 | Availability/resource owner differs from reservation organization | Reject |
| CAP-REUSE-006 | Binding linked to another assignment | Reject; no reassignment |
| CAP-REUSE-007 | Reservation expired/released/cancelled | Reject |
| CAP-REUSE-008 | Held reservation has null or elapsed hold expiry | Reject or expire atomically |
| CAP-REUSE-009 | Requested interval outside availability/resource window | Reject |
| CAP-REUSE-010 | Same idempotency key, altered interval/capacity/unit | Idempotency conflict |
| CAP-REUSE-011 | Two concurrent requests for same remaining capacity | At most one succeeds; no overbooking |
| CAP-REUSE-012 | Partner A attempts to reuse Partner B reservation | Reject with no information leakage |

## E. Rollout order

1. Recover exact staging migration source SQL and identify the intended composite constraints; do not merge historical branch wholesale.
2. Write corrected RPC definitions as a new, explicitly reviewed migration if original SQL cannot be recovered.
3. Build a disposable PostgreSQL integration environment from a reconciled schema subset or full schema; load real function bodies and policies, not synthetic lookalikes.
4. Execute the full matrix with separate JWT subjects and organizations, including concurrent capacity tests.
5. Verify audit events, notification dependencies, retries and rollback behavior.
6. Apply to staging only after migration baseline is reconciled and a backup/restore drill succeeds.
7. Re-run negative authorization tests, lifecycle E2E, smoke tests and catalog diff.
8. Production rollout requires explicit release approval, a tested rollback, and zero unresolved P0 findings.

## Decision

**Remediation design: COMPLETE.**
**Executable migration SQL: NOT PREPARED / BLOCKED on source reconciliation.**
**Actual-KRIM runtime tests: NOT EXECUTED.**
**Staging/production changes: NONE.**
**Dispatch activation: NO-GO.**