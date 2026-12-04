# P0-B — Customer quote → partner quotation → customer notification readiness

**Audit date:** 2026-12-04  
**Environment:** Supabase staging project `qrpcivhdxobiaofppbkl` (read-only inspection)  
**Scope:** Quote request authorization, pricing prerequisites, partner quote path, quote presentment, notification outbox and delivery worker.  
**Change status:** Documentation only. No staging or production data writes, migrations, deployments, provider calls, or customer/partner communications.

## Executive conclusion

P0-B is **not operationally ready**. The database contains a substantial quote and notification foundation, but the current staging environment has no live commercial route/pricing prerequisites, no quote records or orchestration runs, no notification outbox or deliveries, and no scheduled quote/email processing job. The customer quote-request RPC and internal quote processing RPCs are not executable by the authenticated role. No end-to-end customer-to-partner-to-customer quote journey has been demonstrated.

Do not enable public quote requests or represent a quote as automatically priced, partner-sourced, delivered or booked until the release gates below pass.

## Verified staging findings

### 1. Quote request authorization and orchestration

- `public.krim_request_quote_for_service_request(bigint)` requires `auth.uid()`, a verified customer identity link, an active customer workspace, a request owned by the resolved customer profile, status `qualified` or `matching`, and a qualified linked qualification case.
- The RPC creates a queued `krim_quote_orchestration_runs` row and changes the service request to `matching`, with an audit event.
- Live ACL inspection shows this RPC is executable by `service_role` but **not** by `authenticated` or `anon`. A normal browser customer cannot call it directly using the current grants. Do not solve this by granting broad direct execution; expose a JWT-verified backend boundary that re-checks identity and membership.
- The service request RLS policy is scoped through `krim_customer_acquisition_profiles` and organization access. The quote request RPC resolves identity through `krim_customer_identity_links` and `krim_customer_workspace_profiles`. The relationship between these models needs explicit integration testing; do not assume they represent the same profile/workspace record.
- The request RPC writes an orchestration run, but no quote-specific scheduled worker was found in the staging cron jobs. The only active cron jobs inspected were capacity-hold expiry and generic workflow runtime processing. No quote orchestration rows exist in staging.
- The pricing function expects active origin/destination locations and market mappings, both markets to pass activation gates, active market settings, and a currently effective rate card with commercial evidence, commercial approval and a supported tax-treatment value.
- The current quote-request input snapshot does not include a `service_tier` field, while pricing reads it from that snapshot. This is not necessarily fatal because the rate-card lookup permits a null tier, but tier selection is not carried through the request snapshot and needs an explicit product decision.
- The finalization function only accepts a completed pricing run and creates/finds a shipment and quote artifacts. It is service-role-only. No quote orchestration worker was observed to call the pricing and finalization functions in sequence.

### 2. Commercial route and pricing prerequisites

Read-only staging counts at audit time:

| Prerequisite / record | Count |
|---|---:|
| Active markets | 0 |
| Active locations | 0 |
| Active pricing rate cards | 0 |
| Pricing calculation runs | 0 |
| Customer service requests | 0 |
| Customer quotes | 0 |
| Partner quotes | 0 |
| Quote orchestration runs | 0 |

The pricing engine deliberately returns `awaiting_market_activation` when active route/market controls are missing, and `awaiting_rate` when no commercially approved effective rate card exists. This is a protective gate, not a defect to bypass. KRIM must configure and approve a small, evidence-backed pilot route and its pricing/tax treatment before quote automation can produce a valid customer price.

### 3. Partner quotation and matching

- `krim_submit_partner_quote` is executable by authenticated users and service role. Its backend checks partner eligibility, opportunity state, currency and quote amount according to the inspected function contract.
- Partner quote read policy allows access to the partner organization and the customer organization associated with the opportunity.
- The staging environment has zero partner quotes and no customer quotes/opportunities evidenced in this audit. Therefore the path has not been operationally demonstrated.
- The broader architecture includes partner opportunities and matching, but no verified end-to-end connection from customer quote orchestration to partner opportunity creation, invitation/notification, response collection and customer quote assembly was demonstrated.
- Customer-facing partner quote preparation and award functions exist, but execution grants vary by function; verify each browser-to-backend boundary before exposing it.

### 4. Customer notifications and email delivery

- The notification outbox and delivery tables exist with status constraints, retry fields, delivery provider metadata and organization-scoped read policies.
- Outbox and delivery tables have authenticated SELECT policies only in the inspected policy set; no authenticated INSERT policy was present. This is consistent with a backend-owned queue, but requires a verified event producer.
- The database has service-role-only claim and completion RPCs. The claim routine leases one email item using row locking, tracks attempts, and moves exhausted work to dead letter. Completion checks worker identity/lease and records sent or retry state.
- Staging counts: outbox rows 0; delivery rows 0. No quote notification event has been observed.
- A deployed `krim-resend-email-worker` Edge Function exists and is ACTIVE with JWT verification disabled. This is not proof that it is securely invoked, configured with provider credentials, scheduled, or successfully delivers quote notifications. Its source/configuration and invocation controls require separate review before use.
- Cron inspection found only capacity-hold expiry and generic workflow runtime schedules. No dedicated email-delivery or quote-orchestration cron job was present.
- Existing in-app notification trigger logic handles shipment and assignment events; no quote-specific trigger on `krim_quotes` or `krim_partner_quotes` was found in the inspected trigger list. A legacy `notify_customer_quote_status` trigger exists on `shipment_requests`, a separate legacy table, and should not be treated as evidence that current KRIM quote records notify customers.
- Notification preferences exist, but recipient resolution, transactional-vs-marketing classification, channel eligibility, deduplication keys and failure visibility must be tested together.

