# KRIM P0 Legacy Shipment False-Delivery Authorization Audit — 2026-12-01

## Scope

Read-only production inspection of `public.shipment_dispatches`, `public.shipment_requests`, their RLS policies, grants, constraints, trigger functions, legacy status transitions and row counts. No data or database objects were changed.

## Executive finding

**P0 legacy false-delivery authorization path confirmed by static database inspection.** Authenticated partners have a legacy write path that is not tied to canonical partner assignment, exact shipment leg, dispatch authorization or verified POD. This is a design vulnerability; no dispatch rows were present and no exploit was observed in this snapshot.

## 1. `shipment_dispatches` can be inserted without proving assignment to the shipment

- RLS is enabled.
- Authenticated has SELECT, INSERT, UPDATE and DELETE table grants.
- The only authenticated INSERT policy, `Partners can add own dispatches`, checks only that a `partners` row exists where `partners.id = shipment_dispatches.partner_id` and `partners.user_id = auth.uid()`.
- It does not prove that `shipment_requests.partner_id` equals the dispatch partner, that the request is assigned to that partner, or that the dispatch's canonical `krim_shipment_id` and `krim_shipment_leg_id` correspond to an accepted assignment and capacity binding.
- The table has a foreign key from `shipment_dispatches.shipment_id` to `shipment_requests.id`, but that proves only that the legacy request exists; it does not bind the dispatch partner to the request partner.
- `dispatch_status` CHECK explicitly allows `delivered`.

Thus a partner can attempt to insert a dispatch row referencing a legacy shipment request while identifying itself as the dispatch partner, without the INSERT policy establishing that it owns that shipment assignment.

## 2. Trigger chain can propagate legacy delivered state

Two AFTER triggers exist on `shipment_dispatches`:

- `trg_sync_shipment_status_from_dispatch`: after INSERT or UPDATE OF `dispatch_status`, invokes `sync_shipment_status_from_dispatch()` and updates legacy `shipment_requests.status` from dispatch lifecycle values.
- `trg_sync_shipment_delivery_time`: after INSERT or UPDATE OF `dispatch_status, actual_delivery`, invokes SECURITY DEFINER `sync_shipment_delivery_time()`. When `lower(new.dispatch_status) = 'delivered'`, it writes `shipment_requests.delivered_at = coalesce(existing delivered_at, new.actual_delivery, now())`.

The legacy `shipment_requests` table also grants authenticated UPDATE. Its partner UPDATE policy checks only that `shipment_requests.partner_id` equals the caller's `partners.id`; it is not column-scoped. The status-transition trigger permits the legacy `picked_up → delivered` and `in_transit → delivered` transitions without requiring a canonical POD record. The dispatch-to-request trigger chain is therefore a second path to legacy delivery state.

## 3. Current data snapshot — distinguish legacy state from verified delivery

- `shipment_dispatches`: 0 rows, 0 delivered dispatches.
- `shipment_requests`: 8 rows.
- 3 legacy requests currently have `status='delivered'`.
- All 3 have `delivered_at IS NULL`.
- All 3 have `krim_shipment_id IS NULL` (no canonical shipment link).
- 2 of the 3 have a legacy `partner_id`; 1 has no partner ID.

These three rows are historical records with an unverified delivered label, not evidence of completed, POD-verified shipments. They must not be counted as KRIM completed deliveries or revenue-bearing operations without independent evidence. Do not rewrite, delete, or silently downgrade them; preserve the history and flag them for evidence-based reconciliation.

## 4. Additional legacy request creation weakness

The authenticated INSERT policy on `shipment_requests` allows `customer_id = auth.uid()` **or `customer_id IS NULL`**. A null-customer request is not bound to the authenticated customer by that policy. Review all public/legacy request creation flows and remove anonymous-ownership-like inserts unless there is a specific, abuse-protected intake design that subsequently binds ownership.

## 5. Required remediation design — not applied

1. Retire `shipment_dispatches` as an authoritative lifecycle source. Do not allow authenticated partners to create or update delivery-state records through this legacy table.
2. Trace frontend, Edge Function, workflow, trigger and external callers. Replace supported dispatch workflows with canonical RPCs before removing legacy behavior.
3. Revoke authenticated INSERT/UPDATE/DELETE on `shipment_dispatches` after callers are migrated; preserve only the minimum read path required by legacy screens. Do not blanket-revoke before dependency analysis.
4. If legacy dispatch rows must remain for historical display, make them read-only and prevent status values `delivered` or `completed` from being created or changed through authenticated clients.
5. Remove the trigger path that allows legacy dispatch state to write `shipment_requests.status`/`delivered_at`; preserve a read-only historical projection or a one-time, audited backfill only after caller and data review.
6. Replace broad authenticated UPDATE on `shipment_requests` with narrow actor-bound RPCs and column allowlists. Partners must not set `status`, `delivered_at`, `partner_id`, `customer_id`, pricing, quote, tracking or ownership fields directly.
7. Make the only delivery-completion transition require a verified canonical POD for the exact accepted partner assignment, shipment and leg, with reviewer authorization and immutable audit event. Multi-leg shipments must not be marked globally delivered by one leg's event.
8. Remove or redesign the `customer_id IS NULL` insert branch; require a verified customer identity or a dedicated rate-limited public intake that creates an unowned lead record outside the authenticated customer shipment table.
9. Reconcile the 3 existing `delivered` legacy rows against customer confirmation, partner evidence, POD and canonical shipment linkage. Keep them classified as unverified legacy until evidence is reviewed.
10. Test partner A inserting a dispatch for partner B's shipment; forged canonical IDs; direct delivered insert; picked_up/in_transit to delivered update; delivered_at manipulation; cross-tenant reads; null-customer request creation; valid canonical POD positive path; multi-leg finality; and all legacy UI dependencies.

## 6. Safe migration order

1. Complete source/caller dependency trace for legacy tables and triggers.
2. Recover/reconcile migration history; current P0 migration deployment gate remains NO-GO.
3. Build the retirement migration as a new, provenance-labelled migration if original SQL is not recoverable.
4. Replay on a disposable PostgreSQL instance with actual production function/policy definitions and synthetic tenant identities.
5. Verify notification, tracking, partner workspace, customer history and admin audit dependencies.
6. Apply to staging only after baseline reconciliation, then run negative authorization and lifecycle E2E suites.
7. Production rollout only after explicit approval, backup/restore verification and successful rollback rehearsal.

## Decision

**False-delivery path: CONFIRMED as a static authorization/lifecycle design defect.**
**Current legacy dispatch rows: 0.**
**Legacy delivered-labelled requests: 3, all lacking delivered_at and canonical shipment linkage.**
**Exploitation: NOT OBSERVED.**
**Remediation design: COMPLETE.**
**Database changes: NONE.**
**Dispatch activation and migration deployment: NO-GO.**