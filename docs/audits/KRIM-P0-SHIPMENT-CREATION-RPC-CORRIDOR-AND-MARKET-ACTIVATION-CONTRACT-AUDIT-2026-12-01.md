# KRIM P0 Shipment Creation RPC, Corridor Trigger and Market Activation Contract Audit — 2026-12-01

## Scope and safety

Read-only comparison of production and staging shipment-creation RPCs, trigger definitions, corridor dossier controls, country/market activation state, and initial-leg creation. No RPC was invoked with a real user JWT. No database writes, policy changes, migrations, deployments or booking attempts were made.

## 1. Confirmed RPC call chain defect

The authenticated customer booking path calls:

`public.krim_create_global_shipment_idempotent(bigint,jsonb,jsonb,text,numeric,text,text,uuid)`

The function:
- binds the actor to `auth.uid()`;
- checks organization access and `shipment.create`;
- checks organization status active;
- serializes retries with an advisory transaction lock;
- compares route, place labels/types/coordinates, goods, weight, mode and route type on reuse;
- calls the 7-argument `krim_create_global_shipment_from_places(..., transport_mode, route_type)`;
- assigns `booking_request_id` after the shipment creator returns.

The 7-argument wrapper calls the 6-argument `krim_create_global_shipment_from_places(..., transport_mode)`, which:
1. calls the 5-argument place creator;
2. after it returns, updates `requested_transport_mode`;
3. returns the updated shipment.

The 5-argument place creator resolves or creates active location rows, then calls `krim_create_global_shipment(customer_org, origin_location_id, destination_location_id, goods, weight)`.

That lowest-level function inserts a `krim_shipments` row with customer, origin, destination, goods, weight and draft status — but **does not set requested_transport_mode or requested_route_type**.

### Why the chain is incompatible with the live trigger contract

Production has a BEFORE INSERT OR UPDATE trigger on `krim_shipments`:

`krim_enforce_corridor_compliance_before_shipment_write`

Its trigger function `private.krim_enforce_corridor_compliance_on_shipment_write()` rejects any shipment write when:
- origin or destination location is missing;
- requested transport mode is missing;
- there is no active corridor for the exact origin/destination location pair;
- no approved-for-activation dossier matches the mode; or
- mandatory corridor controls / country pack controls are missing, expired, unapproved or lack reviewed source evidence.

Because the current RPC chain inserts the shipment before setting its requested mode, the insert would be rejected by the trigger even if the market were otherwise activated. The later mode UPDATE cannot repair a row that never inserted. This is a deterministic static contract mismatch, not a live invocation result.

A second BEFORE trigger, `krim_enforce_market_activation_before_shipment_write`, checks both location countries through `private.krim_market_country_operational`. That check also runs on the initial insert.

## 2. Current production activation state

Read-only snapshot:

- India market catalogue row: active / is_active=true.
- India operational status: blocked.
- Verified active partner capabilities in India: 0.
- Mandatory market assessments approved: 0 of 22.
- Mandatory requirements with reviewed sources: 0.
- India country pack controls approved: 0 of 18 expected.
- India country pack status: research_pending.
- India market gate blockers include no verified active partner capability, missing/unapproved mandatory assessments, missing reviewed sources/qualified opinions, and incomplete country pack controls.
- Network corridors: 7 total, 0 active.
- Corridor compliance dossiers: 0 total, 0 approved.
- Country operating packs: 249 total, 0 approved.

Therefore even after the RPC ordering defect is corrected, a real booking must remain blocked until a route has an approved exact corridor dossier and both endpoint markets/country packs are operationally eligible. Do not mark India active merely because the catalogue row is active.

## 3. Staging comparison

The same shipment-creation RPC chain and the same corridor / market activation triggers were found in staging. Staging also has an additional shipment-created in-app event trigger not present in the production trigger list at this snapshot.

