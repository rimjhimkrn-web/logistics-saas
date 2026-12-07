# P0-B2f — Customer request → orchestration → shipment → quote lineage audit

**Date:** 2026-12-04  
**Environment:** KRIM Logistics Staging (`qrpcivhdxobiaofppbkl`, ap-south-1)  
**Scope:** Read-only inspection of customer service requests, legacy booking requests, orchestration creation, pricing, finalization, shipment/quote links and relevant constraints.  
**Status:** Documentation/design only. No DDL, data writes, migrations, deployments, schedules, or production changes.

## Executive summary

The current customer quote path has a **lineage integrity gap**: `krim_quote_orchestration_runs.booking_request_id` is being used to store two different kinds of IDs by two different workflows, but the column has no foreign key or discriminator to say which table owns the ID.

- The current customer-service quote path, `krim_request_quote_for_service_request(bigint)`, stores a `krim_customer_service_requests.id` in `booking_request_id`.
- The legacy booking workflow, `krim_internal.start_quote_orchestration(bigint, uuid, text)`, stores a `krim_booking_requests.id` in that same column.
- The finalizer `krim_internal_finalize_quote_from_orchestration(bigint)` always interprets the value as a `krim_customer_service_requests.id`.

This is not merely a naming issue. Without a typed relationship, an ID collision across the two tables can make a legacy booking run point at an unrelated customer service request. Even where IDs happen not to collide, the data model cannot enforce the correct parent, prevent orphaned runs, or safely join the right request type.

The current service-request workflow also fails to persist direct shipment/quote links back to the source request: `krim_customer_service_requests` has no `shipment_id` or `quote_id` columns. The finalizer stores these IDs only in orchestration JSON, and does not populate the orchestration row's existing `quote_id` column. The shipment-to-quote link exists through `krim_quotes.shipment_id`, but the source customer request cannot navigate that relationship relationally.

## Verified live staging facts

### 1. Current customer service request workflow

`public.krim_request_quote_for_service_request(p_request_id bigint)`:

- Requires an authenticated user and verified customer identity/workspace.
- Locks the customer service request row and checks it belongs to the caller's customer profile.
- Requires request status `qualified` or `matching` and a linked qualification case with `qualified` status.
- Looks for an existing queued/running/completed orchestration run using `r.booking_request_id = p_request_id`.
- Otherwise inserts an orchestration run with `booking_request_id = p_request_id` and stores the service request ID in `input_snapshot.request_id`.
- Stores customer profile, customer organization, request type, route, transport mode, weight and service date in `input_snapshot`.
- Moves the customer service request to `matching` and records an audit event.
- Returns the orchestration run ID.

### 2. Legacy booking request workflow

`krim_internal.start_quote_orchestration(p_booking_request_id bigint, p_requested_by uuid, p_idempotency_key text)`:

- Looks up existing runs using `booking_request_id = p_booking_request_id` plus `input_snapshot.idempotency_key`.
- Reads `quote_id` from `public.krim_booking_requests`.
- Inserts an orchestration run with that booking request ID in the same `booking_request_id` column.
- Stores the idempotency key in `input_snapshot`.

The legacy `krim_internal.create_quote_from_booking(...)` path separately locks `krim_booking_requests`, creates/reuses a shipment, creates/reuses a quote and version 1, and writes `shipment_id` and `quote_id` back to the booking request. This is a separate relationship model from the current customer service request path.

### 3. Shared orchestration table

- `krim_quote_orchestration_runs.booking_request_id` is nullable bigint.
- `krim_quote_orchestration_runs.quote_id` is nullable bigint.
- `booking_request_id` has no observed FK to either `krim_booking_requests` or `krim_customer_service_requests`.
- No request-type discriminator column was observed on the orchestration row.
- The table's unique constraint is on `run_number`; no unique constraint enforces one active run per source request.
- The current service-request creation function checks for an existing active run while holding the source request row lock, but the shared table itself cannot enforce the correct source identity.

### 4. Source request and shipment/quote relationships

