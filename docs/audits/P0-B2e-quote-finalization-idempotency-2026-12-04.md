# P0-B2e — Quote finalization idempotency audit and design

**Date:** 2026-12-04  
**Environment:** KRIM Logistics Staging (`qrpcivhdxobiaofppbkl`, ap-south-1)  
**Scope:** Read-only inspection of the quote finalization routine, related tables, constraints, triggers, and other quote writers.  
**Status:** Audit/design only. No DDL, data writes, migrations, deployments, schedules, or production changes.

## Executive finding

The current finalizer is **not idempotent**, despite taking a row lock on the orchestration run.

`public.krim_internal_finalize_quote_from_orchestration(bigint)` locks the orchestration row with `FOR UPDATE`, but it does not check whether that run was already finalized before continuing. On every successful invocation it inserts another quote version, another transport-base quote item, another `quote.finalized` event, and another audit event. It also recomputes `valid_until` as now + 24 hours. The existing version uniqueness constraint only guarantees a different version number; it does not prevent duplicate finalizations for one orchestration run.

The row lock serializes concurrent calls for the same run; it does **not** make a retry safe. A retry after a lost acknowledgement will therefore append another version/item/event set.

The shipment lookup is also unsafe as an identity mechanism: it selects the newest draft shipment for the same customer and route created within the previous hour. That can associate separate customer requests/runs with the same shipment, and it is time-dependent. The finalizer does not set the shipment's existing `booking_request_id` field, nor does it populate the orchestration run's existing `quote_id` field.

## Verified live staging facts

### Finalizer function

- Signature: `public.krim_internal_finalize_quote_from_orchestration(p_orchestration_run_id bigint)`.
- Owner: `postgres`; SECURITY DEFINER; configured search_path is `public, auth`.
- EXECUTE ACL observed: `postgres` and `service_role`; no authenticated or anon grant observed.
- Locks `krim_quote_orchestration_runs` row with `FOR UPDATE`.
- Requires run status `completed`, then locks the related customer service request.
- Reads the pricing calculation ID from `result_summary.pricing_calculation_run_id`.
- Locates a shipment using customer organization + origin + destination + draft status + created in the last hour, newest ID first; otherwise inserts one.
- Reuses the latest active draft/sent/accepted quote for that shipment, otherwise inserts a sent quote.
- Unconditionally inserts a new `krim_quote_versions` row, `krim_quote_items` row, `krim_quote_events` row and `krim_audit_events` row.
- Updates orchestration `result_summary` with quote, shipment and version IDs, but does not test those fields on entry and does not update `krim_quote_orchestration_runs.quote_id`.
- Updates the request to `quoted`.
- Returns the newly created version ID and current validity timestamp.

### Existing table structure and constraints

- `krim_quote_orchestration_runs` has nullable `quote_id`, `booking_request_id`, `status`, `input_snapshot`, and `result_summary`. Its only unique business key found is `run_number`; there is no unique finalization key.
- `krim_shipments` has a nullable UUID `booking_request_id`, but the finalizer does not populate it. It also has a unique partial index on `(customer_organization_id, booking_request_id)` when booking_request_id is non-null. The request table ID used by this finalizer is bigint, so this UUID field is not a direct compatible link.
- `krim_quotes` has shipment/customer/amount/currency/status fields. No orchestration-run FK or unique run mapping exists.
- `krim_quote_versions` has nullable `pricing_calculation_run_id`; unique `(quote_id, version_number)` exists. No orchestration-run unique key exists.
- `krim_quote_items` has no observed uniqueness constraint tying an item to a pricing calculation or orchestration run.
- `krim_quote_events` has no observed uniqueness constraint for a finalization event per orchestration run. Update/delete/truncate are blocked by immutable-event triggers.
- `krim_pricing_calculation_runs` has nullable shipment/quote links, but no orchestration-run FK or unique link.
- The current staging tables inspected contained zero rows in each of: orchestration runs, shipments, quotes, quote versions, quote items, quote events, and pricing calculation runs. This means no legacy finalization rows were available to validate migration/backfill behavior.

### Relevant triggers and other writers

- `krim_quotes` has an AFTER INSERT quote-creation audit trigger.
- `krim_shipments` has multiple operational triggers, including corridor/market activation guards, initial-leg creation, shipment-created event, creation audit, and readiness/status controls. Creating a shipment is not a side-effect-free insert.
- Other quote-related writer paths found include:
  - `krim_internal.create_quote_from_booking(...)` — booking-request flow; creates/reuses shipment/quote/version.
  - `public.krim_award_partner_quote_for_checkout(...)` — partner award/customer quote flow; locks partner quote/opportunity/shipment and uses its own reuse checks.
  - `public.krim_customer_accept_quote(...)`, `public.krim_customer_reject_quote(...)`, `public.krim_accept_global_quote(...)` — status/acceptance transitions and event writers.
  - `public.krim_internal_prepare_customer_quote(...)` — updates quote from its latest version and emits a sent event.
  - Partner-assignment triggers and rejection/expiry routines also update quote versions/events.
