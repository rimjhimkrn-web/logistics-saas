# KRIM P0 Legacy Shipment/Dispatch Caller-Chain and Canonical Transition Audit — 2026-12-01

## Scope

Read-only review combining the production catalog, function definitions, cron commands, and repository source call-site inventory (1,133 source files, 270 literal RPC call sites, 18 dynamic/nonliteral RPC call sites). Follow-up inspection covered partner dispatch UI, accepted-load UI, pickup/tracking UI, and the legacy bridge. No RPC was invoked and no database or application behavior was changed.

## 1. Frontend and RPC dependency trace

### Canonical partner assignment and driver path

- `public/partner/accepted-loads.html` reads `krim_shipment_partner_assignments`, responds through `krim_respond_to_partner_assignment`, and reserves capacity through `krim_partner_reserve_shipment_leg_capacity`.
- `public/partner/dispatch-assignment.html` reads canonical accepted assignments and calls `krim_list_dispatchable_drivers` and `krim_assign_driver_to_partner_shipment`.
- The live `krim_assign_driver_to_partner_shipment` function is SECURITY DEFINER, authenticated-executable and anon-denied. It binds the actor to `auth.uid()`, checks `shipment.dispatch`, exact accepted partner assignment and shipment leg, active compliant partner/capability/service-area, active verified driver, accepted licence evidence, verified bound vehicle and mandatory vehicle documents, and vehicle payload fit. It creates a canonical `krim_driver_assignments` row and audit event. It does not write `shipment_dispatches` or `shipment_requests`.
- `public/partner/dispatch-execution.html` is only a redirect to the partner workspace; it is not an independent dispatch executor.
- `public/pickup-tracking.html` uses `krim_get_shipment_tracking` and `krim_record_operational_milestone`, not legacy dispatch/request tables. Milestone recording is a server RPC; the page does not directly update shipment status.

### Literal source inventory result

The existing source scanner covered 1,133 source files and identified 270 literal RPC call sites across 126 unique RPC names, plus 18 dynamic/nonliteral RPC call sites. Its shipment-related literal hits include canonical assignment, driver, dispatch readiness, POD review, capacity, tracking and warehouse RPCs. No literal client call to `krim_dispatch_shipment` or `krim_internal_dispatch_assigned_shipment` was present in the inspected inventory. Dynamic call sites require manual follow-up; a negative literal scan is not proof of no external caller.

## 2. Production legacy function dependency findings

Production catalog search identified these functions with legacy table references:

| Function | Legacy reference | Effective execute access |
|---|---|---|
| `accept_partner_shipment(bigint)` | `shipment_requests` | service_role only; SECURITY DEFINER |
| `accept_shipment_quote(bigint)` | `shipment_requests` | service_role only; SECURITY DEFINER |
| `create_partner_payout(bigint)` | `shipment_requests` and legacy financial tables | service_role only; SECURITY DEFINER |
| `create_shipment_financial(bigint,numeric)` | `shipment_requests` | service_role only; SECURITY DEFINER |
| `krim_dispatch_shipment(bigint,text,jsonb)` | `shipment_dispatches`; canonical shipment/assignment tables | service_role only; SECURITY DEFINER |
| `krim_internal_dispatch_assigned_shipment(bigint)` | canonical shipment/assignment/driver tables and legacy capacity commitment | service_role only; SECURITY DEFINER |
| `sync_shipment_delivery_time()` | `shipment_requests` | trigger function; SECURITY DEFINER |
| `sync_shipment_status_from_dispatch()` | `shipment_dispatches` and `shipment_requests` | trigger function; not SECURITY DEFINER |

No direct SQL function-body caller of either legacy dispatch RPC was found in the bounded production catalog scan. No active `cron.job` command directly referenced either function or either legacy table. This does not cover external schedulers, secrets-driven edge invocations, dynamically assembled SQL, or every frontend indirect path.

## 3. Two privileged dispatch routines still bypass canonical dispatch authorization

### `krim_dispatch_shipment(bigint,text,jsonb)`

- Service-role only; no authenticated or anon EXECUTE.
- Chooses the first assigned shipment leg rather than requiring an explicit leg ID.
- Checks organization access and `shipment.dispatch`, accepted partner assignment, current legacy `krim_partner_shipment_capacity_commitments`, current compliance and shipment capability.
- Does not call `krim_authorize_leg_dispatch` or `private.krim_leg_dispatch_authorization_is_current`.
- Does not require an accepted canonical driver assignment or verified vehicle before dispatch.
- Transitions the shipment to `dispatched`, then inserts/updates a legacy `shipment_dispatches` row and writes events/audit.

