# KRIM P0 — Driver trip-event RPC and dispatch-helper parity audit

Date: 2026-12-03  
Scope: Read-only Production/Staging function-definition and constraint comparison.  
Status: **Confirmed gaps — no live changes made.**

## Executive result

The Production and Staging implementations are materially different. The public RPC and private helper must be remediated as one atomic, reviewed function pair. Copying only one function is unsafe.

- Production RPC MD5: 05f98f8165c77a6e2dfa6c5db2d5631e (7,971 characters).
- Staging RPC MD5: 46266b5fd91f130e69273908b8106827 (7,736 characters).
- Production helper MD5: c7db4ab595ecb0f1100a7b94a8892617 (2,908 characters).
- Staging helper MD5: 924e95457628c02929718e44ba370c9d (6,963 characters).

Both RPCs are SECURITY DEFINER, VOLATILE, fixed empty search_path, owned by postgres; authenticated/service_role execute and anon is denied (previous metadata audit). Both helpers are SECURITY DEFINER, STABLE, fixed empty search_path, postgres-owned; helper execute is not a public API. Preserve these properties unless a separately reviewed security decision changes them.

## Confirmed behavior differences

### 1. Production skips dispatch-currentness for single-leg journeys

Production RPC computes whether an active multi-leg plan exists and calls the helper only when the event is pickup/in-transit AND the plan is multi-leg. Therefore the single-leg path does not check the canonical dispatch authorization helper at all.

Staging RPC calls the helper for every pickup/in-transit event. Staging helper supports a tightly constrained single-leg route when there is no active plan: exactly one non-cancelled leg, sequence 1, no plan item, and exact origin/destination/mode match to the shipment.

### 2. Production helper is multi-leg-only

Production helper joins an active multi-leg plan and exact route-plan item. It has no single-leg branch and no ROAD driver/vehicle verification branch.

Staging helper supports both exact active multi-leg and constrained single-leg journeys. For ROAD it also checks accepted driver assignment, active driver membership, verified driver, current licence, accepted front/back/identity evidence, verified active vehicle, exact active driver-vehicle binding and required current vehicle documents.

### 3. Production RPC lacks ROAD driver/vehicle validation

Production RPC itself checks that multi-leg events are ROAD, but does not independently validate the accepted/verified driver and vehicle evidence. Because its helper lacks that branch, Production currently has no equivalent check in this function pair.

Staging RPC requires ROAD for pickup/in-transit and delegates current driver/vehicle eligibility to its helper.

### 4. Both RPCs return idempotent success too early

Both implementations check for an existing pickup/in-transit event and return the assignment before validating linked partner assignment identity/status, shipment and leg non-terminal state, current dispatch authorization, capacity, partner compliance/capability, custody for subsequent legs, or current ROAD driver/vehicle eligibility.

A retry can therefore report success after dispatch authorization or another execution prerequisite has become stale/revoked. It does not insert a duplicate event, but the success result is misleading and can mask a revoked authorization. Revalidation must happen before the idempotent return.

### 5. Exception handling

Both RPCs allow an exception event without requiring current dispatch authorization, after driver assignment ownership/membership and linked shipment/leg/partner checks. Preserve this operational safety behavior. Do not require active dispatch capacity or current authorization to report a real incident. Keep delivered prohibited from this RPC; delivery remains canonical POD review only.

### 6. Dispatch authorization table constraints differ

Staging has three additional exact-identity composite FKs on dispatch authorizations: exact capacity binding + reservation + shipment + leg; exact partner assignment + shipment + leg + partner + capacity binding; exact reservation + shipment + leg + partner organization.

Production has only the corresponding single-column FKs in the inspected catalog. The exact composite FK proposal must be handled as a separate schema parity workstream, not silently bundled into a function replacement.

## Required implementation shape

