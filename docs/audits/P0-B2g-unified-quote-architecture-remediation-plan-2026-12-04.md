# P0-B2g — Unified quote architecture remediation plan

**Date:** 2026-12-04  
**Environment reviewed:** KRIM Logistics Staging (`qrpcivhdxobiaofppbkl`, ap-south-1)  
**Purpose:** Combine the P0-B2b2, P0-B2e and P0-B2f findings into one safe implementation blueprint.  
**Status:** Design only. No application code, SQL migration, database write, deployment, schedule, merge or production change.

## Executive decision

Do not implement quote finalization as an isolated retry patch. The current path has three coupled integrity defects:

1. A shared orchestration column, `booking_request_id`, stores IDs from two different source tables without a source discriminator or FK.
2. The finalizer chooses a draft shipment using a one-hour customer/route heuristic and does not persist a typed source-to-shipment relationship.
3. The finalizer serializes calls for one orchestration run but still appends quote versions/items/events on a retry; no unique canonical finalization receipt exists.

These defects must be resolved as one controlled quote-domain change. The recommended target is **typed source identity + durable run-to-result receipt + atomic idempotent finalization + quote-level concurrency control**.

## 1. Target data contract

### 1.1 Typed orchestration source

Replace the polymorphic interpretation of `krim_quote_orchestration_runs.booking_request_id` with explicit source relationships:

- `booking_request_id bigint NULL REFERENCES public.krim_booking_requests(id)` for the legacy booking-request flow.
- `customer_service_request_id bigint NULL REFERENCES public.krim_customer_service_requests(id)` for the current customer-service flow.
- A CHECK constraint requires exactly one of these two source IDs to be non-null.
- Add partial unique indexes only after the business rule for concurrent/retry runs is agreed and existing rows are inventoried.

The finalizer for the current customer quote journey must require `customer_service_request_id` and explicitly reject legacy booking-source runs. Legacy booking quote creation remains on its separately reviewed path until compatibility is proven.

Do not infer source type from numeric ID, JSON alone, or whether a matching row happens to exist in one table.

### 1.2 Canonical finalization receipt

Introduce a dedicated relation (proposed name: `krim_quote_finalization_receipts`) with:

- One unique row per `orchestration_run_id` (FK).
- Typed FK to `customer_service_request_id`.
- FKs to the canonical `pricing_calculation_run_id`, `shipment_id`, `quote_id`, and `quote_version_id`.
- Immutable canonical response fields needed for replay, including the original `valid_until` and any returned status/amount/currency snapshot required by the API.
- Created timestamp and minimal diagnostic metadata.

The receipt is the single durable identity for the committed finalization result. `result_summary` remains useful as a response/cache summary, not the authoritative relationship.

Before adding constraints, inventory all rows/writers in staging and production. Do not backfill a receipt when source or result identity cannot be proven.

### 1.3 Stable shipment association

Remove the one-hour same-customer/same-route draft lookup.

Resolve shipment identity from an explicit relationship associated with the customer request or orchestration run. The preferred initial design is to store the shipment FK in the finalization receipt, with a unique run key. If the product requires one canonical shipment per customer request across multiple runs, add a separately reviewed request-to-shipment relation with an explicit uniqueness policy.

Do not reuse `krim_shipments.booking_request_id` for customer service request IDs: that existing column is UUID while both source request IDs are bigint.

### 1.4 Calculation identity

Add a durable orchestration-to-pricing-calculation FK (or make the receipt the canonical owner of that relation) only after every pricing calculation writer is inventoried. Enforce one canonical calculation per completed run where the business rule requires it.

The finalizer must verify that the selected calculation belongs to the same customer organization, request, route and pricing inputs as the orchestration run. JSON reference alone is not sufficient.

## 2. Atomic finalization contract

The finalizer should be a single database transaction with this order:

1. Validate service-role/backend invocation and lock the orchestration run.
2. Require the typed customer-service source FK and verify the source request belongs to the same customer profile/organization captured at intake.
3. Check for an existing finalization receipt.
   - If one exists, verify all linked IDs and calculation identity are consistent.
   - Return the original canonical response and validity timestamp.
   - Perform no inserts or updates to quotes, versions, items, events, shipments or audit records.
4. If no receipt exists, require completed orchestration status and validate the canonical pricing calculation and its immutable commercial snapshot.
5. Resolve/create the shipment through the stable run/request relationship; allow existing shipment triggers and route guards to reject ineligible corridors.
6. Lock the selected quote row (or a stable quote-identity lock) before allocating the next version number. A per-run lock alone does not protect two different runs sharing one quote.
7. Create the quote/version/items exactly once, using a stable item identity and the validated calculation snapshot.
8. Insert the immutable `quote.finalized` event and audit event once.
9. Insert the unique finalization receipt.
10. Update orchestration relational `quote_id`, `result_summary` and customer request status within the same transaction.
11. Commit and return the receipt's canonical response.

Any exception must roll back the entire transaction. A uniqueness conflict on the receipt must be handled by re-reading and validating the winner's canonical receipt, not by blindly retrying child inserts.

## 3. Quote version and event policy

- A retry of the same orchestration run is not a new commercial revision.
- A changed price, route, service scope or other commercial input must create a new, explicitly authorized orchestration/revision identity.
- Existing quote versions and immutable events must remain intact.
- The finalizer must not silently supersede accepted, rejected, expired or cancelled quote states.
- Existing partner-award, customer-accept/reject, global quote, expiry and quote-presentment routines must be inventoried and regression-tested before changing shared quote write paths.
- Stable item-level identity is required if a quote can contain multiple transport, surcharge, tax or service items. Do not impose a one-item-only constraint based on the current simple transport-base item implementation.

