# P0-B2h — Production read-only quote compatibility audit

**Date:** 2026-12-04  
**Production project:** `logistics-saas` (`ebltviniygljwwseplph`, ap-northeast-1, PostgreSQL 17.6.1.165)  
**Comparison project:** `KRIM Logistics Staging` (`qrpcivhdxobiaofppbkl`, ap-south-1, PostgreSQL 17.11.0.018)  
**Scope:** Read-only catalog, migration-history, aggregate row-count, function-definition, constraint, and trigger inspection. No business-row values, customer contact data, or credentials were selected.  
**Status:** Audit only. No writes, DDL, migration, deployment, branch/database changes, merge or production modification.

## Executive decision

**Do not apply the unified quote architecture migration to production or staging yet.** Production contains live operational records that are absent from the staging quote engine's test baseline, and production/staging migration histories and PostgreSQL minor versions differ.

Production has 18 `krim_shipments` and 7 `krim_quotes` (6 accepted, 1 sent). All 7 quotes are linked to shipments; the six accepted quotes are linked to confirmed shipments and the one sent quote is linked to a quoted shipment. Yet production has zero quote versions, zero quote items, zero quote events, zero pricing calculation runs, zero orchestration runs, zero booking requests and zero customer service requests.

This means the existing accepted/sent quote records are not represented by the newer versioned quote-orchestration graph. They must be treated as historical/live business records and preserved. A migration that assumes all quotes have versions or can safely backfill a source request/run would be unsafe.

## 1. Project and migration-history comparison

- Both Supabase projects are active and healthy.
- Production PostgreSQL: 17.6.1.165.
- Staging PostgreSQL: 17.11.0.018.
- Production latest applied migration observed: `20261124071550 krim_report_operational_exception`.
- Staging latest applied migration observed: `20261127093019 phase00_restore_rls_scoped_route_plan_reads`.
- Staging migration history is ahead of production by later Phase 00 migrations. The projects are not schema/migration-identical.
- This audit did not attempt to replay migrations, pull schemas, or alter migration history.

## 2. Exact production row counts

| Production table | Rows |
|---|---:|
| `krim_customer_service_requests` | 0 |
| `krim_booking_requests` | 0 |
| `krim_quote_orchestration_runs` | 0 |
| `krim_pricing_calculation_runs` | 0 |
| `krim_shipments` | 18 |
| `krim_quotes` | 7 |
| `krim_quote_versions` | 0 |
| `krim_quote_items` | 0 |
| `krim_quote_events` | 0 |

### Quote and shipment state summary

- Quotes: 6 `accepted`, 1 `sent`.
- Shipment states: 8 `draft`, 6 `confirmed`, 3 `quoted`, 1 `closed`.
- Quote-to-shipment links: 7 of 7.
- Six accepted quotes link to confirmed shipments.
- One sent quote links to a quoted shipment.
- Shipment `booking_request_id` UUID populated: 1.
- Shipment `legacy_shipment_request_id` populated: 0.

No individual quote amount, shipment number, user, organization, address, contact or other customer-specific value was retrieved for this report.

## 3. Production schema findings

### Orchestration source identity

- `krim_quote_orchestration_runs.booking_request_id` is nullable bigint.
- `krim_quote_orchestration_runs.quote_id` is nullable bigint.
- No FK from `booking_request_id` to either `krim_booking_requests` or `krim_customer_service_requests` was observed.
- No typed `customer_service_request_id` column or source discriminator was observed.
- The only orchestration unique constraint observed is `run_number`.
- Production has no orchestration rows to classify, but this does not remove the schema defect.

### Shipment and request relationships

- `krim_shipments.booking_request_id` is UUID.
- `krim_shipments.legacy_shipment_request_id` is bigint FK to the legacy `shipment_requests` table.
- `krim_booking_requests` has bigint `quote_id` and `shipment_id` columns, but the table currently has zero rows.
- `krim_customer_service_requests` has no direct `shipment_id` or `quote_id` columns.
- `krim_quotes.shipment_id` is a required FK to `krim_shipments.id`.
- `krim_quote_versions.pricing_calculation_run_id` exists but has zero version rows; no orchestration FK was observed on the pricing calculation table.

Do not repurpose the shipment UUID booking field for a bigint request ID. Do not backfill a customer-service source link from a numeric ID coincidence.

### Quote constraints

- `krim_quotes` has a status CHECK for draft/sent/accepted/rejected/expired/cancelled, amount nonnegative, and FKs to shipment, customer organization, currency and optional partner quote.
- `krim_quote_versions` has unique `(quote_id, version_number)`; no quote versions currently exist.
- `krim_quote_items` has quote FK, currency FK and nonnegative quantity/price checks; no item rows currently exist.
- `krim_quote_events` has no finalization-per-orchestration uniqueness constraint; no event rows currently exist.
- These empty child tables do not make existing parent quotes disposable. Their accepted/sent statuses and linked shipments are existing operational state.

## 4. Production function and security findings

The following current production function definitions were inspected read-only:

- `public.krim_request_quote_for_service_request(bigint)`
- `public.krim_internal_calculate_quote_pricing(bigint)`
- `public.krim_internal_finalize_quote_from_orchestration(bigint)`
- `krim_internal.start_quote_orchestration(bigint, uuid, text)`
- `krim_internal.create_quote_from_booking(bigint, uuid, text, numeric, timestamptz, text)`

The production customer service request function writes the source request ID into orchestration `booking_request_id`. The legacy booking orchestration function writes a booking request ID into the same field. The finalizer interprets it as a customer service request ID. The polymorphic identity risk therefore exists in production code, not only in staging.

