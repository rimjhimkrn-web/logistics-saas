# KRIM P0 Shipment Dispatch, Driver and POD Negative-Test Matrix

**Status:** Test plan only — not executed  
**Date:** 2026-12-01  
**Target:** Disposable isolated database seeded from reviewed schema, then staging only after test isolation is proven  
**Production:** Explicitly excluded

## Purpose

Define repeatable negative and positive tests for shipment assignment, exact-leg dispatch authorization, capacity reservation, driver trip milestones, delivery evidence, POD review, and legacy shipment paths. The tests must prove that invalid or cross-tenant actions fail closed without changing unrelated records.

This document does not authorize database changes, staging writes, production tests, migration replay, or live shipment operations.

## Current audit baseline

The read-only audit found:

- Production: 18 canonical shipments, 1 shipment leg, 0 partner assignments, 0 driver assignments, 0 dispatch authorizations, 0 POD records, 0 driver evidence records, 0 legacy dispatch rows, 8 legacy shipment requests.
- Production and staging have different definitions for several dispatch/POD safeguards.
- Staging has later single-leg and all-driver-trip-event authorization safeguards, plus exact identity/evidence constraints, but privileged dispatch finalizers still require reconciliation.
- Both environments retain the legacy dispatch/status pathway weaknesses identified in the P0 audit.
- These counts are point-in-time audit results, not a guarantee that test fixtures remain absent.

## Safety rules

1. Never run negative tests against production.
2. Do not create, update, or delete staging records until a dedicated isolated test tenant, fixture IDs, cleanup strategy, and explicit staging test window are approved.
3. Prefer a disposable local Supabase/Postgres database restored from a reviewed schema snapshot. Do not restore production data.
4. Use synthetic organizations, users, partner memberships, drivers, vehicles, shipments, legs, reservations, and evidence objects only.
5. Never use real customer/partner/driver PII, real storage evidence, provider payment references, or real GPS.
6. Every test must run in a transaction or isolated fixture namespace and roll back/clean up reliably.
7. Assert both the expected error and unchanged database state.
8. Run tests as distinct identities/roles: unauthenticated, customer A, customer B, partner A, partner B, driver A, driver B, platform reviewer, and service role. Do not simulate one actor by merely changing a request body.
9. Record function version/hash, migration set, fixture IDs, actor role, expected outcome, actual outcome, and before/after row counts.
10. No test may mark a shipment delivered except the explicit positive POD workflow test using synthetic evidence.

## Test fixture model

Create two synthetic organizations (Org A and Org B), two partner organizations (Partner A and Partner B), two driver identities (Driver A and Driver B), one active road vehicle per partner, and a two-leg route plus a separate single-leg shipment.

Required fixture variants:

- Single-leg shipment with accepted partner assignment and confirmed reservation.
- Single-leg shipment with assignment but no capacity reservation.
- Two-leg shipment with exact per-leg partner assignments and reservations.
- Cross-partner shipment/leg mismatch.
- Driver with active membership and current licence/documents.
- Driver with inactive membership, expired licence, missing document, and wrong vehicle binding.
- Dispatch authorization in active, revoked, expired/stale, and wrong-idempotency-key states.
- POD with valid evidence and variants for wrong owner, wrong driver assignment, wrong leg, wrong partner assignment, missing object, and non-delivery evidence type.
- Legacy shipment request owned by Partner A and a request not assigned to Partner B.

Fixtures must use only synthetic values and private test storage objects.

## Negative-test matrix