- `krim_customer_service_requests` has a bigint primary key and links to customer profile, qualification case, origin location and destination location. It has no `shipment_id` or `quote_id` columns.
- `krim_booking_requests` has bigint primary key, `quote_id` and `shipment_id` columns, plus an idempotency key.
- `krim_shipments.booking_request_id` is UUID, not bigint. It is therefore not a compatible direct FK for either bigint request ID.
- `krim_quotes.shipment_id` is a required FK to `krim_shipments.id`.
- `krim_quote_versions.pricing_calculation_run_id` is nullable and records the calculation used for the version.
- `krim_pricing_calculation_runs` has nullable `shipment_id` and `quote_id`, but no orchestration run ID.
- The finalizer writes `quote_id`, `shipment_id` and `quote_version_id` into `krim_quote_orchestration_runs.result_summary` JSON only; it does not update the relational `krim_quote_orchestration_runs.quote_id` field.
- It marks the customer service request `quoted`, but cannot persist a direct quote/shipment relationship on that source table.

### 5. Finalizer interpretation and resulting risk

`public.krim_internal_finalize_quote_from_orchestration(p_orchestration_run_id bigint)`:

- Reads the run's `booking_request_id` and queries `krim_customer_service_requests.id` with that value.
- It does not verify a source-type discriminator because none exists.
- It does not verify a typed FK from the orchestration run to that service request.
- It reads the pricing calculation ID from `result_summary` but does not establish a relational FK from calculation to orchestration run.
- It selects a draft shipment by organization + route + one-hour creation window, rather than a stable request/run relation.
- It records the shipment/quote/version IDs in JSON and changes the service request status to `quoted`.

A legacy booking orchestration run could therefore be misinterpreted as a customer service request if its numeric ID happens to match an existing service request ID. If no matching service request exists, the finalizer's later use of the empty request record may fail or produce invalid behavior; no explicit typed-source rejection is present.

### 6. Staging data counts

At inspection, the following tables were empty: customer service requests, booking requests, orchestration runs, shipments, quotes, quote versions, quote items, quote events and pricing calculation runs. The audit therefore could not test real row collisions, backfill compatibility or behavior against historical records. Production was not queried or changed.

## Root causes

1. **Polymorphic untyped foreign key:** one bigint column represents IDs from two distinct source tables.
2. **Missing source discriminator:** no field tells downstream functions which request table to query.
3. **No relational request-to-shipment/quote path** for the current customer service request workflow.
4. **JSON-only orchestration result links:** useful as response metadata but insufficient as the sole durable relational relationship.
5. **No relational calculation-to-orchestration FK:** calculation identity is carried in JSON.
6. **Shipment association by time-window heuristic:** a shipment cannot be deterministically attributed to a specific request/run.
7. **Two overlapping quote architectures:** legacy booking quote creation and current service-request quote orchestration use different source records and linkage conventions.

## Recommended remediation sequence

Do not add a nullable `source_type` column and continue using the same polymorphic ID without a stronger integrity design. Prefer one of these explicit models after compatibility review:

### Preferred: typed source relations

- Keep the legacy booking path on a dedicated `booking_request_id` FK to `krim_booking_requests`.
- Add a separate `customer_service_request_id` FK to `krim_customer_service_requests` for the current service-request path.
- Add a CHECK requiring exactly one source FK to be populated.
- Add suitable partial unique indexes for the intended active-run policy per source request.
- Update both orchestration creation functions to populate only their typed FK.
- Update the finalizer to require `customer_service_request_id` and reject legacy booking runs explicitly.
- Inventory existing rows and migrations before adding constraints; backfill only when the originating request can be proven. Ambiguous rows must be quarantined for review, not guessed.

### Stable downstream links

- Establish durable request/run-to-shipment mapping. A dedicated relationship/receipt table keyed uniquely by orchestration run is safer than reusing `krim_shipments.booking_request_id`, which is UUID and not type-compatible.
- Store canonical `shipment_id`, `quote_id`, `quote_version_id` and `pricing_calculation_run_id` with real FKs and a unique orchestration-run key.
- Consider adding direct nullable `shipment_id` and `quote_id` to customer service requests only if the domain permits one canonical current quote/shipment per request. If multiple quote revisions or shipments are valid, use a history/relationship table instead.
- Populate `krim_quote_orchestration_runs.quote_id` consistently, or formally deprecate it after consumers are inventoried.
- Add calculation-to-orchestration linkage with uniqueness only after all calculation writers and historical rows are inventoried.
- Remove the one-hour shipment lookup and make shipment resolution use the durable relationship.

