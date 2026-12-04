# KRIM P0 Dispatch Caller and Legacy Write-Path Audit — 2026-12-01

## Status

**Production dispatch: NO-GO.** This is a read-only audit addendum. No database, function, policy, deployment, or data changes were made.

## Scope

Inspected the live production definitions and effective grants for:
- `krim_dispatch_shipment(bigint,text,jsonb)`
- `krim_internal_dispatch_assigned_shipment(bigint)`
- `krim_operations_dispatch_readiness(...)`
- `krim_authorize_leg_dispatch(bigint,text)`
- legacy trigger functions `sync_shipment_status_from_dispatch()`, `sync_shipment_delivery_time()`, and `validate_shipment_status_transition()`
- RLS policies and grants on `shipment_dispatches` and `shipment_requests`
- deployed production Edge Function inventory and source for `global-admin-control` and `krim-global-growth-operations`.

## Findings

### 1. Privileged dispatch RPC exposure is currently restricted

Both legacy privileged dispatch finalizers are SECURITY DEFINER functions with an empty configured search_path. Effective EXECUTE checks show:
- `krim_dispatch_shipment`: service_role=true; authenticated=false; anon=false.
- `krim_internal_dispatch_assigned_shipment`: service_role=true; authenticated=false; anon=false.
- `krim_authorize_leg_dispatch`: authenticated=true; service_role=true; anon=false.

This is a positive access-control boundary, but it does not prove that service-role backend callers are safe. The Edge Function inventory contains no function with an obvious dispatch-specific name. The inspected `global-admin-control` and `krim-global-growth-operations` sources do not expose dispatch actions or call either legacy dispatch RPC. GitHub code search for the two RPC names and the legacy dispatch table returned no indexed matches. Therefore, **no public Edge Function caller was identified in this pass; complete caller absence is not proven**. Remaining callers may exist in unindexed repository code, scheduled jobs, database functions, or other backend services.

### 2. Legacy dispatch insert policy does not bind shipment ownership

The `shipment_dispatches` authenticated INSERT policy checks only that:
- `shipment_dispatches.partner_id` identifies a row in `partners`; and
- that partner row's `user_id` equals `auth.uid()`.

It does **not** check that `shipment_dispatches.shipment_id` belongs to, or is assigned to, that same partner. The table's check constraint explicitly allows `dispatch_status='delivered'`. Authenticated users have INSERT privilege and the insert policy is active.

The table has SELECT/INSERT/UPDATE/DELETE grants for authenticated, but only SELECT and INSERT policies were found. Consequently, direct UPDATE/DELETE should be blocked by RLS in the absence of another permissive policy; do not infer that table grants alone bypass RLS.

### 3. Legacy insert/update triggers can promote a dispatch into shipment delivery

Two triggers are attached to `shipment_dispatches`:
- AFTER INSERT OR UPDATE OF `dispatch_status, actual_delivery`: `sync_shipment_delivery_time()`
- AFTER INSERT OR UPDATE OF `dispatch_status`: `sync_shipment_status_from_dispatch()`

The first trigger is SECURITY DEFINER and writes `shipment_requests.delivered_at` whenever the dispatch status is delivered, using the supplied actual_delivery or current time. It does not verify canonical POD.

The second trigger maps legacy dispatch statuses into `shipment_requests.status`. The separate `shipment_requests` transition validator permits `in_transit → delivered` without checking a canonical POD record. The partner update policy on `shipment_requests` scopes the row by partner_id, but it does not impose a POD evidence condition in the policy itself.

This creates a legacy false-delivery pathway: a partner can insert a dispatch row whose partner_id is theirs and whose status is delivered, without the INSERT policy proving that the shipment is assigned to them. Trigger side effects can then alter legacy shipment status/delivery time. Whether every possible INSERT status reaches the status-mapping branch must be verified in an isolated database test before final remediation; the delivered_at trigger behaviour is explicit in the live definition.

### 4. Canonical and legacy state are not yet unified

The canonical dispatch authorization function requires accepted exact-leg partner assignment, dispatch permission, confirmed exact-leg capacity binding and reservation, mode-specific driver readiness for road, and prior-leg custody acceptance for later legs. The legacy finalizers continue to use legacy capacity commitments and do not require the canonical authorization record.

The canonical POD path requires an accepted assignment and registered private evidence. The legacy status trigger chain does not consult canonical POD state.

### 5. Existing data is not evidence of a successful shipment

Earlier production counts showed zero rows in `shipment_dispatches`, while `shipment_requests` contained eight legacy requests. Three historical delivered statuses were identified in the prior audit. They remain unverified historical statuses, not verified completed shipments. Do not delete, rewrite, or report them as delivered without evidence reconciliation.

## Remediation requirements

1. Build a complete caller inventory for both privileged RPCs across Edge Functions, application source, scheduled jobs, database functions, workflows, and external services.
2. Add exact partner-to-shipment and partner-to-leg identity checks to every legacy dispatch write path, or retire the legacy path after dependent consumers are migrated.
3. Reject any legacy delivered transition unless it is backed by a verified canonical POD for the exact shipment, leg, partner assignment, and evidence owner.
4. Ensure a single-leg dispatch cannot update all shipment legs; preserve multi-leg semantics.
5. Revalidate canonical authorization and capacity reservation immediately before dispatch.
6. Migrate required customer/partner notifications, event history, tracking, and operational dependencies before removing legacy triggers.
7. Test INSERT, UPDATE, trigger and RPC paths in a disposable PostgreSQL database using cross-partner, cross-shipment, delivered-without-POD, invalid-leg, revoked-authorization, and duplicate-idempotency cases.
8. Re-run live data preflight and get independent review before any production migration.

## Verification limits

- Static live catalog and source inspection only.
- No runtime exploit test was performed against production.
- No production or staging mutation was performed.
- GitHub code search returned no indexed matches; that is not proof no caller exists.
- The PR's synthetic contract tests model identity constraints and are not a substitute for exercising the actual production schema, policies, trigger chain, or privileged finalizers.

## Decision

**P0 remains NO-GO.** Do not enable dispatch, payment collection, payout, or partner settlement workflows until caller tracing, legacy path retirement/guarding, canonical POD enforcement, disposable-database tests, and reviewed migration reconciliation are complete.
