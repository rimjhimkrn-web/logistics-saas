# KRIM P0 — Driver trip-event idempotency and authorization-currentness audit

Date: 2026-12-02  
Scope: Read-only comparison of live Production and Staging PostgreSQL function definitions for `public.krim_driver_record_trip_event(uuid,text,text)`, plus historical source review.  
Release decision: **NO-GO for driver pickup/transit until the production helper/caller contract and retry semantics are reconciled.**

## 1. Live function identity

| Environment | Definition MD5 | Length |
|---|---|---:|
| Production | `05f98f8165c77a6e2dfa6c5db2d5631e` | 7,971 |
| Staging | `46266b5fd91f130e69273908b8106827` | 7,736 |

Both versions are SECURITY DEFINER, use an empty search_path, bind the assignment to auth.uid(), require active driver membership, lock the assignment, reject unsupported event types (including delivery completion), validate the exact linked partner assignment/shipment/leg, and reject terminal records.

## 2. Confirmed Production single-leg authorization gap

Production calls `private.krim_leg_dispatch_authorization_is_current(...)` for pickup and in-transit only when an active multi-leg plan exists. Its helper itself is multi-leg-only and does not recognize the canonical single-leg identity or enforce the staging helper's ROAD driver/vehicle evidence checks.

Staging calls the helper for every pickup and in-transit event and supports either an exact active multi-leg plan item or the constrained single-leg/no-active-plan identity. Its ROAD predicate additionally checks driver profile, current licence, accepted licence and identity evidence, verified vehicle, active binding and required current vehicle documents.

**Do not copy only the staging public RPC into Production.** The Production helper must be reconciled in the same reviewed unit; otherwise legitimate single-leg events may fail closed or the intended checks may not execute.

## 3. Newly isolated retry-currentness gap in BOTH environments

Both live function definitions perform idempotent early returns immediately after loading/locking the driver assignment and checking active driver membership:

- A repeated `pickup` returns the current assignment if a prior pickup event exists and assignment status is pickup_complete, in_transit or exception.
- A repeated `in_transit` returns the current assignment if a prior in_transit event exists and assignment status is in_transit or exception.

These returns occur **before** the function validates the linked partner assignment, shipment, leg, current dispatch authorization, partner compliance/capability, exact capacity binding/reservation, warehouse handover or custody.

Consequently, if a driver previously recorded pickup/transit and the dispatch authorization or underlying eligibility later becomes stale/revoked, a retry can still return success without re-evaluating currentness. It does not create a new event or independently prove a new movement occurred, but it gives the client a success response for a now-stale operational state and violates the desired “revalidate immediately before every protected transition/retry” contract.

This retry gap exists in both environments and is distinct from Production's single-leg authorization omission.

### Required correction

1. Keep assignment ownership and active membership checks first.
2. Load and lock the exact partner assignment, shipment and leg tuple.
3. For `pickup` and `in_transit`, re-evaluate the canonical current dispatch authorization predicate **before** either first-time transition or idempotent success return.
4. Only after the currentness check, return the existing assignment for a valid duplicate event without inserting another event.
5. Preserve `exception` reporting as an independent safety escalation path: do not require current dispatch authorization to report an incident or request help.
6. Keep delivery completion exclusively behind authorized POD review; never add a driver-supplied delivered event.
7. Ensure helper validation distinguishes ROAD driver checks from non-road modes and preserves multi-leg custody semantics.

## 4. Required tests

- Single-leg ROAD pickup/transit: current exact authorization allows.
- Single-leg ROAD pickup/transit: missing, revoked, expired or mismatched authorization denies.
- Multi-leg subsequent leg: missing accepted custody transfer denies.
- Partner compliance, capability, service-area or organization state becomes stale after pickup: duplicate transit retry denies currentness (without adding another event).
- Capacity binding/reservation expires, is revoked or mismatches assignment/partner/leg: first attempt and duplicate retry deny.
- Vehicle binding or required vehicle evidence becomes invalid: pickup/transit deny.
- Duplicate event while all currentness predicates remain valid: returns idempotently and creates no duplicate event.
- Exception report after authorization becomes stale: remains available, records an auditable exception, does not advance delivery state.
- Cross-driver, cross-partner, cross-shipment and cross-leg IDs deny.
- Delivery event remains unsupported; only verified canonical POD can complete delivery.

## 5. Source and migration disposition

The live Staging function is stronger for single-leg and ROAD currentness, but its logical migration source `20261126183316 phase00_require_dispatch_authorization_for_all_driver_trip_events` has not been recovered as exact SQL in the tracked repository history. The ledger entry is not proof of migration contents.

A new Production migration, if required after source recovery is exhausted, must be explicitly labelled reconstructed from verified live definitions, include the helper and public caller as a coherent unit, preserve grants/ownership/volatility/search_path, and be reviewed and replayed in a disposable PostgreSQL fixture. No SQL was applied in this audit.

## 6. Scope and safety

- Read-only live SQL definition retrieval in Production and Staging.
- No function invocation, JWT impersonation, test assignment, row insertion, trigger execution, grant change, migration application or data mutation.
- No driver, customer, partner, shipment or financial records were changed.
- This is static definition analysis; no live exploit or runtime retry test was performed.

**Disposition: Keep driver onboarding, pickup/transit, dispatch and POD operational launch NO-GO until the helper/caller reconciliation and retry-currentness tests pass.**
