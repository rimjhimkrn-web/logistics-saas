# KRIM P0 Privileged Dispatch Finalizer — Minimal Remediation Proposal

**Date:** 2026-12-01  
**Status:** Audit proposal only — no implementation or database changes  
**Compared environments:** Production and staging Supabase projects  
**Production activation:** NO-GO

## Executive finding

The two privileged dispatch finalizers are byte-for-byte definition-identical in production and staging. Neither currently enforces the canonical exact-leg dispatch authorization and confirmed physical capacity reservation at its own mutation boundary.

The readiness function has a partial guard: for active multi-leg plans it calls the current-authorization helper, which checks exact-leg authorization/currentness and the associated physical capacity/custody state. The single-leg branch does not require that helper. The privileged finalizers do not call the helper directly, so they rely on upstream readiness/caller behavior that is not a sufficient invariant for a privileged state-changing function.

## Live definition fingerprints and ACLs

Read-only catalog comparison on 2026-12-01:

| Function | Production definition MD5 | Staging definition MD5 | SECURITY DEFINER | Authenticated EXECUTE (prod/stage) | service_role EXECUTE |
|---|---|---|---|---|---|
| `krim_dispatch_shipment(bigint,text,jsonb)` | `fffda15dd5109db937a38affb76a6037` | Same | Yes | No / No | Yes / Yes |
| `krim_internal_dispatch_assigned_shipment(bigint)` | `2412b768eb4f3d597f7512a52b9de188` | Same | Yes | No / No | Yes / Yes |
| `krim_operations_dispatch_readiness()` | `66bd2f88f09cc8634fe4252e36a6b82a` | Same | Yes | Yes / No | Yes / Yes |

All three functions have an empty configured search_path in the live definitions reviewed. This is positive hardening, but it does not replace authorization and lifecycle checks.

## Function-by-function findings

### A. `krim_dispatch_shipment(p_shipment_id, p_notes, p_metadata)`

Observed behavior:
- Requires `auth.uid()`, then checks shipment state and selects the first assigned leg with a partner.
- Checks organization access and `shipment.dispatch` permission for that selected leg.
- Finds an accepted/active partner assignment for that shipment and leg.
- Requires a current `krim_partner_shipment_capacity_commitments` row.
- Checks partner compliance and partner capability.
- Calls `krim_transition_shipment(..., 'dispatched', ...)`.
- Reads or inserts/updates `shipment_dispatches` and creates shipment/audit events.

Missing at this function's own boundary:
- No call to `krim_authorize_leg_dispatch`.
- No call to `private.krim_leg_dispatch_authorization_is_current(...)`.
- No direct verification of `krim_capacity_leg_bindings` and `krim_capacity_reservations`.
- It operates at shipment level, selects the first assigned leg, and touches the legacy dispatch table.

Risk: a shipment-level finalizer can move the shipment and create legacy dispatch side effects without proving the exact leg's canonical authorization and physical reservation. The current legacy dispatch path is independently under remediation because its insert/status synchronization can bypass verified POD.

### B. `krim_internal_dispatch_assigned_shipment(p_assignment_id)`

Observed behavior:
- Loads and locks the partner assignment and shipment.
- Requires shipment status assigned, accepted/active assignment, quote link, exact shipment-leg ID, legacy capacity commitment and accepted driver assignment.
- Validates driver membership, driver profile/licence, vehicle, binding and required documents.
- Evaluates shipment readiness and operations readiness.
- Sets `krim_shipments.status='dispatched'`, inserts tracking/partner execution/audit events.

Missing at this function's own mutation boundary:
- No call to `krim_authorize_leg_dispatch`.
- No call to `private.krim_leg_dispatch_authorization_is_current(...)`.
- No direct validation of a confirmed `krim_capacity_leg_bindings` row joined to a confirmed `krim_capacity_reservations` row for the exact shipment, leg and partner.
- Relies on legacy `krim_partner_shipment_capacity_commitments` plus readiness evaluation.

Risk: a service-role finalizer can write the canonical shipment dispatched state and events without directly proving the same exact-leg authorization invariant required by the canonical dispatch workflow.

### C. `krim_operations_dispatch_readiness()`

Observed behavior:
- Returns per-assignment readiness and blockers.
- For active multi-leg plans, checks exact active route-plan item, accepted driver assignment, and `private.krim_leg_dispatch_authorization_is_current(...)`.
- For non-multileg/single-leg branch, the current-authorization helper is not required; it checks partner capability instead.
- The currentness helper is the component that validates exact authorization/current state and its linked physical reservation/binding.

ACL difference:
- Production allows authenticated EXECUTE; staging denies authenticated EXECUTE. Both allow service_role.
- This is an ACL drift finding. Do not simply grant or revoke until every frontend, RPC, Edge Function and operations caller is mapped and the returned readiness data's visibility is reviewed.

## Important caller and identity caveat

The finalizers are SECURITY DEFINER and service_role-executable, while `krim_dispatch_shipment` also requires `auth.uid()` and checks user/partner permissions. The precise deployed caller identity/JWT propagation and complete service-role call graph must be proven before changing function ACLs, signatures or invocation patterns.

The repository search index did not return indexed callers for these function names. That is not proof there are no callers. The main branch currently contains 20 Edge Function entrypoints; the previously inspected driver GPS/tracking functions do not constitute an exhaustive caller trace. Before changing or retiring either finalizer, enumerate all frontend, RPC, workflow, cron, Edge Function and external integration call sites.

