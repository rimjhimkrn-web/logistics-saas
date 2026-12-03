# KRIM P0 — Driver dispatch authorization and trip-event remediation specification

Date: 2026-12-03  
Status: Proposed implementation contract — NOT applied to any live database.  
Target: Reconcile `private.krim_leg_dispatch_authorization_is_current(...)` and `public.krim_driver_record_trip_event(uuid,text,text)` as one reviewed change set.

## 1. Objective

Make every driver pickup and in-transit transition depend on a fresh, exact-leg dispatch authorization in both single-leg and multi-leg journeys. Preserve safe idempotent retries, emergency exception reporting, and the rule that only verified canonical POD completes delivery.

## 2. Required transaction order

Within one transaction, lock and validate in this order:

1. Require a real authenticated user (`auth.uid()` not null).
2. Load the driver assignment by supplied assignment ID AND `user_id = auth.uid()`; require active driver membership in the same organization.
3. Lock the linked partner assignment, shipment and shipment leg using the complete identity tuple:
   - driver assignment ID
   - shipment ID
   - shipment leg ID
   - partner assignment ID
   - partner organization ID
4. Require partner assignment status accepted/active and exact shipment/leg/partner match.
5. Require shipment and leg exist and are non-terminal.
6. Determine the exact active route-plan item and transport mode. Do not infer an arbitrary first leg. Preserve single-leg semantics when there is no active multi-leg plan.
7. For `pickup` and `in_transit`, re-evaluate the canonical current authorization predicate immediately before either a new state transition OR an idempotent success return.
8. For ROAD legs, require current driver profile, active driver membership, verified/current licence and identity evidence, verified active vehicle, exact driver-vehicle binding and required current vehicle evidence.
9. For multi-leg journeys, require exact-leg dispatch authorization, confirmed capacity binding/reservation identity, active partner eligibility and required accepted custody transfer for subsequent legs.
10. Validate event-specific state transition.
11. For a valid duplicate event, return the current assignment without inserting another event.
12. For a new event, write the trip event, assignment state, leg/shipment state (where applicable), tracking event, partner execution event and audit metadata atomically.

## 3. Event policy

| Event | Authorization policy | State effect |
|---|---|---|
| pickup | Fresh exact-leg authorization required; ROAD driver/vehicle checks apply | accepted → pickup_complete |
| in_transit | Fresh exact-leg authorization required; pickup must already be complete | pickup_complete → in_transit; update exact leg |
| exception | Must be assigned driver; valid active assignment; meaningful reason | record exception and notify/escalate; do not fabricate delivery or bypass ownership |
| delivered | Always reject from driver trip-event RPC | Only canonical POD verification/review can complete delivery |

Exception reporting must remain available if authorization becomes stale, capacity expires, partner compliance is suspended, or dispatch is blocked. It must not move shipment/leg to delivered or bypass identity/tenant checks.

## 4. Single-leg versus multi-leg contract

- Single-leg: require the one exact shipment leg and its matching accepted partner assignment, current partner eligibility, exact capacity binding/reservation and applicable ROAD driver/vehicle checks. Do not require a multi-leg route-plan row merely because the helper was originally written for multi-leg.
- Multi-leg first leg: require active route-plan item and exact dispatch authorization; no prior custody transfer is needed if it is the first leg.
- Multi-leg subsequent leg: require accepted custody transfer from the immediately preceding leg, correct shipment/leg/partner identity, and current capacity/authorization.
- Non-road modes: do not require ROAD driver/vehicle licence checks. Driver trip events should be unavailable where no driver-operated leg is defined.

## 5. Idempotency contract

A duplicate pickup/in-transit request is successful only if:
- the same authenticated driver owns the assignment;
- the active membership is still valid;
- exact linked partner assignment/shipment/leg still match;
- the shipment and leg remain non-terminal;
- the required dispatch authorization and all relevant eligibility/capacity/custody predicates are still current;
- the original event exists for the same assignment, user and event type.

