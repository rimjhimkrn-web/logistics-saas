# KRIM P0 — Partner assignment and capacity lifecycle audit
**Date:** 2026-12-01  
**Environment:** Production Supabase live catalog and row-count inspection  
**Change status:** Documentation only. No database, permissions, application runtime, or deployment changes.

## Executive finding

Partner quote award and partner acceptance are separate from confirmed physical capacity reservation. That separation is sensible as a workflow concept, but the current production lifecycle has a critical integration mismatch: the canonical reservation RPC creates `krim_capacity_reservations` and `krim_capacity_leg_bindings`, while the privileged assignment finalizer still requires the legacy `krim_partner_shipment_capacity_commitments` table. The finalizer does not accept a canonical reservation as its capacity proof.

As a result, the modern canonical capacity path and the older assignment-finalization path are not one coherent end-to-end lifecycle. Do not assume that a confirmed canonical reservation makes the assignment finalizable, or that an accepted/active assignment is dispatch-ready.

## 1. Quote award and offer creation

`public.krim_award_leg_partner_quote(bigint)` is SECURITY DEFINER; EXECUTE is granted to authenticated and service_role, not anon.

The inspected function:
- derives customer actor from `auth.uid()`;
- checks customer organization access and `quote.update` plus `shipment.update`;
- verifies the opportunity is open, partner quote eligible and not expired;
- requires a currently active, verified, compliant registered-business partner and exact-leg capability;
- checks shipment/customer and exact leg/active route-plan item identity;
- creates an assignment in `offered` state and records audit history.

It does **not** reserve capacity at award time. This is appropriate if capacity is reserved later by the partner acceptance/confirmation workflow; however, the downstream finalizer must consume the same canonical reservation model.

## 2. Partner acceptance

`public.krim_respond_to_partner_assignment(bigint,boolean,text)` is SECURITY DEFINER; authenticated and service_role can execute it; anon cannot.

The function derives the actor from `auth.uid()`, verifies partner organization access and `shipment.update`, locks the assignment, checks offer expiry, quote/opportunity bindings, partner verification/compliance and capability.

On acceptance it:
- changes assignment status to `accepted`;
- sets the shipment leg to `assigned` / assignment_status `accepted`;
- records tracking and audit events;
- when shipment is already `confirmed`, calls `krim_internal_finalize_partner_assignment`;
- when shipment is still `quoted`, defers finalization until customer quote acceptance.

For a missing leg ID in the non-multi-leg path, the function selects the first leg by sequence, or creates a new leg if none exists. This fallback is weaker than requiring an explicit exact-leg identity. It must be retired for the canonical route-plan workflow; do not let an ambiguous assignment silently bind to a first leg.

Acceptance itself is not proof of physical capacity. The assigned leg state must not be presented as dispatch-ready until the canonical reservation and exact-leg authorization gates pass.

## 3. Canonical capacity reservation

`public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)` is SECURITY DEFINER; authenticated and service_role can execute it; anon cannot.

The inspected implementation derives the partner actor from `auth.uid()`, validates assignment membership/permission, exact shipment and leg, future time window and idempotency key, and selects eligible approved capacity availability matching the partner, route, mode, schedule and capacity requirement. It creates a confirmed reservation and confirmed capacity binding, links the binding to the assignment, updates planned times, and writes reservation, binding and audit events.

This is the preferred canonical capacity evidence path. The exact identity constraints deployed in staging (reservation, binding, assignment, shipment and leg composite FKs) should be retained in any production reconstruction.

## 4. Critical mismatch: finalizer still uses legacy commitments

`public.krim_internal_finalize_partner_assignment(bigint)` is SECURITY DEFINER and executable only by service_role/postgres.

The inspected definition:
- requires shipment status `confirmed`;
- requires assignment status `accepted`;
- requires a partner quote;
- looks up `krim_partner_shipment_capacity_commitments` by assignment ID and requires `status='committed'`;
- checks the legacy commitment partner matches the assignment;
- for multi-leg plans, marks the assignment active and leg assigned, then counts legs as ready only when each has a committed legacy capacity commitment;
- for the single-leg path, likewise depends on legacy commitment.