## 4. Implementation work packages

### P0-B2g.1 — Compatibility inventory (read-only)
- Read production schema and row counts without writes.
- Compare migration history and schema drift between production and staging.
- Search every SQL function, trigger, Edge Function, frontend query and scheduled job that reads/writes orchestration source IDs, quote IDs, shipment IDs, calculation IDs, versions, items and events.
- Identify all legacy booking orchestration rows and current customer-service orchestration rows using verifiable evidence.
- Produce a collision/orphan/duplicate report; do not infer ambiguous rows.

**Exit:** reviewed source classification and compatibility matrix.

### P0-B2g.2 — Typed source migration design
- Design additive typed FK columns, validation CHECK, indexes and safe backfill.
- Keep old polymorphic column during compatibility window; do not drop or reinterpret it until all consumers are migrated.
- Define dual-read/dual-write period and rollback behavior.
- Reconcile orphaned and ambiguous records manually.

**Exit:** migration reviewed against production data and every known writer.

### P0-B2g.3 — Stable result mapping and calculation linkage
- Finalize receipt table schema and canonical uniqueness policy.
- Decide whether customer request has one shipment or multiple shipment revisions.
- Add stable calculation relationship after all writers are accounted for.
- Define retention and immutability controls for receipts.

**Exit:** FK graph and uniqueness rules approved.

### P0-B2g.4 — Idempotent finalizer implementation
- Implement the transaction contract above.
- Keep SECURITY DEFINER search_path fixed and schema-qualify object references.
- Preserve service-role-only execution and existing authenticated boundary.
- Add fail-closed validation for source, calculation, customer, route and quote state.
- Do not broaden the generic workflow queue worker to process quote runs; use a dedicated quote worker/lease design after separate review.

**Exit:** code review and Deno/SQL static validation complete; no deployment assumed.

### P0-B2g.5 — Staging integration and fault testing
- Generate the migration using the proper Supabase CLI workflow.
- Apply only to staging after explicit approval.
- Use isolated synthetic fixtures with controlled overlapping numeric IDs across booking and customer service request tables.
- Test retries, concurrency, transaction rollback, lost acknowledgement, mismatched source/calculation, route guard rejection and all quote lifecycle regressions.
- Capture before/after row counts and exact receipt IDs for every test.
- Clean up fixtures only through a separately reviewed safe test-cleanup procedure.

**Exit:** all required tests pass with auditable evidence.

### P0-B2g.6 — Release readiness
- Verify legal publication and customer-consent gates separately.
- Verify active market, route, locations, approved rate card and tax treatment separately.
- Verify partner opportunity creation, partner response and customer quote delivery separately.
- Verify operational notifications and audit evidence separately.
- Obtain explicit approval for merge, deployment and any production migration.

**Exit:** end-to-end customer quote journey proven in controlled staging; production remains disabled until separately approved.

## 5. Mandatory acceptance matrix

| ID | Scenario | Expected result |
|---|---|---|
| UG-01 | Customer-service run created | Only typed customer-service FK is populated |
| UG-02 | Legacy booking run created | Only typed booking FK is populated |
| UG-03 | Both FKs null or both populated | Database rejects row |
| UG-04 | Equal numeric IDs in two source tables | No cross-source interpretation |
| UG-05 | Legacy booking run passed to customer finalizer | Rejected with no writes |
| UG-06 | First valid finalization | One receipt and one canonical result graph |
| UG-07 | Same-run immediate retry | Same IDs and validity; no row-count changes |
| UG-08 | Two concurrent same-run calls | One committed finalization |
| UG-09 | Two different runs allocate same quote | Safe serialized version allocation |
| UG-10 | Lost acknowledgement after commit | Retry returns committed receipt |
| UG-11 | Fault after each write step | Whole transaction rolls back |
| UG-12 | Wrong customer/request/calculation linkage | Fails closed |
| UG-13 | Existing accepted/rejected/expired quote | No invalid state regression |
| UG-14 | Inactive route/corridor | Existing market guards reject shipment creation |
| UG-15 | Partner award and customer accept/reject | Existing behavior remains correct |
| UG-16 | Legacy booking quote creation | No regression or duplicate result |
| UG-17 | Existing ambiguous historical rows | Quarantined for review; never guessed |
| UG-18 | Unauthorized caller | Cannot execute internal finalizer |

## 6. Non-goals and safety boundaries

This plan does not:
- activate countries, markets, routes, partners or rate cards;
- publish customer onboarding or final legal terms;
- issue customer-facing prices or booking confirmations;
- send partner/customer notifications;
- enable payments, collections, refunds, settlements or payouts;
- deploy Edge Functions, schedule workers, merge PRs or change production.

Staging currently had zero rows in the core quote/request tables at the time of the preceding audits. That is useful for a clean test baseline, but it is not production evidence. Production schema/data compatibility remains unverified.

Supabase CLI was unavailable in the prior execution environment. Any future migration must be generated and validated using the official Supabase CLI process; do not treat a hand-authored migration as ready to apply.

## 7. Related audit records

- P0-B2b queue contract review: generic workflow leases are for workflow/action executions, not quote orchestration.
- P0-B2d pricing idempotency contract: pricing calculation has a row-lock/completed-state replay guard, but no durable orchestration FK.
- P0-B2e finalization idempotency audit: finalizer appends children on retry and uses a one-hour shipment heuristic.
- P0-B2f request/shipment/quote lineage audit: shared orchestration source ID is polymorphic and untyped.

**Conclusion:** The safe next engineering action is the production read-only compatibility inventory, not a database migration or a narrow finalizer patch.