| ID | Actor / entry point | Invalid condition | Expected result | State invariant |
|---|---|---|---|---|
| D-01 | Partner A → dispatch authorization | Assignment belongs to Partner B | Deny | No authorization or execution event |
| D-02 | Partner A → dispatch authorization | Assignment references another shipment leg | Deny | No cross-leg binding |
| D-03 | Partner A → dispatch authorization | Capacity leg binding absent | Deny | No authorization created |
| D-04 | Partner A → dispatch authorization | Reservation absent | Deny | No authorization created |
| D-05 | Partner A → dispatch authorization | Reservation belongs to another partner | Deny | No reservation reassignment |
| D-06 | Partner A → dispatch authorization | Reservation is for another shipment/leg | Deny | No authorization created |
| D-07 | Partner A → dispatch authorization | Reuse idempotency key for another leg | Deny | Original authorization unchanged |
| D-08 | Partner A → dispatch authorization | Reuse revoked authorization | Deny | Revoked record remains revoked |
| D-09 | Partner A → dispatch authorization | Shipment terminal or leg already dispatched | Deny | No duplicate dispatch |
| D-10 | Partner A → privileged dispatch finalizer | Exact-leg authorization missing | Deny | No shipment/leg status change |
| D-11 | Partner A → privileged dispatch finalizer | Capacity reservation missing or mismatched | Deny | No dispatch/commitment created |
| D-12 | Driver A → trip milestone RPC | Driver assignment belongs to Driver B | Deny | No trip/tracking/execution event |
| D-13 | Driver A → pickup/transit RPC | Exact-leg authorization missing on a single-leg shipment | Deny | No pickup/transit event |
| D-14 | Driver A → trip milestone RPC | Authorization revoked, expired, or no longer current | Deny | No milestone/status mutation |
| D-15 | Driver A → trip milestone RPC | Driver membership inactive | Deny | No milestone/status mutation |
| D-16 | Driver A → trip milestone RPC | Wrong vehicle or partner assignment | Deny | No milestone/status mutation |
| D-17 | Driver A → trip milestone RPC | Transit before pickup | Deny | No transit event |
| P-01 | Driver A → POD submit | Driver does not own assignment | Deny | No POD or evidence association |
| P-02 | Driver A → POD submit | Driver assignment leg differs from POD leg | Deny | No POD created |
| P-03 | Driver A → POD submit | Partner assignment belongs to Partner B | Deny | No POD created |
| P-04 | Driver A → POD submit | Evidence object missing, public, or owned by another user | Deny | No evidence accepted |
| P-05 | Driver A → POD submit | Assignment not in transit | Deny | No POD created |
| P-06 | Driver A → POD submit | Invalid evidence type, MIME, size, or metadata | Deny | No evidence association |
| P-07 | Platform reviewer → POD review | Reviewer lacks AAL2 or admin.platform | Deny | POD remains submitted/under review |
| P-08 | Platform reviewer → POD review | Reviewer is assigned driver on same shipment | Deny | No POD verification |
| P-09 | Platform reviewer → POD review | Evidence owner/driver/assignment/leg mismatch | Deny | No delivery authorization |
| P-10 | Platform reviewer → POD review | POD already terminal or decision invalid | Deny | No duplicate terminal transition |
| L-01 | Partner B → legacy dispatch insert | Shipment request belongs to Partner A | Deny | No dispatch row |
| L-02 | Partner A → legacy dispatch insert | Dispatch status is delivered without canonical POD | Deny | No legacy delivered state |
| L-03 | Partner A → legacy shipment update | Direct transition picked_up → delivered | Deny | Status and delivered_at unchanged |
| L-04 | Partner A → legacy shipment update | Direct transition in_transit → delivered | Deny | Status and delivered_at unchanged |
| L-05 | Partner A → legacy dispatch update | Dispatch mutation attempts to set delivered without verified POD | Deny | No delivered synchronization |
| X-01 | Customer A → any shipment/leg read or mutation | Target belongs to Org B | Deny or return no rows | Org B data unchanged |
| X-02 | Driver A → evidence read | Evidence belongs to Driver B | Deny | No object disclosure |
| X-03 | Anonymous → privileged RPC | Any dispatch, milestone, POD review, or internal finalizer call | Deny | No state change |
| X-04 | Authenticated non-admin → POD review/internal finalizer | Missing platform permission | Deny | No state change |