It does not validate the canonical `krim_capacity_reservations` + `krim_capacity_leg_bindings` pair as its authoritative capacity proof.

This creates two separate capacity truths:
- canonical: confirmed reservation + confirmed exact-leg binding;
- legacy: committed partner shipment capacity commitment.

They must be reconciled into one source of truth before any production execution. A confirmed canonical reservation alone cannot be assumed to satisfy this finalizer.

## 5. Additional privileged activation functions

Two SECURITY DEFINER functions are service_role-only:

### `krim_internal.activate_partner_assignment(bigint,bigint,uuid,text)`
- checks an execution-readiness view reports ready;
- checks a supplied capacity binding only when a non-null binding ID is passed;
- creates an activation record and sets assignment status active;
- accepts `p_requested_by` as a caller-supplied UUID rather than deriving it internally.

This function's caller must be proven trusted and must supply actor identity from verified request context. The optional binding parameter is a design concern: the function should not activate a dispatchable assignment without a required, exact-leg confirmed reservation/binding pair. The readiness view's exact contents and the RPC's caller chain need deeper review.

### `krim_internal.create_capacity_binding(bigint,bigint,uuid,text)`
- service_role-only;
- creates a pending binding for a shipment/leg;
- accepts caller-supplied `p_requested_by`;
- does not itself establish confirmed physical reservation.

It is a request/record creation primitive, not proof of reserved capacity.

## 6. Current production records

Read-only counts returned zero rows in all inspected lifecycle tables:

| Table | Total rows | Active/pending states |
|---|---:|---:|
| `krim_shipment_partner_assignments` | 0 | 0 |
| `krim_capacity_reservations` | 0 | 0 |
| `krim_capacity_leg_bindings` | 0 | 0 |
| `krim_partner_shipment_capacity_commitments` | 0 | 0 |
| `krim_partner_assignment_activations` | 0 | 0 |

There is no current assignment/reservation record set to reconcile in these tables. Zero rows do not prove the future workflow is safe or integrated.

## 7. Required canonical lifecycle contract

1. Customer awards an eligible partner quote for an exact shipment leg; assignment is `offered`.
2. Partner accepts the exact-leg offer; assignment is `accepted`, not dispatch-ready.
3. Partner selects verified capacity and reserves it through the canonical reservation RPC.
4. Confirmed reservation and confirmed binding are linked to the same assignment, partner organization, shipment and exact leg.
5. A single canonical finalizer validates that same reservation/binding pair and current partner compliance/capability before changing assignment/leg lifecycle.
6. Road dispatch additionally requires verified driver, vehicle, licence and required documents; non-road modes must not inherit road-only checks.
7. Dispatch authorization revalidates the same assignment, reservation, binding and exact leg immediately before dispatch.
8. Driver pickup/transit requires current exact-leg dispatch authorization for single-leg and multi-leg shipments.
9. POD review and delivery completion remain separate, AAL2-protected and exact-identity bound.

## 8. P0 remediation / test gates

- Replace legacy commitment dependence in assignment finalization with canonical reservation/binding identity checks, or document a strictly controlled migration adapter with a single authoritative source.
- Remove first-leg fallback for missing assignment leg IDs in canonical flows.
- Make capacity binding mandatory for any activation state that can be interpreted as executable; reject null or mismatched binding IDs.
- Derive actor identity inside trusted service entry points; do not trust arbitrary `p_requested_by` UUIDs.
- Trace all service-role callers of the internal activation, binding creation and finalizer functions.
- Test missing reservation, expired/released reservation, wrong partner, wrong shipment, wrong leg, wrong availability owner, stale capability, stale compliance, reused idempotency key, partial multi-leg assignment, and concurrent reservation attempts.
- Verify notification/audit history remains consistent when acceptance is deferred, rejected, expired or retried.
- Do not migrate production until exact SQL provenance, schema constraints, caller chain and disposable-database negative tests are complete.

## Limitations

- Static catalog/function-body review and aggregate row counts only; no dynamic calls or test data inserted.
- The full caller graph for service_role-only routines remains open. Caller-supplied actor IDs are a risk to investigate, not proof of spoofing.
- No production or staging changes were made.