The core RPC/trigger ordering defect is therefore not resolved by copying the current staging definitions into production. The staging event trigger is a positive notification improvement, but its outbox/delivery semantics still require the separate notification reliability workstream.

## 4. Initial leg creation

Production has `trg_krim_ensure_initial_shipment_leg` AFTER INSERT OR UPDATE OF requested mode/origin/destination. It:
- creates a single first leg for active ROAD/RAIL/OCEAN/AIR/WAREHOUSE modes when no leg exists;
- does not fabricate a single leg for MULTIMODAL or SPECIALIST modes;
- preserves an existing route plan.

This is consistent with avoiding fake single-leg representations for multimodal services. The future canonical creation function must ensure route/leg creation is atomic and must either construct a validated multimodal plan or explicitly leave the shipment in a non-dispatchable planning state. It must not silently claim a complete route exists.

## 5. Required correction design (not applied)

Do not weaken or bypass corridor or market triggers. Replace the multi-stage insert-then-update chain with one reviewed atomic internal creation path that:

1. derives actor from `auth.uid()`, checks active membership, `shipment.create`, active organization and explicit customer/shipper organization type;
2. validates finite positive weight, supported mode and route type, coordinates, country codes and normalized place identity;
3. resolves/creates locations in the same transaction, with catalogue governance and duplicate/location matching safeguards;
4. resolves exact origin/destination IDs and validates both endpoint market gates;
5. validates an active exact-location corridor, approved dossier, selected mode and every current mandatory control / country pack source;
6. inserts the shipment with origin, destination, requested mode, route type and booking UUID set in the INSERT itself, so the BEFORE triggers see the complete contract;
7. creates the correct initial single-mode leg or validated multimodal plan atomically;
8. emits shipment-created event and durable in-app notification history in the same transaction, without representing email/push as delivered until provider delivery evidence exists;
9. preserves organization-scoped booking UUID idempotency and rejects changed-payload reuse;
10. keeps all freight payment, settlement and payout paths disabled.

The public client should call one narrow idempotent wrapper. Lower-level creators should be internal-only, and authenticated EXECUTE on the non-idempotent 7-argument wrapper should be removed only after caller tracing, disposable replay and staging negative/positive tests.

## 6. Required tests before booking release

- active customer organization + authorized member + approved route succeeds;
- partner, driver, inactive org, non-customer org and revoked member are denied;
- missing mode, unsupported mode, malformed country/coordinates, non-finite or non-positive weight denied;
- inactive origin/destination market denied;
- no exact active corridor, no dossier, mode mismatch, expired or unreviewed mandatory control denied;
- missing/expired country pack control denied;
- shipment insert includes mode/route before trigger execution;
- exact retry returns one shipment; changed payload with same booking UUID rejected;
- concurrent same booking UUID yields one shipment;
- single-mode creates exactly one initial leg; multimodal creates only validated plan legs or remains explicitly planning-only;
- event history created once and retry-safe; no false email/push-delivered status;
- transaction rollback leaves no partial shipment, location, leg or event on any failed gate.

## Decision

**Current booking creation:** NO-GO (correctly paused in web clients).  
**RPC / trigger contract:** confirmed deterministic mismatch in function ordering.  
**Market / corridor activation:** NO-GO for India and all inspected corridors in this snapshot.  
**Staging as a fix source:** NO-GO; same RPC/trigger mismatch.  
**Production or staging mutation:** none.  
**Next gate:** recover/reconcile exact migration source, implement the atomic function in a disposable PostgreSQL replay, validate the complete acceptance matrix, then stage-only deploy and verify before any production release.


## 7. Public execution surface and idempotency bypass review

The production privilege check for all shipment-creation overloads shows:

| Function | Authenticated EXECUTE | Anonymous EXECUTE | Finding |
|---|---:|---:|---|
| `krim_create_global_shipment(...)` | Yes | No | Direct non-idempotent creation entry point |
| `krim_create_global_shipment_from_places(..., transport_mode, route_type)` (7 args) | Yes | No | Direct non-idempotent entry point |
| `krim_create_global_shipment_from_places(..., transport_mode)` (6 args) | No | No | Internal-only |
| `krim_create_global_shipment_from_places(...)` (5 args) | No | No | Internal-only |
| `krim_create_global_shipment_idempotent(..., booking_request_id)` | Yes | No | Preferred customer client entry point |

All are SECURITY DEFINER. The direct `krim_create_global_shipment` function checks organization access and `shipment.create`, but has no booking UUID, no idempotency lock, no explicit active-customer-organization type/status gate, and its current insert omits requested transport mode/route type. It only rejects negative weight (zero is accepted) and has weaker input validation than the idempotent wrapper.

The 7-argument place wrapper is also directly executable by authenticated users and creates without a booking UUID. It checks route type/country-code consistency but relies on the downstream creator and then updates requested route type after the shipment insert.

These direct public entry points must be included in the revocation/caller-closure plan. Do not revoke in production until frontend, Edge Function, workflow and RPC dependency tracing is complete and replacement calls pass staging tests. The preferred end state is one public idempotent wrapper; all lower-level creation functions are private/internal and inaccessible to client roles.


## 8. Literal client RPC callsite cross-check

The latest repository dependency-scan artifact was inspected. It records exactly three literal callsites for the canonical idempotent creator:
- `mobile/krim-customer/src/CustomerWorkspace.tsx`;
- `public/customer-os/customer-services/booking-request.html`;
- `public/shipper/booking-request.html`.

No literal callsite for either directly executable non-idempotent creator (`krim_create_global_shipment` or the 7-argument `krim_create_global_shipment_from_places`) appears in that inventory. This reduces evidence of current in-repository direct use but does not prove there are no dynamic RPC names, external clients, stale deployed bundles, or unindexed consumers. The source scanner identified 18 dynamic/nonliteral callsites overall, so revocation still requires review of those and a staged allowlist test.


## 9. Disposable PostgreSQL atomic-creation contract harness — passed

Added:
- `tests/shipment-creation/atomic-creation-contract.sql`
- `.github/workflows/krim-shipment-creation-contract-harness.yml`

The PostgreSQL 17 job creates a synthetic isolated schema, executes a SECURITY DEFINER idempotent creator, enforces a BEFORE INSERT market/corridor/dossier trigger, creates a single-mode leg and one shipment-created event, then rolls back the entire test transaction.

**17 assertions passed**, covering:
1. valid customer positive creation;
2. exact retry returns the same shipment;
3. only one shipment exists for the organization/booking UUID;
4. exactly one initial road leg;
5. one shipment-created event;
6. retry creates no duplicate leg/event;
7. changed payload on same booking UUID rejected;
8. partner organization rejected;
9. suspended organization rejected;
10. zero weight rejected;
11. unsupported transport mode rejected;
12. revoked membership rejected;
13. partner actor cannot create a customer shipment;
14. inactive destination market rejected;
15. missing exact corridor rejected;
16. mode without approved current dossier rejected;
17. multimodal shipment stays in planning and does not fabricate a single leg.

GitHub Actions run `46586954268` completed successfully on commit `503849ed72422a59394a7d8ca2f393feeabb491a`. All seven companion workflows on that same commit also passed: production smoke checks, static links, dispatch identity tests, tenant-isolation harness, customer intake contract, legacy dependency scan and RPC dependency scan.

### Strict limitations

This harness proves the proposed contract model is internally executable in a clean PostgreSQL 17 instance. It is **not** a replay of KRIM's actual schema, actual corridor triggers, actual authorization functions, actual RLS or migration history. It does not prove concurrency under multiple database sessions, actual geocoding/location catalogue behavior, exact market country-pack data, provider delivery or live JWT behavior. Those remain required before implementation/release. The harness is a design guard, not approval to enable bookings.