### Migration and rollout order

1. Read-only inspect production schema, migrations and data counts; compare drift against staging.
2. Inventory every writer, reader, RPC, Edge Function and frontend query using `booking_request_id`, `quote_id`, `shipment_id` and orchestration JSON result fields.
3. Classify every existing orchestration row by source. Do not infer source from numeric ID alone.
4. Prepare an additive migration with nullable typed FKs, validation checks and indexes; design a reversible deployment and backfill report.
5. Deploy compatible readers before switching writers; then migrate verified rows and enforce constraints.
6. Update finalization idempotency receipt and shipment mapping in the same reviewed transaction.
7. Run staging synthetic tests, including deliberately overlapping numeric IDs across the two request tables.
8. Only after explicit approval and successful evidence review consider staging schema changes. Production remains separately gated.

## Required acceptance tests

- LN-01: Customer service request creates an orchestration run with only `customer_service_request_id` populated.
- LN-02: Legacy booking orchestration creates a run with only `booking_request_id` populated.
- LN-03: Database rejects both source FKs being null and both being populated.
- LN-04: A legacy booking ID numerically equal to an existing customer service request ID cannot be interpreted as the customer service request.
- LN-05: Finalizer accepts only a run with a verified customer service request source.
- LN-06: Finalizer rejects a legacy booking run with a clear source-type error and no writes.
- LN-07: Source request, orchestration run, shipment, quote, quote version and pricing calculation have consistent FK relationships.
- LN-08: Repeated customer quote request returns the same active run for the same source request.
- LN-09: Concurrent requests cannot create multiple active orchestration runs for the same source request.
- LN-10: Separate customer requests on the same route never share a shipment by time-window coincidence.
- LN-11: Retry of finalization returns the same canonical shipment/quote/version/calculation IDs and does not append events/items.
- LN-12: Existing booking-request quote creation and customer acceptance/partner-award flows remain compatible.
- LN-13: Historical ambiguous runs are reported and quarantined rather than automatically backfilled.
- LN-14: All internal functions retain intended SECURITY DEFINER, fixed search_path and least-privilege EXECUTE grants.

## Safety and release gates

- Documentation only; no SQL writes, DDL, migration application, staging fixtures, deployment, schedule, email, production change or merge.
- Supabase CLI is not available in this execution environment. Any future migration must be generated and validated with the proper Supabase CLI workflow.
- No live customer onboarding, quote issuance, booking, payment or route activation should be enabled based on this audit.
- PR #302 remains the preceding quote-finalization idempotency audit; this PR adds the source-identity and lineage findings required before implementing it.


## Follow-up: quote workflow runtime readiness — 2026-12-07

A separate read-only inspection of the current Staging runtime shows that the generic workflow processor exists, but it is not a configured customer quote processor.

### Runtime facts

- The active pg_cron job `krim-workflow-runtime-staging` runs every minute and invokes `public.krim_internal_process_workflow_runtime_batch('krim-db-cron', 25, 50, 25)`.
- Recent executions inspected for this job succeeded. This proves the generic batch function is being invoked successfully; it does not prove that quote work is being processed.
- No quote-specific cron job was found.
- No quote-named workflow was found in the live workflow catalogue.
- No quote orchestration runs or pricing calculation runs existed at inspection.
- The internal pricing, partner-quote aggregation, customer-quote preparation and quote-finalization functions are backend-only (service_role EXECUTE; anon/authenticated denied).
- The generic action executor has explicit handlers for `record_workflow_checkpoint`, `create_exception_case` and `evaluate_delay_risk`. It explicitly rejects notification preparation actions because no verified notification enqueue handler exists. No quote-pricing, partner-solicitation, partner-response aggregation or customer-quote publication action handler was found.

### Implication

