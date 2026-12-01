# KRIM P0 Authenticated RPC Lifecycle Deep Review — 2026-12-01

## Scope and method

Read-only inspection of live production PostgreSQL function definitions, EXECUTE privileges and relevant function-body branches. Reviewed partner quote award/acceptance, capacity reservation, driver assignment/trip events, POD review, and warehouse transfer dispatch/receipt. No RPCs were invoked, no JWT impersonation was performed, no rows were changed, and no live shipment or warehouse operation was simulated.

## Executive result

- Reviewed 10 public RPCs. All 10 are SECURITY DEFINER, executable by authenticated, and not executable by anon.
- Partner and driver RPCs reviewed bind the acting user to auth.uid() and validate active organization membership/permission before sensitive actions.
- Driver acceptance performs current readiness checks: driver profile, licence validity and accepted front/back/identity evidence, assigned vehicle binding and verification, vehicle documents, shipment weight/payload, exact road leg, current partner compliance/capability and active approved service area.
- Driver trip events reject delivery completion, bind the event to the assigned driver and exact partner assignment/shipment/leg, and require current dispatch authorization before pickup/transit progression.
- POD verification requires AAL2, platform-admin permission, a reason, private evidence owned by the assigned driver, reviewer separation, and canonical internal delivery authorization.
- Warehouse transfer dispatch and receipt bind operators to the correct organization/facility, use row locks and idempotency, require separate dispatch/receipt operators, and place received stock into quality hold.
- Two partner lifecycle gaps remain confirmed: accepted-assignment retry can invoke the legacy finalizer without fresh eligibility checks; capacity-binding reuse does not validate the full binding/reservation identity tuple.

## Detailed findings

### P0/P1 — Accepted partner-assignment retry bypasses fresh eligibility revalidation

Function: `public.krim_respond_to_partner_assignment(bigint, boolean, text)`.

The function authenticates the caller, locks the assignment, and checks active organization access plus `shipment.update` permission before its idempotent branch. However, if the assignment is already accepted/active and the caller retries acceptance, the branch can call `public.krim_internal_finalize_partner_assignment()` when the shipment is confirmed. It does so before the normal-path checks for current partner organization state, current compliance, exact-leg capability, route/quote/opportunity consistency and other acceptance-time eligibility.

Impact: a partner whose compliance, capability or organization eligibility changed after initial acceptance may reach the legacy finalizer through an idempotent retry. The finalizer consumes legacy synthetic capacity commitments and does not recheck the canonical reservation/binding pair or current compliance. This is not evidence of exploitation; canonical capacity/assignment tables were empty in the prior production snapshot.

Required correction: idempotency must not skip authorization/currentness. On every retry, reload and validate exact quote/opportunity/shipment/leg/partner identity, active organization, current compliance, exact capability/service area, and canonical reservation/binding identity before returning or finalizing. The finalizer should reject calls lacking a validated canonical capacity reservation and binding, or be retired after all callers are migrated.

### P0/P1 — Capacity binding reuse accepts a weakly matched existing binding

Function: `public.krim_partner_reserve_shipment_leg_capacity(bigint, timestamptz, timestamptz, text)`.

The main path binds auth.uid(), active partner membership and `shipment.update`, accepted/active assignment, exact shipment and leg, current partner compliance and capability. It locks the leg and uses canonical reservation/binding tables.

However, the existing-binding reuse branch selects a binding by `shipment_leg_id` alone. If its status is held/confirmed and it references any held/confirmed reservation, the function links that binding to the current assignment and returns idempotent success. This branch does not fully compare the binding's shipment, reservation, partner organization, availability/resource owner, exact assignment linkage, requested time window, or reservation/binding identity pair before reuse.

The idempotency-key branch scopes the reservation lookup to the partner organization and checks the reservation's shipment and leg, but does not fully establish that the returned binding is the matching current binding for the same reservation/assignment and exact capacity availability identity.

Impact: stale, cross-linked or otherwise inconsistent records could be reused as proof of capacity if malformed state exists. The prior production snapshot had zero canonical capacity resources, availability records, reservations and bindings, so no existing live row was found to demonstrate exploitation.

Required correction: require exact equality across assignment, shipment, leg, partner organization, reservation, capacity availability, physical resource and requested time interval on every reuse path. Lock and revalidate all linked rows. Add the staging composite foreign keys to production only after data validation and migration reconciliation; add negative tests for cross-partner, cross-shipment, cross-leg and stale-reservation reuse.