## 10. Current decision

- Synthetic atomic contract: PASS.
- Actual KRIM RPC/trigger contract: still mismatched and unreconciled.
- Production and staging changes: none.
- Production and staging migration: NO-GO.
- Live customer booking: remains intentionally disabled.


## 11. Historical migration source recovery — important permission and sequencing evidence

The repository Git tree was inspected at both the current main base commit and historical Phase00 commit. Exact source SQL was recovered for the following relevant migrations (some repository timestamps differ from the applied production ledger versions, so reconcile by migration name/content rather than timestamp alone):

- `20261025114551_retire_legacy_shipment_rpc_without_transport_mode.sql`
- `20261025114802_retire_legacy_shipment_rpc_and_lock_trigger_function.sql`
- `20261025141756_retire_legacy_place_shipment_overloads.sql`
- `20261025143059_enforce_active_markets_for_shipment_booking.sql`
- `20261104223000_krim_unify_market_activation_booking_gate.sql`
- `20261104231500_krim_enforce_market_activation_shipment_trigger.sql`
- `20261105001500_enforce_corridor_dossier_on_shipment_writes.sql`
- `20261105114500_enable_secured_customer_shipment_booking_rpc.sql`

Production ledger name mapping confirms these were applied under version IDs including:
- `20261025114551`, `20261025114802`, `20261025141756`, `20261025143059`;
- production version `20261104160356` for corridor dossier write enforcement;
- production version `20261105040557` for `enable_secured_customer_shipment_booking_rpc`;
- production versions `20261104153210` and `20261104153318` for the unified market gate and market activation shipment trigger.

### 11.1 Migration-order defect now traced to source

The recovered place creator migration calls the lower-level place creator, then updates `requested_transport_mode` after it returns. The 7-argument route wrapper then updates `requested_route_type` after that. The lower-level core insert therefore occurs before mode and route type are stored.

The later corridor migration adds a BEFORE INSERT OR UPDATE trigger that requires a non-empty requested mode and an exact active corridor with an approved dossier. This establishes the exact migration-order conflict, not just a code inference: a prior creation chain that writes mode after insert was followed by a trigger that requires mode during insert, with no atomic replacement migration found in the recovered source set.

### 11.2 Production-versus-staging EXECUTE privilege drift confirmed

A fresh explicit ACL inspection (not just `has_function_privilege`) shows:

| Function | Production authenticated EXECUTE | Staging authenticated EXECUTE |
|---|---:|---:|
| `krim_create_global_shipment(...)` | Yes | No |
| `krim_create_global_shipment_from_places(..., mode, route_type)` (7 args) | Yes | No |
| `krim_create_global_shipment_idempotent(..., booking UUID)` | Yes | Yes |

The recovered migration history explains the core creator grant: `enable_secured_customer_shipment_booking_rpc` explicitly grants authenticated EXECUTE on `krim_create_global_shipment`, even though an earlier retirement migration revoked it. The 7-argument wrapper is not revoked by `retire_legacy_place_shipment_overloads` (that migration revokes only the 5- and 6-argument overloads). Production retains authenticated ACL entries for both direct non-idempotent functions; staging has them revoked.

This is a concrete production/staging security drift. The intended public surface should be the idempotent wrapper only. Before changing production, confirm the canonical wrapper can invoke lower-level functions as owner, test on a disposable clone, reconcile migration ledgers and use a new reviewed forward migration. No privileges were changed in this audit.

### 11.3 Source recovery remains incomplete

The original production migration ledger contains the logical migration `add_idempotent_global_shipment_booking` (`20261022045656`) and related route metadata migrations, but those exact source files were not found in the current main or Phase00 Git trees inspected. The live definitions remain available from the production catalog, but any reconstruction must be labelled as reconstructed SQL, not recovered original migration source. This is still a blocker for a safe historical replay.