Do not create a second cron worker or bypass the generic runtime. The correct future design is to register a narrowly scoped quote workflow on the existing event/dispatch/action framework, after the request-lineage defect in this audit is resolved. Each quote action must have a typed, source-verified orchestration relationship and must be idempotent under retries and concurrent claims.

### Required implementation order

1. Resolve the polymorphic `booking_request_id` source ambiguity with typed source FKs and a safe legacy compatibility plan.
2. Replace heuristic shipment association with a durable run-to-shipment relationship.
3. Make quote finalization idempotent and persist canonical relational quote, shipment, version and calculation links.
4. Add a dedicated quote workflow definition and event trigger using the existing runtime.
5. Add a supported pricing action that calls the existing pricing calculator only after market and commercial-evidence gates pass.
6. Add partner solicitation/response actions only after partner eligibility, recipient consent and a verified delivery channel are established.
7. Add customer quote preparation/presentation only after provider or approved rate evidence is complete.
8. Keep booking acceptance, dispatch, settlement and payment outside this workflow until their independent controls are verified.

### Additional acceptance tests

- RT-01: Generic cron execution does not create quote records when no quote workflow/event exists.
- RT-02: A customer quote event creates exactly one typed-source workflow dispatch/run.
- RT-03: Duplicate event delivery and concurrent worker claims create no duplicate pricing calculation or quote.
- RT-04: Unsupported quote action types fail closed and are dead-lettered with a clear error.
- RT-05: Pricing waits when either market gate or commercial rate evidence is missing.
- RT-06: No partner solicitation occurs without a verified eligible partner and approved communication recipient/channel.
- RT-07: No customer-facing quote is marked ready until the canonical quote, version, calculation, currency and tax treatment are relationally linked.
- RT-08: No workflow action confirms a booking, dispatch, payment or provider acceptance.

### Safety

This follow-up is a read-only Staging source/runtime audit. No workflow definitions, events, cron schedules, database records, migrations, Edge Functions, deployments or production resources were changed. This PR remains documentation/design only.


## Production read-only compatibility inventory — 2026-12-07

A read-only production schema/data inventory was performed after the Staging design audit. No production writes, migrations, deployments, or settings changes were made.

### Production schema compatibility

Production has the same core untyped lineage shape observed in Staging:

- `krim_quote_orchestration_runs.booking_request_id` remains a nullable bigint with no FK to either request table and no source discriminator.
- `krim_quote_orchestration_runs.quote_id` remains nullable; its only unique constraint is the run number (plus primary key).
- `krim_customer_service_requests` has no direct shipment_id or quote_id columns.
- `krim_booking_requests` has quote_id and shipment_id columns.
- The service-request, booking-request and orchestration tables have RLS enabled (not forced).
- Production's three inspected quote-related SECURITY DEFINER functions have function-level search_path settings of `public, auth` or `public, pg_catalog`, unlike the later Staging hardening observed for the customer service request/finalizer path. Production hardening must be handled as a separately reviewed release; do not assume Staging fixes are present in Production.

### Production data that must be preserved

Production is not an empty fixture environment. Read-only aggregate counts at inspection:

- 18 shipments: 6 confirmed, 8 draft, 3 quoted, 1 closed.
- 7 quotes: 6 accepted, 1 sent; all 7 reference an existing shipment (zero quote-to-shipment orphans).
- 0 booking requests.
- 0 customer service requests.
- 0 quote orchestration runs.
- 0 pricing calculation runs.
- 0 quote versions.

These existing quote/shipment records make it unsafe to apply a broad rewrite, reset, truncate, or inferred backfill. The 7 existing quote rows are linked to shipments, but this audit did not inspect or alter customer/partner personal or commercial details.

### Production migration ledger

Production contains the established tariff/partner/customer quote lifecycle migrations through 2026-11-15, including approved-rate, market activation, partner capacity, partner assignment, customer display and quote-acceptance controls. It does not show the later Staging-only customer service request quote-intake/typed-lineage remediation as an applied migration. Confirm exact migration parity against repository migration files and the Staging ledger before proposing any release.

### Updated rollout requirements

