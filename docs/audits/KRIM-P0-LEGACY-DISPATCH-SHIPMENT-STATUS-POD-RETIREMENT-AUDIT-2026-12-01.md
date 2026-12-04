# KRIM P0 Legacy Dispatch, Shipment Status and POD Retirement Audit — 2026-12-01

## Scope and method
Read-only production Supabase catalog audit of legacy `shipment_dispatches` and `shipment_requests`, canonical `krim_shipments`, shipment legs, POD records, status triggers, RLS policies, grants and relevant RPCs. No row mutation, RPC execution, role impersonation, migration, or deployment was performed.

## Executive decision
**Legacy delivery status path is P0 and production dispatch remains NO-GO.** Authenticated partners can INSERT into `shipment_dispatches` under a policy that verifies only that the supplied `partner_id` belongs to the current user. The policy does not bind that dispatch to a shipment assigned to the same partner. A trigger then copies a `delivered` dispatch status to `shipment_requests` and sets `delivered_at`. Separately, authenticated partners can UPDATE their own `shipment_requests` status, and the legacy transition validator permits `picked_up → delivered` and `in_transit → delivered` without requiring canonical POD verification. No dispatch or POD rows currently exist, so no exploitation is demonstrated.

## 1. Legacy `shipment_dispatches` path

### Grants and RLS
- Authenticated has INSERT, UPDATE and DELETE table privileges on `public.shipment_dispatches`.
- RLS policy `Partners can add own dispatches` checks only that `shipment_dispatches.partner_id` maps to a `partners` row whose `user_id=auth.uid()`.
- It does not verify that `shipment_id` or `krim_shipment_id` is assigned to that same partner, that the partner assignment is accepted/active, that the exact leg matches, or that canonical dispatch authorization exists.
- Authenticated SELECT is limited by `Partners can view own dispatches`.
- The separate legacy partner table and shipment IDs create a cross-model identity gap. A valid partner identity is not proof of shipment/leg authority.

### Status synchronization trigger chain
- `trg_sync_shipment_status_from_dispatch` runs AFTER INSERT and UPDATE on `shipment_dispatches`.
- `sync_shipment_status_from_dispatch()` writes legacy `shipment_requests.status` based on dispatch status, including a delivered transition.
- `trg_sync_shipment_delivery_time` runs AFTER INSERT and UPDATE.
- `sync_shipment_delivery_time()` sets `shipment_requests.delivered_at` when `lower(new.dispatch_status)='delivered'`.
- Both trigger functions are SECURITY DEFINER and EXECUTE is service_role-only; this does not prevent an authenticated insert/update from firing the triggers as table-owner context.
- The trigger path does not call canonical `krim_driver_submit_delivery_pod`, does not verify `krim_pod_records`, and does not require an approved POD review.

## 2. Legacy `shipment_requests` direct status path
- Authenticated has UPDATE privilege on `shipment_requests`.
- RLS policy `Partners can update assigned shipments` checks that `partner_id` equals the current user's legacy `partners.id`; it does not constrain which columns may be changed.
- `validate_shipment_status_transition()` is an ordinary trigger validator (not SECURITY DEFINER) and has EXECUTE for anon/authenticated/service_role. EXECUTE on a trigger function is not itself a direct RPC vulnerability.
- Its transition list explicitly permits `picked_up → delivered` and `in_transit → delivered`, without any canonical POD condition.
- Therefore the legacy update policy + broad row-level UPDATE + permissive transition validator is an independent false-delivery risk, even without inserting a dispatch row.

## 3. Canonical route comparison
Positive controls exist:
- `krim_driver_record_trip_event` is authenticated/service_role only and accepts pickup, in_transit or exception; it explicitly rejects delivery completion events.
- It checks the driver user, active driver membership, exact driver assignment, exact partner assignment, shipment and leg identity, and for active multi-leg road trips requires current exact-leg dispatch authorization.
- `krim_driver_submit_delivery_pod` is authenticated/service_role only. It requires the assigned driver, active driver membership, in_transit status, linked accepted/active commercial partner assignment and at least one registered private evidence file owned by the driver before calling the internal POD submission routine.
- The canonical admin POD review path (previous audit) requires AAL2, platform-admin permission, evidence validation and reviewer separation before verification and delivery authorization.
- Direct authenticated INSERT/UPDATE/DELETE on `krim_shipments` and `krim_pod_records` are not granted.

Important limitation: the driver trip-event function applies canonical dispatch authorization checks for active multi-leg road journeys. Its single-leg path relies on shipment/leg state and legacy dispatch status; ensure single-leg dispatch is also bound to canonical authorization before production use.

## 4. Current production record counts
- `shipment_dispatches`: 0
- `shipment_requests`: 8
- `krim_shipments`: 18
- `krim_pod_records`: 0
- `delivery_proofs`: 0

The 8 legacy shipment requests and 18 canonical shipments are not evidence of completed operations. No legacy dispatch or canonical POD record exists in the inspected tables. Prior audit showed canonical shipment statuses as 8 draft, 3 quoted, 6 confirmed and 1 closed; none demonstrated delivered completion.

## 5. Function exposure clarification
- `krim_dispatch_shipment(bigint,text,jsonb)` is SECURITY DEFINER but EXECUTE is service_role-only (not authenticated or anon). It is not directly callable by a normal authenticated partner in the inspected production grants.
- `sync_shipment_status_from_dispatch()` and `sync_shipment_delivery_time()` are trigger functions, EXECUTE service_role-only.
- `krim_driver_record_trip_event` and `krim_driver_submit_delivery_pod` are authenticated/service_role callable, not anon.
- `validate_shipment_status_transition()` has anon/authenticated EXECUTE but is an ordinary trigger function, not an RPC entry point.
This corrects any earlier implication that `krim_dispatch_shipment` itself was authenticated-callable: the confirmed authenticated legacy route is direct table access to `shipment_dispatches` / `shipment_requests` plus their triggers/policies.

## 6. P0 remediation requirements
1. Revoke authenticated INSERT/UPDATE/DELETE on `shipment_dispatches`; do not rely on the current RLS policy. Replace with a narrow authenticated RPC that binds user → partner organization → accepted assignment → exact shipment leg → confirmed reservation/binding → current dispatch authorization.
2. Remove authenticated direct UPDATE on `shipment_requests` or enforce strict column-level privileges and a canonical RPC. Status and delivered_at must never be user-editable through a broad row update.
3. Remove `delivered` transitions from the legacy validator; delivery can only be produced by verified canonical POD review.
4. Stop legacy dispatch triggers from writing canonical or legacy delivered status. Preserve necessary non-delivery historical notifications only after dependency analysis.
5. Ensure all single-leg and multi-leg pickup/transit events require a current exact-leg dispatch authorization; keep mode-specific driver requirements.
6. Establish one authoritative shipment/leg state machine. Legacy tables become read-only compatibility projections, not command surfaces.
7. Preserve audit/history, notifications and tracking references during retirement; do not drop legacy tables/triggers until dependencies are mapped and backfilled.
8. Add negative integration tests for cross-partner shipment IDs, wrong leg, unauthorised delivery status, delivered_at spoofing, stale authorization, revoked compliance, duplicate dispatch, concurrent insert/update and notification idempotency.
9. Run tests on disposable PostgreSQL, then staging, before any production migration.

## Evidence limitations
This is static catalog/function/RLS/grant inspection. No authenticated API requests, RLS role simulation, trigger invocation, Edge Function transitive call graph, frontend caller inventory, or concurrent test was executed. The risk is established by deployed policy/function definitions; no evidence of actual misuse was found in current table rows.