## Positive-control tests

| ID | Valid condition | Expected result |
|---|---|---|
| P-CTRL-01 | Correct partner, exact leg, confirmed capacity binding and reservation, current authorization | Dispatch authorization succeeds once |
| P-CTRL-02 | Correct driver, active membership, verified vehicle/licence/documents, current authorization | Pickup milestone succeeds |
| P-CTRL-03 | Pickup complete and authorization remains current | Transit milestone succeeds |
| P-CTRL-04 | Correct driver, in-transit assignment, private evidence object owned by driver | POD submission succeeds as submitted, not delivered |
| P-CTRL-05 | Independent AAL2 platform reviewer, valid evidence and no reviewer/driver conflict | POD review verifies and delivery transition is recorded once |
| P-CTRL-06 | Retry same idempotency key for same operation | Same result, no duplicate authorization/events |
| P-CTRL-07 | Valid multi-leg shipment with custody handover from immediately preceding leg | Next-leg authorization succeeds only after handover |

## Required assertions

For every negative case, assert all applicable invariants:

- SQLSTATE / stable application error code is expected and does not leak protected row data.
- No new authorization, dispatch, assignment, POD, evidence association, trip event, tracking event, audit event, notification, or financial event is created.
- No status, delivered timestamp, partner ID, driver ID, vehicle ID, reservation, capacity binding, or shipment-leg reference changes.
- No cross-organization or cross-partner rows become visible.
- No duplicate side effects occur on retry.
- Rejection is logged safely without recording secrets, raw evidence, GPS, or unnecessary PII.

## Test execution sequence

1. Freeze and fingerprint the exact schema/function set under test.
2. Create the disposable database from reviewed schema only.
3. Apply only a fully reconciled migration sequence to that disposable database.
4. Seed synthetic fixtures and verify all fixture relationships.
5. Run authorization/RLS tests first.
6. Run dispatch/reservation tests.
7. Run single-leg and multi-leg driver milestone tests.
8. Run evidence ownership and POD review tests.
9. Run legacy pathway tests.
10. Run positive controls and idempotency/retry tests.
11. Capture before/after invariants and logs.
12. Destroy the disposable database and verify cleanup.
13. Only after all tests pass, repeat a scoped test in an isolated staging tenant with approval.
14. Production remains excluded until a separately reviewed migration, rollback, monitoring, and release plan is approved.

## Release gates

- **Gate A — Source integrity:** each tested function matches the reviewed source hash and migration lineage.
- **Gate B — Authorization:** all negative cross-user, cross-org, cross-partner, and cross-leg tests reject.
- **Gate C — Dispatch:** both privileged finalizers require the same canonical exact-leg authorization and exact capacity reservation.
- **Gate D — Driver progress:** single-leg and multi-leg pickup/transit both require current exact-leg authorization.
- **Gate E — POD:** submission and review bind driver, assignment, partner, shipment, leg, private object ownership, and independent reviewer.
- **Gate F — Legacy:** no direct legacy path can create dispatch or delivered state without canonical verified POD.
- **Gate G — Regression:** valid customer, partner, driver, control-tower, and notification journeys still pass.
- **Gate H — Operations:** rollback, audit logging, monitoring, incident handling, and support runbooks are ready.

A single failed negative test blocks release. A passing static inspection is not a substitute for executed tests.

## Known blockers before test execution

- No isolated disposable database has been confirmed for this test suite.
- Exact historical migration lineage is still under reconciliation.
- Both privileged dispatch finalizers need reviewed remediation.
- Legacy dispatch and delivered-status pathways need a safe replacement plan.
- Test fixtures and cleanup automation have not yet been created.
- No end-to-end test results exist yet.

## Decision

**Test plan prepared; execution not authorized or performed.** Production migration, dispatch, and delivery remain NO-GO until all release gates pass.