1. One helper validates either an active multi-leg plan with exact plan item, or a single non-cancelled leg with no active plan and exact shipment route/mode match.
2. Require exact assignment, shipment, leg, partner organization, capacity binding and reservation identity.
3. Require current partner compliance and capability, current handover, and accepted previous-leg custody when sequence > 1.
4. For ROAD, require driver assignment, membership, verified profile/licence/evidence, active verified vehicle, exact binding and required current vehicle documents.
5. RPC invokes this helper for every pickup and in-transit request, regardless of single/multi-leg plan.
6. Idempotent duplicate checks occur only after currentness and terminal-state validation.
7. Exception reporting remains available for the correctly assigned driver even when dispatch authorization/capacity/compliance is stale; preserve strict ownership and tenant checks.
8. Driver RPC never marks delivered; POD review remains the only completion route.
9. All writes (trip event, assignment, leg/shipment status, tracking event, partner execution event) remain one transaction.
10. Preserve mode-specific behavior; do not impose ROAD licence/vehicle checks on air/sea/rail workflows that do not use a driver-operated leg.

## Dispatch table constraints — observed

Production has the primary key, individual foreign keys and unique (partner_organization_id, idempotency_key) constraint.

Staging retains those and adds the three composite FKs listed above. Do not copy these without confirming supporting unique indexes and validating all existing rows. This audit did not apply or validate a proposed DDL change.

## Validation plan

The current 30-test Node harness is a synthetic contract model and is not execution of the SQL. The PostgreSQL 17 fixture validates the driver-assignment composite identity FK only. Before any staging SQL change:
- recover exact migration lineage or clearly label the change reconstructed;
- produce one reviewed helper + RPC definition pair;
- run SQL-level tests using a disposable PostgreSQL schema with required tables and dependencies;
- add JWT-authenticated positive/negative tests for single-leg, multi-leg, stale retry, exception, tenant mismatch and ROAD docs;
- test concurrent duplicate pickup/transit and transaction rollback;
- inspect all callers and ensure no alternate direct-write path bypasses the RPC;
- compare grants, owner, search_path, volatility and helper execution grants before/after.

## Decision

**NO-GO for driver pickup/transit production operations.** No Production or Staging function, grant, constraint, RLS policy or row was modified. The current work is a read-only audit and implementation contract, not a deployment.

## 7. Caller inventory and exact-driver binding refinement

A separate catalog source scan found helper call sites in:

- `public.krim_authorize_leg_dispatch(bigint,text)` — Production and Staging.
- `public.krim_driver_record_trip_event(uuid,text,text)` — Production and Staging.
- `public.krim_operations_dispatch_readiness()` — Production and Staging.
- `public.krim_partner_resolve_driver_exception(uuid,text)` — Staging only.

This means changing the existing helper signature is not a safe isolated edit. In particular, Staging's partner-exception resolution and readiness RPCs call the four-argument helper. Any helper signature change must include an explicit caller-by-caller migration and compatibility plan.

A further exact-driver issue was identified in the Staging helper's ROAD eligibility subquery: it searches for an accepted driver assignment matching the partner assignment, shipment, leg and organization, but does not bind that row to the exact `p_assignment_id` and authenticated `v_user` currently being processed by `krim_driver_record_trip_event`. The public RPC does bind its selected assignment to `auth.uid()`, but the helper's ROAD evidence check can be satisfied by another accepted driver assignment for the same partner assignment. The RPC therefore needs an additional exact-assignment driver/vehicle eligibility check, or a new private helper with explicit driver-assignment ID and user ID arguments. Do not silently change the existing shared helper signature until all callers are reconciled.

Required added tests:
- exact driver assignment is verified, not merely another accepted assignment on the same partner assignment;
- another driver's verified profile/vehicle cannot satisfy the current driver's pickup/transit eligibility;
- partner dispatch authorization and operational readiness remain callable with unchanged contracts;
- partner exception resolution still restores progress only when the original driver's exact eligibility and dispatch currentness are restored.