- Quote events are used as operational evidence by partner-response readers; do not delete or rewrite existing event history to simulate idempotency.

## Root causes and risks

1. **No completed replay branch.** A non-empty `result_summary.quote_version_id` is ignored on retry.
2. **Append-only children on retry.** The function always adds a version, item, finalized event and audit event.
3. **Unstable shipment identity.** The one-hour route/time heuristic is not a durable relation to the request/run.
4. **No canonical run-to-quote relation.** Existing orchestration `quote_id` is not maintained; quote and shipment linkage is stored only partially in JSON result summary.
5. **Potential version-number race across different runs.** Each run locks its own orchestration row, not the shared quote row. Concurrent distinct runs reusing the same quote can calculate the same `max(version_number)+1`; the unique index then causes one transaction to fail rather than safely coordinating the work.
6. **Validity drift on replay.** Recomputing 24-hour validity changes commercial terms on every attempted finalization.
7. **No end-to-end proof.** Staging has no synthetic runs or quote records; no browser, concurrency, rollback, or lost-acknowledgement test was run.

## Recommended design before implementation

Do not patch only the function's JSON guard and assume the shipment association is solved. First establish a durable, database-enforced finalization identity.

Preferred design for review:

1. Add a dedicated finalization mapping/receipt keyed uniquely by `orchestration_run_id`, with FKs to the orchestration run, shipment, quote, quote version and pricing calculation. It should store the immutable canonical response fields (including validity timestamp) and a creation timestamp.
2. Make finalization one database transaction:
   - lock the orchestration row;
   - if a finalization receipt already exists, verify its run/calculation references and return its canonical IDs/response without inserts;
   - validate completed status and the exact pricing calculation belongs to the same customer/request context;
   - resolve or create a shipment through a stable run/request identity, not a one-hour heuristic;
   - resolve/create the quote under a quote-level lock so separate runs cannot race version allocation;
   - insert the version, item(s), immutable finalized event and audit record once;
   - insert the unique receipt and update orchestration `quote_id` + result summary;
   - mark the customer request quoted.
3. Ensure every insert and mapping update rolls back together. The unique receipt key is the final database guard against duplicate execution.
4. Preserve existing quote versions/events and partner/acceptance flows. Do not make the quote event table mutable.
5. Before adding any FK or unique index, inventory and reconcile all historical writers, duplicate mappings, nullable values, and any existing rows. The zero-row staging observation is not evidence about production.
6. Review SECURITY DEFINER ownership, fixed search_path, explicit schema qualification, EXECUTE grants and caller boundary. Keep the routine service-role-only unless a separately reviewed authorization design changes that.
7. Decide whether the shipment-to-run mapping belongs on `krim_shipments` or in the finalization receipt. Do not repurpose the UUID `booking_request_id` column for the bigint service-request ID.

A separate receipt table is the clearest option because it records the complete atomic result and gives retries a single canonical source. Exact DDL and function replacement are intentionally deferred until all writers and production compatibility are reviewed.

## Required acceptance tests

- FZ-01: First valid call creates exactly one shipment association, quote, version, item set, finalization event, audit event and receipt.
- FZ-02: Immediate retry returns identical canonical IDs and validity timestamp; row counts do not change.
- FZ-03: Two concurrent calls for the same run result in one finalization only.
- FZ-04: Two distinct runs for the same customer/request cannot accidentally share a shipment through time-window matching.
- FZ-05: Two distinct runs targeting the same quote allocate versions safely without a unique-index race.
- FZ-06: Simulated failure after each insert/update rolls back the entire transaction; retry then succeeds once.
- FZ-07: Lost acknowledgement after commit followed by retry returns the committed result without appending rows.
- FZ-08: Existing receipt with mismatched calculation/run/quote references fails closed and emits no writes.
- FZ-09: Missing, malformed, or cross-customer pricing calculation reference fails closed.
- FZ-10: A run not in completed status cannot finalize.
- FZ-11: A changed pricing calculation cannot silently alter an already finalized quote; a new commercial revision requires a new run/version policy.
- FZ-12: Shipment market/corridor triggers still reject inactive or unapproved routes.
- FZ-13: Existing partner quote award, customer acceptance/rejection, expiry and immutable-event behavior remain unchanged.
- FZ-14: Authenticated/anon cannot execute the internal finalizer; service-role caller remains constrained to verified backend flow.
- FZ-15: Audit and event records each occur once and retain correct actor, organization, request, run and calculation references.

## Release gates

- Documentation/design review only at this stage.
- No migration applied and no staging data written.
- Supabase CLI is not available in the current execution environment; any future migration must be generated and validated using the proper Supabase CLI workflow, not improvised as a production-ready migration file.
- Before implementation: inspect production schema read-only, compare migrations/schema drift, inventory all writers and consumers, review a migration/backfill plan, and obtain explicit approval for any staging writes or schema change.
- Do not enable public quote generation, customer booking, payments, partner payouts or live routes based on this audit. Pricing/market readiness and legal publication gates remain separate blockers.