## Minimal correction design — not executable SQL

### 1. Establish one canonical exact-leg invariant

For every dispatch mutation, require all of the following for the same tuple:

`(shipment_id, shipment_leg_id, partner_assignment_id, partner_organization_id)`

- Partner assignment is accepted/active and binds the exact shipment and leg.
- The exact leg is assigned and not already dispatched/terminal.
- An active dispatch authorization exists and passes `private.krim_leg_dispatch_authorization_is_current(shipment_id, shipment_leg_id, partner_assignment_id, partner_organization_id)`.
- The authorization's capacity binding is confirmed and points to a confirmed physical reservation.
- The reservation belongs to the same shipment, leg and partner organization.
- The driver/vehicle/licence/document and custody requirements appropriate to the leg's transport mode and sequence remain current.
- Idempotency is enforced; no second dispatch or duplicate events.

### 2. Keep authorization creation in the authenticated partner path

Do not call `krim_authorize_leg_dispatch` blindly from a service-role finalizer. It uses `auth.uid()` and `shipment.dispatch` permission by design.

Preferred sequence:
1. Authenticated partner user invokes canonical authorization after readiness.
2. Authorization is created/returned with its idempotency key.
3. A narrowly scoped internal finalizer verifies the current authorization tuple and reservation immediately before mutation.
4. The finalizer mutates only that exact leg and emits idempotent canonical events.
5. Shipment aggregate status is derived from leg state, not used as a substitute for leg authorization.

If an operations/admin dispatch path is required, design a separate explicit authorization contract for that actor (permission, AAL2 where appropriate, audit actor, approval context). Do not impersonate a partner user or manufacture `auth.uid()` in a service-role call.

### 3. Finalizer A: retire shipment-wide legacy dispatch semantics

`krim_dispatch_shipment` selects the first leg and writes `shipment_dispatches`. It should not be used as a canonical multi-leg dispatch primitive.

Preferred migration:
- First migrate and verify every caller to the leg-scoped authorization/finalization workflow.
- Replace legacy dispatch writes with a read-only historical projection or a separately controlled compatibility adapter.
- Then fail closed/retire the old mutation path and remove grants only after caller graph and regression tests prove no supported journey depends on it.
- Do not drop legacy tables or records during this remediation.

### 4. Finalizer B: guard the exact leg immediately before write

For `krim_internal_dispatch_assigned_shipment`:
- Resolve and lock the exact partner assignment and exact leg.
- Validate the currentness helper for every leg, including single-leg shipments.
- Explicitly verify the helper-bound authorization refers to the same partner assignment and partner organization.
- Require the exact confirmed physical capacity binding/reservation; legacy capacity commitment alone is insufficient.
- Preserve driver/vehicle/document readiness checks and route-plan/custody checks.
- Only then update the leg's dispatch state and emit events.
- Make retry idempotency depend on the exact authorization/leg tuple, not merely shipment-wide status.

### 5. Readiness function

- Make readiness results consistent for single-leg and multi-leg shipments.
- A leg must not report dispatch-ready unless the exact authorization and physical reservation requirements are met.
- Resolve production/staging EXECUTE ACL drift after tracing all callers.
- Keep readiness as a diagnostic/preflight function; the finalizer must repeat critical checks under lock.

## Legacy bypass must be remediated separately

Neither finalizer correction closes the known legacy path:
- Authenticated partner dispatch insertion can target a shipment request without sufficient binding to the actual assignment.
- Legacy dispatch status synchronization can set delivered timestamps.
- Direct legacy shipment status updates can transition picked_up/in_transit to delivered without canonical verified POD.

Required separate work:
1. Migrate supported UI/API callers away from legacy mutation paths.
2. Preserve legacy records for read-only history and reconciliation.
3. Deny legacy delivery completion unless a verified canonical POD is linked to the exact shipment/leg/assignment.
4. Enforce dispatch insert partner/assignment/shipment identity consistency.
5. Only then tighten legacy grants/policies/triggers.

## Required verification before implementation

1. Complete frontend, Edge Function, cron, workflow and RPC caller graph for both finalizers and readiness function.
2. Retrieve exact migration source history for the current live function definitions, not just historical file-name matches.
3. Compare all dependent functions, triggers, table constraints, RLS policies, grants and event consumers.
4. Confirm the currentness helper semantics for single-leg, multi-leg, non-road and exception-recovery states.
5. Build a disposable database from reviewed schema/migration lineage; no production data.
6. Implement the smallest candidate patch only in the disposable environment.
7. Execute the negative-test matrix and positive controls in that environment.
8. Re-run staging-specific tests only after isolation, cleanup and user-approved window are confirmed.
9. Prepare rollback, monitoring and operational release plan before production approval.

## Explicit non-actions

This document does not:
- Create or apply a SQL migration.
- Change any function, trigger, grant, policy, table or record.
- Disable or retire a live function.
- Change frontend or Edge Function code.
- Create fixtures or run tests.
- Deploy to staging or production.

## Decision

**NO-GO for dispatch activation and production remediation deployment.**

The minimal direction is to make exact-leg authorization plus confirmed physical reservation a mandatory, locked precondition in every dispatch mutation path, then retire shipment-wide legacy mutation semantics only after callers are migrated. Implementation is blocked by incomplete caller tracing, migration lineage reconciliation and lack of a confirmed disposable test environment.