## Required implementation sequence

### P0-B1 — Customer request boundary
1. Provide an authenticated Edge Function for customer quote requests.
2. Verify the bearer token server-side with Supabase Auth; derive user ID only from verified token.
3. Verify active customer identity, organization membership, request ownership, qualification state and required MFA/assurance policy where applicable.
4. Call the service-role-only request orchestration RPC server-side. Never expose the service-role key to the browser.
5. Make retries idempotent under concurrent duplicate requests and return a stable request/run reference.

### P0-B2 — Quote orchestration worker
1. Define explicit state transitions, lease/claim semantics and idempotency for queued/running/completed/failed runs.
2. Worker must run pricing only after active route, country/market controls and approved effective commercial rate card exist.
3. Preserve input, selected rate card, tax treatment, calculation snapshot, run outcome and audit evidence.
4. Finalize quote only after a valid completed calculation; do not silently convert `awaiting_market_activation` or `awaiting_rate` into a quote.
5. Decide and preserve service tier, weight units, currency, requested date, special cargo and multimodal requirements in the request snapshot.

### P0-B3 — Partner sourcing and quote aggregation
1. Create partner opportunities only for verified, compliant, capability- and route-eligible partners.
2. Ensure customer request → shipment/opportunity linkage is deterministic and auditable.
3. Deliver partner invitations through a transactional notification path; track invitation, response, expiry and decline.
4. Validate currency conversion only with an approved FX source and preserve the rate/time snapshot; never aggregate unlike currencies as if equal.
5. Build customer quote versions from eligible partner responses and approved commercial rules. Preserve the contracting provider and exclusions.

### P0-B4 — Customer notification outbox
1. Add a transactionally consistent quote event producer for quote-created, quote-ready, partner-response/exception and quote-expired events.
2. Use deterministic idempotency keys and resolve only authorized active recipient users.
3. Respect notification preferences and channel eligibility without suppressing legally/operationally required transactional notices.
4. Add in-app notification creation and email outbox delivery with clear separation of queued, sent, delivered and failed states.
5. Configure and test provider credentials, verified invocation, retries, dead-letter handling, alerting and operator replay.
6. Verify that email addresses come from verified Auth identities and that templates do not disclose another organization's or customer's data.

## Staging acceptance tests

Use synthetic accounts and an approved isolated staging route only. Capture request IDs, orchestration run IDs, quote IDs, event IDs, outbox IDs, delivery IDs, provider message IDs and audit events.

| ID | Test | Pass condition |
|---|---|---|
| B01 | Unauthenticated quote request | Rejected; no records created. |
| B02 | Customer A submits Customer B request ID | Rejected; no records created. |
| B03 | Unverified/inactive customer identity | Rejected; no records created. |
| B04 | Unqualified request | Rejected; no orchestration run created. |
| B05 | Duplicate concurrent request | One logical active run; stable idempotent response. |
| B06 | No active market/location | Explicit awaiting-market state; no quote presented. |
| B07 | No approved effective rate card | Explicit awaiting-rate state; no fabricated price. |
| B08 | Approved pilot route and rate | One auditable pricing calculation with correct currency and tax treatment. |
| B09 | Pricing worker retry | No duplicate quote, calculation or financial side effect. |
| B10 | Ineligible partner attempts bid | Rejected server-side. |
| B11 | Eligible partner submits quote | Correct opportunity/partner linkage and audit event. |
| B12 | Customer attempts to read another organization's quote | RLS denies access. |
| B13 | Quote becomes customer-visible | Correct quote version, provider and validity appear to correct customer only. |
| B14 | Quote-ready event emitted | Exactly one idempotent outbox event for intended recipients. |
| B15 | Email worker success | Provider message ID and sent state recorded; delivery result accurately represented. |
| B16 | Provider failure and retry | Retry schedule and attempt evidence recorded; no duplicate customer-facing message. |
| B17 | Retry exhaustion | Dead-letter state and operator alert/evidence created. |
| B18 | Notification preference/channel restriction | Preference respected; required transactional notices follow approved policy. |
| B19 | Cross-organization recipient tampering | No unauthorized email/in-app delivery. |
| B20 | Full customer → partner → customer journey | Complete auditable path with no booking or payment implied until separate acceptance/contract steps pass. |

## Release gates / stop conditions

- No public customer quote launch until the authenticated request boundary and quote worker are deployed and integration-tested in staging.
- No automated customer price until an approved route, live locations, commercially evidenced rate card, currency handling and tax treatment are verified.
- No partner invitation or quote aggregation until partner eligibility, coverage, compliance and response lifecycle are tested.
- No claim of email delivery until the worker's source, secrets, invocation schedule, provider response and retry path are verified.
- No payment, settlement, booking confirmation or freight-fund collection is part of this P0-B scope. Keep those capabilities disabled pending separate legal, finance and operational release gates.
- Production remains untouched. Do not merge, deploy or activate markets/rate cards as part of this audit.

## Evidence limitations

This audit used read-only staging catalog, ACL, RLS, function-definition, trigger, cron and row-count queries. It did not create synthetic records, invoke RPCs, send email, inspect provider secrets, inspect Supabase Auth dashboard settings, or perform browser tests. Function existence and database design are not proof of runtime correctness.
