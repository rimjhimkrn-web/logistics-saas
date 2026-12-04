# KRIM P0 — Shipment status-transition matrix and direct status-writer audit
**Date:** 2026-12-01  
**Environment:** Production Supabase catalog, read-only inspection  
**Change status:** Documentation only. No database, permission, application, or deployment changes.

## Executive result

The canonical shipment status-transition table contains **no allowed transition into `delivered`**. In particular, it contains neither `in_transit → delivered` nor `dispatched → delivered`. The privileged `krim_transition_shipment` RPC is executable only by `service_role` and `postgres`, and it enforces the configured transition matrix, permission (where configured), reason requirements, row locking and status history. This is a meaningful guard against using the generic transition RPC to bypass POD verification.

However, the status matrix is not the entire protection boundary: several service-role functions update shipment status directly instead of calling the transition RPC. Their caller paths and all direct writers must remain in the P0 review.

## 1. Allowed shipment status transitions

Read-only query of `public.krim_shipment_status_transitions` returned these allowed transitions:

| From | To | Required permission | Reason |
|---|---|---|---|
| assigned | cancelled | shipment.cancel | No |
| confirmed | assigned | shipment.assign | No |
| confirmed | cancelled | shipment.cancel | No |
| delivered | closed | shipment.update | No |
| delivered | exception | shipment.update | Yes |
| dispatched | cancelled | shipment.cancel | No |
| dispatched | exception | shipment.update | Yes |
| draft | cancelled | shipment.cancel | No |
| draft | quoted | quote.create | No |
| in_transit | exception | shipment.update | Yes |
| quoted | cancelled | shipment.cancel | No |
| quoted | confirmed | shipment.update | No |

**Important:** There is no allowed transition into `delivered`. The generic transition function therefore cannot perform delivery completion through the configured matrix. The canonical POD authorizer remains the intended delivery finalizer.

## 2. Generic transition RPC

`public.krim_transition_shipment(bigint,text,text,jsonb)`:

- SECURITY DEFINER; configured search_path is `pg_catalog, public`.
- EXECUTE observed for service_role/postgres only; not anon or authenticated.
- Locks the shipment row, reads current status, requires a matching allowed transition, checks configured permission using the caller's `auth.uid()`, enforces required reason, updates status, and writes status history/audit.
- Its caller references found in live database function bodies were:
  - `krim_accept_global_quote` — moves a quote-backed shipment to `confirmed` after customer organization access/permission and accepted partner quote/assignment/verification/capability checks.
  - `krim_create_partner_opportunity` — moves a draft shipment to `quoted` after authenticated customer permission checks.
  - `krim_create_tariff_quote` — moves a draft shipment to `quoted` after authenticated customer permission and rate-card validation.
  - `krim_dispatch_shipment` — calls it for `dispatched`, but this legacy dispatch finalizer still relies on legacy capacity commitments rather than canonical exact-leg authorization/reservation.
  - `krim_create_global_quote` — references it; exact call conditions need to be included in the broader caller review.
- The caller search is based on current database function source text. It cannot discover application code, external services, dynamic SQL, or callers in unindexed source.

The generic transition RPC is not an approved dispatch bypass. The dispatch caller remains a known P0 remediation item.

## 3. Direct status writers found

The production function-source scan identified these functions with direct `UPDATE public.krim_shipments` statements:

### A. Shipment creation functions
- `krim_create_global_shipment_from_places` (two overloads)
- `krim_create_global_shipment_idempotent`

These create/initialize shipment records. Review should confirm they do not accept caller-supplied non-draft status or permit organization spoofing; the inspected overloads derive authenticated identity and check organization access/permissions.

### B. Driver trip-event function
- `krim_driver_record_trip_event(uuid,text,text)`

This function derives driver identity from `auth.uid()`, checks the driver's active membership and exact linked partner assignment/shipment/leg, rejects a delivered event, and updates the shipment/leg to `in_transit` only through the pickup/transit branch. The previously documented single-leg exact-leg authorization gap remains.

### C. Payment activation function — NO-GO dependency
- `krim_internal_activate_shipment_after_verified_payment(bigint)`

This SECURITY DEFINER function is service_role-only. It checks a `payments` row is `paid`, binds it to an accepted KRIM quote and matching shipment/amount/currency, then directly updates shipment status from `draft → quoted → confirmed`. It does not call `krim_transition_shipment`; it writes an audit event with a null actor.

This path depends on the correctness of the upstream payment verification state. The prior P0 audit found that the private payment sync trigger can set `verified_at` from `paid_at` without independently proving provider signature/webhook verification, and production lacks staging's unverified-paid-state guard triggers. Therefore this function must remain unavailable to any live user workflow until the payment verification chain is repaired and independently tested. Payment collection remains disabled under the current KRIM business model.

### D. Other direct status writer
- `krim_internal_authorize_delivery(bigint,uuid)` is the intended direct delivery finalizer after a POD has been verified. It validates exact POD/assignment/shipment/leg/partner identity and final-leg conditions. Its EXECUTE is service_role/postgres only; the reviewed authenticated entry point is the guarded AAL2 platform-admin POD review function.

## 4. Trigger controls observed

On `krim_shipments`, the live catalog includes:

- readiness enforcement before transitions to `confirmed`, `assigned`, or `dispatched`;
- a shipment-wide dispatch blocker for active multi-leg plans;
- a dispatch capacity-confirmation guard requiring matching confirmed capacity binding/reservation and accepted assignment;
- a status event emitter;
- status audit and history triggers;
- capacity release on terminal status.

On `krim_shipment_legs`, the live catalog includes:

- accepted-custody requirement before next-leg dispatch;
- status audit/history;
- route-segment, location, shipment and transport-mode validation.

The readiness trigger does not itself make a generic status write equivalent to canonical dispatch authorization. The capacity guard checks capacity identity but must be considered alongside exact-leg authorization, driver/vehicle eligibility and dispatch finalizer logic.

## 5. P0 remediation and test gates

1. Preserve the absence of generic transitions into `delivered`.
2. Preserve the AAL2 POD-review wrapper and restricted internal delivery authorizer.
3. Make every direct status writer explicit in an allowlisted lifecycle design; prohibit unreviewed direct writes to `krim_shipments.status` and `krim_shipment_legs.status`.
4. Replace legacy dispatch finalizers with one canonical exact-leg authorization path.
5. Require current exact-leg authorization for single-leg and multi-leg driver pickup/transit.
6. Replace first-leg transit/arrival selection with exact assignment-to-leg identity checks.
7. Keep payment activation disabled until independent provider verification, paid-state DB guards, quote binding, and negative tests are complete.
8. Add database-level negative tests proving that generic transition, direct status writers, service-role RPCs, legacy dispatch tables and driver events cannot mark a shipment delivered without verified POD.
9. Test the full schema, RLS, ACLs, trigger chain and real Edge Function/service-role callers in a disposable environment before proposing deployment.

## Limitations

- Static live catalog and function-source inspection only; no dynamic tests or exploitation attempts.
- Function-body scans do not prove absence of dynamic SQL or external callers.
- A SECURITY DEFINER function with service_role-only EXECUTE still requires its service-role caller to be trusted and audited.
- No production/staging database, RLS, grants, records, or deployment changed.