The finalizer's production definition also:
- Locks the orchestration run.
- Does not check for an existing finalization result/receipt before inserting children.
- Uses a one-hour same-customer/same-route draft-shipment lookup.
- Appends a quote version, quote item, quote event and audit event on each successful call.
- Stores result links in JSON and does not populate the orchestration row's relational `quote_id`.

Observed finalizer/pricing/orchestration function ownership and execution ACLs were `postgres` owner with EXECUTE granted to `postgres` and `service_role`; no authenticated or anon grant was observed on these inspected functions. SECURITY DEFINER routines have configured search_path values, but a broader function-by-function security review is still required before any rewrite.

### Additional production writers and consumers identified

Read-only catalog search found these quote/request-related routines, among others:

- `krim_internal.accept_quote_and_commit`
- `krim_internal.convert_commitment_to_shipment`
- `krim_internal.create_booking_conversion`
- `krim_internal.create_quote_from_booking`
- `krim_internal.start_quote_orchestration`
- `krim_accept_global_quote`
- `krim_award_partner_quote_for_checkout`
- `krim_cancel_customer_quote_after_partner_rejection`
- `krim_create_global_quote`
- `krim_create_tariff_quote`
- `krim_customer_accept_quote`
- `krim_customer_prepare_partner_quote`
- `krim_customer_reject_quote`
- `krim_internal_calculate_quote_pricing`
- `krim_internal_check_network_capability`
- `krim_internal_create_partner_matching_run`
- `krim_internal_finalize_quote_from_orchestration`
- `krim_internal_prepare_customer_quote`
- `krim_internal_prepare_payment_for_accepted_quote`
- `krim_request_quote_for_service_request`
- `krim_submit_customer_service_request`

This is a name-level inventory from catalog source search, not yet a complete dependency graph. Every routine's read/write behavior, caller, frontend consumer, trigger, schedule and API contract must be classified before implementation.

## 5. Production triggers and side effects

- `krim_quotes` has an AFTER INSERT quote-creation audit trigger.
- `krim_shipments` has multiple triggers for market/corridor guards, initial shipment-leg creation, shipment audit, readiness/status enforcement, status events/history, capacity guards/releases and operational snapshot refresh.
- Shipment creation is therefore not a simple isolated insert.
- The finalizer must be tested against these triggers in staging; the implementation must not bypass market/corridor/readiness guards.

## 6. Impact on the proposed P0-B2g design

The unified design remains the right direction, but the rollout must be more conservative:

1. **Preserve the seven existing production quotes and 18 shipments.** No automatic version/item/event backfill is authorized or assumed.
2. **Keep legacy and current source flows isolated.** Existing legacy `shipment_requests`, booking requests, and newer customer service requests are distinct entities.
3. **Use additive schema only after compatibility analysis.** Add typed source links without dropping or reinterpreting `booking_request_id` during the compatibility window.
4. **Do not infer historical source identity.** Production has zero orchestration, booking-request and customer-service-request rows; existing quote/shipment rows cannot be attributed to a new orchestration run by ID or time.
5. **Define behavior for pre-versioned quotes.** Existing accepted/sent quote records have no version history in these tables. New versioning must not silently rewrite their state or manufacture historical commercial terms.
6. **Protect accepted quotes and confirmed shipments.** Regression tests must prove quote acceptance, shipment confirmation, payment binding and partner award paths remain unchanged.
7. **Resolve quote concurrency separately from source identity.** Quote-level locking and durable finalization receipt are still needed for new orchestration runs.
8. **Compare migrations and schema drift first.** Staging is ahead of production; do not simply apply staging assumptions to production.

## 7. Required next work

### P0-B2h.1 — Full dependency matrix
- Trace every listed routine's definition, ACL, callers and table writes.
- Inspect frontend/Edge Function RPC references and cron/scheduled invocations.
- Classify each path as legacy shipment, booking request, partner quote, tariff quote, global quote or customer-service orchestration.
- Document all transitions that can update accepted quotes or confirmed shipments.

### P0-B2h.2 — Existing-record preservation plan
- Establish read-only snapshots of the seven quote IDs and their shipment IDs in a restricted internal evidence record; do not publish IDs or PII in a public PR.
- Determine how the accepted quote state was created and how payment/booking records refer to these quotes.
- Define a no-touch preservation invariant for existing quote IDs and their linked shipment IDs.
- Do not add synthetic quote versions for historical records without independently verified source terms and explicit approval.

### P0-B2h.3 — Staging migration parity
- Compare migration histories and schema objects; identify staging-only migrations and production-only differences.
- Reconcile intended deployment order and dependency versions.
- Generate any future migration using Supabase CLI, validate against a disposable local/staging clone, and obtain explicit approval before applying to staging.

### P0-B2h.4 — Controlled synthetic test
- Use new synthetic customer/booking records in staging only after explicit approval for test data writes.
- Include deliberately colliding numeric IDs across source tables.
- Prove retry, concurrency, rollback, quote lifecycle and preservation of legacy quote paths.
- No production test writes.

## 8. Safety and release gates

- This audit used SELECT/catalog reads only.
- No production or staging row was inserted, updated or deleted.
- No DDL, migration, deployment, function replacement, schedule, email, merge or live activation occurred.
- Production remains unchanged.
- Any staging fixture write, schema migration, deployment or production modification requires separate explicit approval.
- Existing accepted quotes and confirmed shipments must be treated as live business records, not test fixtures.

**Conclusion:** P0-B2h confirms that production is not an empty clone of staging. The seven existing quotes and 18 shipments create a strict preservation requirement. The next safe step is the full dependency and existing-record preservation matrix—not a migration or finalizer patch.