A duplicate must not insert a second trip/tracking/partner event. If currentness is stale, return a clear conflict/authorization error rather than idempotent success. Exception retries should use a client idempotency key or a deduplication key so repeated submissions do not spam incident history.

## 6. Mandatory automated tests

| ID | Scenario | Expected |
|---|---|---|
| DTE-001 | Unauthenticated caller | Deny |
| DTE-002 | Another driver's assignment ID | Deny |
| DTE-003 | Inactive driver membership | Deny |
| DTE-004 | Assignment missing partner/shipment/leg identity | Deny |
| DTE-005 | Partner assignment points to different shipment | Deny |
| DTE-006 | Partner assignment points to different leg or partner | Deny |
| DTE-007 | Single-leg ROAD with current exact authorization | Allow |
| DTE-008 | Single-leg ROAD without authorization | Deny |
| DTE-009 | Multi-leg first leg with current authorization | Allow |
| DTE-010 | Multi-leg subsequent leg without accepted custody | Deny |
| DTE-011 | Stale partner compliance/capability/service area | Deny pickup/transit |
| DTE-012 | Expired/revoked/mismatched capacity reservation | Deny pickup/transit |
| DTE-013 | Invalid driver licence or identity evidence | Deny ROAD pickup/transit |
| DTE-014 | Unverified vehicle or mismatched driver binding | Deny ROAD pickup/transit |
| DTE-015 | Duplicate pickup while all predicates remain current | Idempotent success, no new event |
| DTE-016 | Duplicate pickup after authorization revoked | Deny; no new event |
| DTE-017 | Duplicate transit after capacity expires | Deny; no new event |
| DTE-018 | Duplicate transit after partner compliance suspended | Deny; no new event |
| DTE-019 | Exception while authorization stale | Allow safe exception record |
| DTE-020 | Exception with wrong driver/tenant | Deny |
| DTE-021 | Delivered event through driver RPC | Always deny |
| DTE-022 | POD verified by independent authorized reviewer | Delivery completion only through canonical POD |
| DTE-023 | Concurrent duplicate pickup | One event only |
| DTE-024 | Concurrent duplicate transit | One event only |
| DTE-025 | Rollback during multi-table event write | No partial state/event changes |
| DTE-026 | Reused idempotency key with changed payload | Reject |

| DTE-027 | Exact caller driver is verified; a different accepted driver on the same partner assignment cannot satisfy the check | Allow only if the exact driver is current |\n| DTE-028 | Another driver's verified profile/vehicle cannot authorize current driver's event | Deny |\n| DTE-029 | Dispatch authorization/readiness/partner exception callers remain compatible | No caller regression |\n\n## 7. Migration and release gates

Before writing a migration:
- Recover exact staging migration source if possible; a ledger name/version alone is not source proof.
- Capture complete Production and Staging helper/public RPC definitions, grants, ownership, volatility, search_path and dependent callers.
- Trace all frontend, Edge Function, trigger, cron, workflow and dynamic callers.
- Build a disposable PostgreSQL fixture with the real relevant table/function definitions and dependencies.
- Verify the tests above against both the existing and proposed contracts.
- Confirm no direct table-write path can bypass the RPC.

Promotion sequence:
1. Disposable fixture tests.
2. Staging migration proposal and independent review.
3. Staging apply only after explicit authorization; then run negative/positive JWT tests.
4. Reconcile production schema and caller drift.
5. Production change only after staging acceptance and explicit authorization.
6. Monitor audit/event delivery and retain rollback procedure.

## 8. Non-goals and safety boundaries

This specification does not enable driver onboarding, dispatch, pickup, transit, POD, GPS, payment collection, partner settlement or customer booking. It does not alter any database, function, grant, RLS policy, Edge Function, Storage object or production record.

**Release gate: NO-GO until the exact helper/RPC pair is implemented, tested with real schema fixtures and authenticated negative tests, and independently reviewed.**