### Positive control — Driver acceptance is strongly bound

Function: `public.krim_driver_accept_assignment(uuid)`.

The function selects the assignment only when `user_id=auth.uid()`, requires active driver membership, verified profile and unexpired licence, accepted front/back licence and identity documents, active verified vehicle bound to that driver, required approved/unexpired vehicle documents, exact accepted partner assignment, shipment/leg identity, payload fit, active partner compliance/capability and approved service-area coverage. It locks relevant assignment, vehicle, partner assignment, shipment and leg records. It does not provide a route for a driver to self-assign arbitrary work.

An already-accepted assignment returns idempotently only after driver/profile/vehicle/document checks. The partner assignment and shipment/leg consistency checks occur after that return. Add a consistency assertion before the idempotent return so stale or corrupted links cannot be silently treated as healthy.

### Positive control — Driver trip events enforce dispatch authorization and no self-declared delivery

Function: `public.krim_driver_record_trip_event(uuid, text, text)`.

Allowed events are pickup, in_transit and exception. Delivery completion is explicitly rejected and reserved for authorized POD verification. The function binds the assignment to auth.uid() and active driver membership, validates the exact partner assignment, shipment and leg, locks the records, and checks `private.krim_leg_dispatch_authorization_is_current(...)` before pickup/transit progression.

### Positive control — POD review is privileged and evidence-bound

Function: `public.krim_admin_review_delivery_pod(bigint, text, text)`.

Requires authenticated user, AAL2, `admin.platform`, valid decision and a 5–1000 character reason; locks a delivery POD in submitted/under_review state; rejects driver self-review; requires a private evidence object owned by the assigned driver; calls internal POD verification and delivery authorization; updates the driver assignment to delivered only after verify; and writes an audit event. This does not remediate the separately identified legacy `shipment_dispatches`/`shipment_requests` direct-write and trigger pathways.

### Positive control — Warehouse transfer dispatch and receipt have meaningful safeguards

Functions: `public.krim_warehouse_dispatch_transfer(...)` and `public.krim_warehouse_receive_transfer(...)`.

Dispatch checks authenticated user, finite positive quantity, approved operator access at both source and destination facilities, idempotency payload equality, source inventory ownership/quantity/released quality, active approved facilities, row locks and an audit event. Receipt checks destination operator access, a different operator from dispatcher, dispatched state, idempotency uniqueness, SKU/lot/unit consistency, and puts newly received inventory into quality hold. No warehouse transfer was performed during this audit.

## RPC privilege snapshot

All 10 reviewed public RPCs: authenticated EXECUTE = true; anon EXECUTE = false. All are SECURITY DEFINER with fixed empty search_path. SECURITY DEFINER and authenticated EXECUTE are not themselves defects; function-body checks are the authorization boundary and must be runtime tested.

## Required tests before any release

1. Partner retries acceptance after compliance expiry, capability suspension, organization suspension, quote expiry, assignment cancellation and capacity release; each must fail closed.
2. Capacity reuse with mismatched shipment, leg, partner, reservation, availability, resource, assignment and time window; each must fail closed.
3. Exact idempotency replay must be safe; replay with altered tuple must fail.
4. Driver acceptance with stale partner assignment/leg linkage must fail; valid same-driver replay must remain idempotent.
5. Driver pickup/transit with missing, revoked or stale dispatch authorization must fail.
6. Driver delivery event must fail; only independently reviewed POD may authorize delivery.
7. POD self-review, missing evidence, wrong evidence owner, AAL1 and wrong admin permission must fail.
8. Warehouse cross-organization/facility spoofing, same-person dispatch/receipt, altered idempotency payload, negative/NaN/infinite quantity and unreleased inventory must fail.

These tests have not been executed against the live KRIM schema. The existing synthetic PostgreSQL harness does not load these production function definitions.

## Decision

**Driver acceptance/trip/POD controls: static source review positive, runtime not tested.**
**Warehouse transfer controls: static source review positive, runtime not tested.**
**Partner acceptance retry: confirmed remediation gap.**
**Capacity reuse identity: confirmed remediation gap.**
**Production migration/deployment, dispatch, payments and partner settlement: NO-GO.**

No database grants, policies, function definitions, rows or deployment were modified.