1. Preserve all 18 shipments and 7 quotes. Do not infer that no quote history exists merely because orchestration/request tables are empty.
2. Compare production and staging migration ledgers and function definitions; identify every environment-specific hardening delta.
3. Verify whether the existing 7 quotes have corresponding quote-version, pricing snapshot and partner-award lineage before any schema change; current aggregate inspection did not establish these links.
4. Design typed request references additively, without altering existing quote/shipment records.
5. Keep ambiguous historical records untouched; no backfill based on numeric ID coincidence or time-window shipment matching.
6. Treat Production function search_path hardening as a separate security release gate.
7. Require explicit production release authorization after staging tests and review. This audit authorizes no production changes.

### Evidence limitation

This is a schema and aggregate-count inventory, not a full data-lineage proof. No row-level customer, partner, quote amount, address, contact, or shipment data was selected. Existing quote-to-shipment referential integrity was checked only as aggregate FK relationship health.


### Additional Production quote/shipment evidence

A further aggregate-only read-only check established:

- All 7 existing quotes have a non-null `pricing_snapshot` and a shipment link.
- None of the 7 quotes has a `partner_quote_id` link.
- The 6 accepted quotes are linked to confirmed shipments.
- The 1 sent quote is linked to a shipment in `quoted` status.
- Production still has zero quote-version rows and zero pricing-calculation-run rows.

This indicates that existing production quotes carry pricing snapshots but are not represented in the newer quote-version/pricing-calculation-run lineage tables. Do not label these records invalid based on that fact alone; they may belong to an older quote lifecycle. Preserve their current state and require a separately reviewed historical compatibility/mapping plan before adding constraints or attempting any backfill.


## P0-B2C — additive typed quote-lineage design proposal (2026-12-07)

This is a design specification only. It is based on read-only inspection of Staging and Production function definitions, columns, constraints, and aggregate data. No schema or application changes are included in this PR.

### 1. Root defect confirmed in current Staging function definitions

The current customer request entry point writes a customer service request ID into `krim_quote_orchestration_runs.booking_request_id bigint`. The legacy `krim_internal.start_quote_orchestration(bigint,uuid,text)` writes a booking-request row ID into the same field. The finalizer then unconditionally interprets that field as a `krim_customer_service_requests.id`.

This is a real source-type ambiguity, not merely a naming concern. The finalizer also selects a draft shipment by matching customer organization, route and a one-hour creation window, rather than using a durable run/request-to-shipment FK. Under concurrent requests on the same route, that heuristic can associate a quote with the wrong shipment.

The finalizer inserts a quote version, quote item and quote event on every invocation; the inspected body has no explicit finalized-result short-circuit. A retry/idempotency design must prevent duplicate versions/items/events and must not append a new version to an already accepted customer quote.

### 2. Additive schema proposal — do not apply yet

Retain the existing `booking_request_id bigint` as a legacy compatibility field during transition. Do not change its meaning in place and do not use it as the authoritative source reference for new runs.

Add to `krim_quote_orchestration_runs`:

- `source_type text` constrained to `customer_service_request` or `booking_request`.
- `customer_service_request_id bigint` nullable FK to `krim_customer_service_requests(id)`.
- `booking_request_record_id bigint` nullable FK to `krim_booking_requests(id)`.
- `shipment_id bigint` nullable FK to `krim_shipments(id)`.
- `pricing_calculation_run_id bigint` nullable FK to `krim_pricing_calculation_runs(id)`.
- `quote_version_id bigint` nullable FK to `krim_quote_versions(id)`.
- `idempotency_key text` nullable for legacy rows; required for all new run creation paths.

Keep the existing `quote_id` column and add/verify its FK to `krim_quotes(id)` after checking current constraint state. For new runs, enforce exactly one source FK consistent with `source_type`; for legacy rows, allow all new source fields to remain null. Enforce this with a CHECK constraint that explicitly permits the legacy all-null shape and rejects dual-source rows.

Add partial unique indexes for new idempotency keys, separately scoped to each source type:
- `(customer_service_request_id, idempotency_key)` where source_type is customer_service_request and both fields are non-null.
- `(booking_request_record_id, idempotency_key)` where source_type is booking_request and both fields are non-null.

