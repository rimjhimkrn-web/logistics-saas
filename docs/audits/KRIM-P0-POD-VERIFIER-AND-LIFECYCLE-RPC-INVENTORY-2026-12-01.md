# KRIM P0 — POD verifier chain and privileged lifecycle RPC inventory
**Date:** 2026-12-01  
**Environment:** Production Supabase catalog, read-only inspection  
**Scope:** POD review/authorization identity, shipment status RPCs, driver trip events, and execute grants.  
**Change status:** Documentation only. No database, Edge Function, permission, or deployment changes.

## Executive result

The delivery-verification boundary is stronger than the earlier broad inventory alone showed. The authenticated public entry point `public.krim_admin_review_delivery_pod(bigint,text,text)` derives the reviewer from `auth.uid()`, requires JWT AAL2, checks `admin.platform`, requires a reason, locks a pending delivery POD, blocks the driver who submitted the evidence from reviewing it, and requires a private evidence object owned by the assigned driver. On approval it passes that same authenticated UUID to the internal verifier and delivery authorizer. The internal authorizer is not executable by `anon` or `authenticated`; only `service_role` and `postgres` have EXECUTE.

This is a positive control and should be preserved. It does not remove the separate dispatch/transit gaps documented in PR #277.

## 1. POD reviewer identity chain — positive control

Live catalog inspection confirmed:

- `krim_admin_review_delivery_pod` is SECURITY DEFINER with an empty search_path.
- EXECUTE: authenticated and service_role; no anon execution.
- It rejects a missing `auth.uid()`, requires `auth.jwt()->>'aal' = 'aal2'`, and checks `private.krim_has_permission(v_user,1,'admin.platform')`.
- It accepts only `verify` or `reject`, requires a 5–1000 character reason, locks the POD row, and only reviews `submitted` / `under_review` delivery PODs.
- It prevents a driver linked to the POD assignment from reviewing that POD.
- It verifies at least one registered evidence object in the private `krim-driver-evidence` bucket is owned by the assigned driver.
- On verification, it calls `krim_internal_verify_delivery_pod(v_pod.id,v_user,...)` and then `krim_internal_authorize_delivery(v_pod.id,v_user)`. The verifier UUID is therefore not accepted from client input; it is derived from the authenticated session.
- It updates the driver assignment to delivered only after the authorization call succeeds and writes an audit event with the same authenticated actor.

The internal `krim_internal_authorize_delivery(bigint,uuid)` is SECURITY DEFINER with an empty search_path; EXECUTE is restricted to service_role/postgres, not anon/authenticated. It requires a verified POD, non-null verifier identity, exact POD/assignment/shipment/leg/partner linkage, an active assignment and appropriate shipment/leg lifecycle. It updates the exact leg and only marks the shipment delivered when the final-leg condition is satisfied.

**Assessment:** No caller-controlled reviewer-ID flaw was found in this public review path. Keep the internal function non-public and preserve the public wrapper's AAL2, permission, evidence-ownership and separation-of-duties checks. A separate check of all internal callers remains necessary before changing this chain.

## 2. Driver trip-event authorization — remaining single-leg gap

`public.krim_driver_record_trip_event(uuid,text,text)` is SECURITY DEFINER with an empty search_path; anon execution is false and authenticated execution is true. It derives the driver from `auth.uid()`, validates active driver access, exact linked partner assignment, shipment and leg, and rejects delivery completion (delivery must proceed through POD verification).

For active multi-leg plans, it requires `private.krim_leg_dispatch_authorization_is_current(...)` before driver trip events. The function's inspected branch logic applies this check conditionally to active multi-leg shipments; single-leg pickup/transit follows a weaker path and relies on shipment/leg statuses. This leaves the previously identified single-leg gap: the driver event path does not consistently require a current exact-leg dispatch authorization for single-leg road work.

**Required remediation:** require the same current exact-leg authorization for every executable leg, while applying road-specific driver/vehicle readiness only to road mode. Validate the authorization again at the event transition, not merely at an earlier readiness step.

## 3. Privileged lifecycle RPC inventory

A read-only catalog inventory found the following high-impact SECURITY DEFINER functions. This is an inventory of definitions and grants, not proof that each is currently called:

| Function | EXECUTE roles observed | P0 review note |
|---|---|---|
| `krim_internal_start_shipment_transit(bigint)` | service_role, postgres | Uses the first shipment leg selector rather than the leg bound to the supplied assignment; does not itself require exact-leg authorization. |
| `krim_internal_arrive_shipment(bigint)` | service_role, postgres | Uses the first shipment leg selector rather than the leg bound to the supplied assignment; does not itself require exact-leg authorization. |
| `krim_internal_dispatch_assigned_shipment(bigint)` | service_role, postgres | Legacy capacity-commitment path; does not require canonical exact-leg authorization/reservation. |
| `krim_transition_shipment(bigint,text,text,jsonb)` | service_role, postgres | Central status-transition RPC; service-role only. Must retain state-machine validation and must not become a substitute for POD-gated delivery. |
| `krim_admin_review_delivery_pod(bigint,text,text)` | authenticated, service_role, postgres | Positive control described above; AAL2 + platform permission + evidence ownership. |
| `krim_internal_authorize_delivery(bigint,uuid)` | service_role, postgres | Internal verified-POD finalizer; caller-supplied verifier UUID is trusted only behind the guarded public wrapper in the reviewed path. |
| `krim_activate_shipment_leg_plan(bigint,text)` | authenticated, service_role, postgres | Authenticated path derives actor from auth.uid() and requires shipment.update for the customer organization; activation is idempotency guarded. |
| `krim_driver_record_trip_event(uuid,text,text)` | authenticated, service_role, postgres | Driver identity derived from auth.uid(); rejects delivered event; authorization requirement differs between multi-leg and single-leg paths. |

Other privileged functions also create shipments, assign legs, activate partner assignments, or activate shipments after verified payment. These require a caller-by-caller review and should not be assumed safe merely because EXECUTE is service_role-only: the service-role caller chain and all state inputs must be verified.

## 4. Guardrails and next steps

1. Preserve the guarded POD review wrapper and restricted internal authorizer.
2. Do not expose `krim_internal_authorize_delivery` to authenticated or anon.
3. Replace first-leg transit/arrival selection with exact assignment-to-leg identity checks.
4. Require current exact-leg dispatch authorization for single-leg as well as multi-leg driver pickup/transit.
5. Ensure every privileged service-role caller derives actor identity from verified auth context or a trusted internal service; never trust a client-supplied actor/reviewer UUID.
6. Audit every caller of `krim_transition_shipment` and prohibit any path to delivered/closed without the canonical verified-POD finalizer.
7. Preserve per-leg event history, custody transfer, customer notifications and retryable notification delivery during any refactor.
8. Exercise actual database functions, RLS, grants and Edge Function call chains in an isolated PostgreSQL/Supabase test environment before any deployment.

## Limitations

- This was a live catalog/definition/ACL inspection, not a dynamic exploit test.
- No Edge Function was identified by name as a dedicated POD-review endpoint in the production Edge Function inventory; the SQL RPC may be called directly by the authenticated client or through application code. Full frontend and external caller discovery remains open.
- Service-role-only EXECUTE limits direct client access but does not prove every service-role caller is safe.
- The bounded log search performed earlier found no matching lifecycle RPC requests in its 24-hour window; that does not establish historical inactivity.
- No production or staging schema, data, RLS, grants, Edge Functions, or deployments were changed.