### `krim_internal_dispatch_assigned_shipment(bigint)`

- Service-role only; no authenticated or anon EXECUTE.
- Checks accepted assignment, quote linkage, leg ID, legacy capacity commitment, accepted driver assignment, driver membership/profile/licence, vehicle binding/documents/payload, shipment-wide readiness and operations readiness.
- Still does not call `krim_authorize_leg_dispatch` or the exact currentness predicate.
- Uses synthetic legacy capacity commitments rather than the canonical reservation + binding pair.
- Does not revalidate an exact authorization immediately before transition, and dispatches a shipment-wide status rather than a leg-scoped dispatch authorization event.

These are privileged routines, not direct user RPC exposure in the inspected grants. Their existence remains a backend safety/dependency risk if any service-role Edge Function, workflow or external operator can invoke them. Keep both disabled/retired until the complete caller inventory proves no required path and a replacement is tested.

## 4. Current production caller evidence and limits

- Repository literal scan found no direct client invocation of the two legacy dispatch RPCs.
- Bounded production function-body search found no additional SQL function calling either routine.
- Cron command scan returned no direct job references.
- `krim_assign_driver_to_partner_shipment` is used by the canonical partner dispatch-assignment page and writes canonical driver assignment only.
- The `krim-legacy-bridge.js` exposes generic table insert/update/upsert/delete methods. It preserves legacy client access in principle; this file itself does not hard-code either legacy table name. Dynamic use of the generic bridge remains a source-audit limitation.
- The 18 dynamic/nonliteral RPC call sites, Edge Function environment configuration, external scheduler secrets and manually invoked service-role paths need explicit review before retiring service-role functions.

## 5. Required safe retirement / transition design

1. Establish an explicit service-role RPC allowlist for dispatch; default deny legacy dispatch functions and document every permitted caller.
2. Replace all operational dispatch paths with one canonical sequence: accepted exact partner assignment → exact shipment leg → confirmed canonical capacity binding/reservation → verified road driver/vehicle checks where mode requires them → `krim_authorize_leg_dispatch` → immediate currentness revalidation → leg-specific dispatch event.
3. For non-road modes, use mode-specific capacity/evidence requirements; do not require road-driver checks for air/sea/rail.
4. Remove the first-assigned-leg fallback. Require an explicit leg identity throughout multi-leg workflows.
5. Do not use `krim_partner_shipment_capacity_commitments` as proof of physical capacity; require the exact canonical reservation/binding tuple.
6. Keep legacy `shipment_dispatches` and `shipment_requests` read-only for historical display until all dependencies are replaced. Do not allow legacy delivered state to drive canonical shipment state or completed-shipment metrics.
7. Replace the legacy status trigger chain only after notifications, history, tracking and admin audit consumers are migrated to canonical events.
8. Reconcile the 3 delivered-labelled historical request rows as unverified legacy statuses; do not count as verified deliveries absent POD/customer/partner evidence.
9. Test direct partner spoofing, wrong shipment/leg, missing authorization, revoked authorization replay, missing capacity binding, wrong reservation owner, no driver acceptance, expired licence/vehicle evidence, non-road mode, multi-leg shipment, duplicate idempotency key, POD-only delivery completion and external caller denial.
10. Do not revoke production grants or drop triggers until exact migration history is reconciled and disposable integration tests pass.

## 6. New source dependency scanner added

Added `scripts/krim-legacy-shipment-dependency-scan.py` and `.github/workflows/krim-legacy-shipment-dependency-scan.yml` to the audit branch. The workflow emits only relative path, line number and matched token, with no source excerpts or secrets. Its run/artifact has not yet been observed; therefore it is not counted as completed validation.

## Decision

**Canonical UI path:** uses canonical assignment, capacity, driver and tracking RPCs.
**Legacy delivery pathway:** remains vulnerable through legacy table policies/triggers.
**Privileged legacy dispatch RPCs:** service-role only, but do not enforce the canonical dispatch authorization contract.
**Direct callers found:** none in the bounded SQL caller scan, cron scan or literal source inventory.
**External/dynamic caller closure:** incomplete.
**Database changes:** none.
**Dispatch activation / migration deployment:** NO-GO.