Before implementation, confirm whether multiple distinct quote runs per source are a supported business requirement. If yes, idempotency must be scoped to a user-supplied request key, not made unique per source alone.

### 3. Durable run-to-shipment and finalization rules

- For customer-service requests, use the request's existing `shipment_id` when present and verify that shipment belongs to the same customer organization and matches the request's route and cargo snapshot.
- If no shipment is linked, create one inside the same transaction under a per-request advisory lock, then persist the resulting ID to both the request's `shipment_id` and orchestration run's `shipment_id`. Never search by organization/route/time window.
- For legacy booking requests, resolve the shipment only through the explicit `krim_booking_requests.shipment_id` or its validated relationship; never cast or compare numeric IDs from the polymorphic legacy field to a different table.
- A finalization operation must lock the orchestration row and be idempotent: if the run already has a completed `quote_id`, `quote_version_id`, `shipment_id` and `pricing_calculation_run_id`, return those exact identifiers without inserting another version, item, event or audit event.
- Use a unique per-run finalization key or an equivalent database uniqueness constraint to guard retries and concurrent invocations.
- Do not modify or reuse an accepted quote to represent a new request. A new commercial offer must have a new quote identity or a documented revision flow that preserves prior accepted terms.
- Before marking a quote customer-presentable, verify pricing calculation success, approved rate evidence, currency, tax treatment, valid-until and complete relational links.

### 4. Migration and compatibility sequence

1. Inspect all existing constraints, grants, RLS policies, triggers and all call sites for both orchestration entry points.
2. Add nullable typed columns and FKs as NOT VALID where supported, validate against existing rows, and add source consistency checks that preserve legacy null-typed rows.
3. Update both entry points to populate typed source fields and idempotency keys. Keep legacy writes disabled for new code paths.
4. Replace finalizer source resolution and shipment time-window heuristic with typed source and direct FK relationships.
5. Add idempotent finalization guards and verify quote-version/item/event behavior.
6. Add a compatibility monitor query that reports legacy untyped runs and inconsistent typed links; do not auto-backfill ambiguous historical runs.
7. Only after Staging acceptance tests and parity review, prepare a separate Production release. Existing 7 Production quotes and 18 shipments are protected and are not to be backfilled by inference.

### 5. Required tests before a Staging implementation can be accepted

- TL-01: customer-service-request source populates only its typed FK; booking source populates only its typed FK.
- TL-02: invalid source type, missing source FK and dual source FKs are rejected for new runs.
- TL-03: same source + same idempotency key returns the same run under retries and concurrent requests.
- TL-04: same source + different idempotency keys creates distinct runs only if product policy explicitly permits re-quoting.
- TL-05: customer request A cannot bind to request B's shipment even when org, route and creation time match.
- TL-06: a pre-linked request shipment is reused only after org/route/ownership verification.
- TL-07: two concurrent requests on the same route each receive their own shipment linkage.
- TL-08: finalizer retry creates no duplicate quote version, item, quote event or audit event.
- TL-09: finalizer cannot mutate/reuse an accepted quote for a different request.
- TL-10: legacy untyped rows remain readable and unchanged.
- TL-11: existing Production quote/shipment counts and row identities remain unchanged in migration rehearsal.
- TL-12: no quote is customer-presentable when pricing/rate/market/tax evidence is missing.
- TL-13: quote workflow dispatch and action retries remain idempotent on the existing generic runtime.

### 6. Security and release gates

- Review SECURITY DEFINER necessity; prefer SECURITY INVOKER where possible. Any remaining SECURITY DEFINER function must have a minimal fixed search_path, fully qualified references, explicit auth/ownership checks, and EXECUTE revoked from PUBLIC/anon unless intentionally public.
- Do not expose service_role or backend-only RPCs to browser clients.
- Apply RLS to any newly exposed table/column access path and use ownership-aware policies, not authentication-only policies.
- Run Supabase security advisors, migration replay, PostgreSQL behavior tests, Deno checks and static link audit.
- No customer/partner notification, external solicitation, booking, dispatch, settlement or payment is enabled by this schema design.
- No Production write is authorized by this document.
