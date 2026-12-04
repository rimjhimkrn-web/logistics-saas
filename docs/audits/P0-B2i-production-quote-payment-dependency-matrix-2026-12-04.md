# P0-B2i — Production quote-to-payment dependency matrix

**Date:** 2026-12-04  
**Environment:** Production project `logistics-saas` (`ebltviniygljwwseplph`) — read-only inspection only  
**Related:** PR #305 (P0-B2h production compatibility audit), PR #304 (P0-B2g unified architecture plan)  
**Status:** Documentation only. No code, data, schema, deployment, schedule or production changes.

## Executive finding

The production quote domain is not one unified lifecycle. It contains several parallel paths:

1. Legacy booking-request quote/version/commitment/conversion.
2. Direct customer quote accept/reject functions.
3. Partner quote award and customer acceptance with verified partner assignment.
4. Global/manual and rate-card-backed tariff quote creation.
5. New customer-service-request orchestration and pricing finalization.
6. Separate payment-order/webhook and legacy payment records.

These paths have different guards, idempotency guarantees and relationship models. They must not be collapsed into one function without preserving their contracts.

A particularly important inconsistency was confirmed: `krim_customer_accept_quote` directly marks a sent customer quote accepted, while `krim_accept_global_quote` requires a matching accepted partner quote and partner assignment before confirming a shipment. Their names and intent overlap, but their business and safety semantics are not interchangeable. Every caller must be mapped before any change.

## 1. Production aggregate baseline

The following counts are aggregate-only; no individual business IDs, customer identities, amounts, addresses or webhook payloads were retrieved.

| Table | Rows |
|---|---:|
| `krim_shipments` | 18 |
| `krim_quotes` | 7 |
| `krim_quote_versions` | 0 |
| `krim_quote_items` | 0 |
| `krim_quote_events` | 0 |
| `krim_quote_orchestration_runs` | 0 |
| `krim_booking_requests` | 0 |
| `krim_customer_service_requests` | 0 |
| `krim_pricing_calculation_runs` | 0 |
| `krim_partner_opportunities` | 3 |
| `krim_partner_quotes` | 0 |
| `krim_shipment_partner_assignments` | 0 |
| `krim_commercial_commitments` | 0 |
| `krim_quote_acceptances` | 0 |
| `krim_booking_shipment_conversions` | 0 |
| `payment_orders` | 6 |
| `payments` | 4 |
| `payment_webhook_events` | 10 |
| `krim_invoices` | 0 |
| `krim_invoice_items` | 0 |
| `krim_invoice_payment_applications` | 0 |

### Payment relationship/status summary

- Payment orders: 5 `created`, 1 `paid`.
- Payment records: 2 `paid`, 2 `pending`.
- Webhook events: 6 processed, 4 unprocessed.
- Payment orders with `krim_quote_id`: 0 of 6.
- Payment records with `quote_id`: 0 of 4.
- All 6 payment orders have a shipment reference in either the legacy or KRIM shipment column; all 4 payment records have a shipment reference.

**Interpretation:** Production has payment and webhook activity, but the currently inspected payment records do not directly bind to any of the seven `krim_quotes`. Shipment association is not proof that a payment belongs to a specific quote. No payment may be attached to a quote by guessing from shipment, amount or timing.

The 4 unprocessed webhook events require a separate payment-reconciliation investigation. This audit did not inspect their payloads or claim that they are valid, failed or unsafe.

## 2. Dependency matrix

| Path | Entry / function | Main writes or transitions | Guard / idempotency | Production evidence | Risk / next action |
|---|---|---|---|---|---|
| New customer-service quote intake | `krim_request_quote_for_service_request(bigint)` | Validates verified customer identity/workspace and qualified request; creates orchestration run and sets request to matching | Authenticated customer identity; active workspace; qualified case; checks existing queued/running/completed runs by the polymorphic `booking_request_id` | 0 requests, 0 runs | Uses the shared untyped source ID. Must switch to typed source identity without changing legacy booking flow. |
| New pricing | `krim_internal_calculate_quote_pricing(bigint)` | Inserts pricing calculation and marks orchestration completed with calculation ID in JSON | Service-role backend path; locks run; completed-state retry guard | 0 calculations, 0 runs | Add durable calculation relationship after all writers are inventoried; preserve rate-card/tax/market gates. |
| New finalization | `krim_internal_finalize_quote_from_orchestration(bigint)` | Creates/chooses shipment, quote, version, item, event; updates request and orchestration result JSON | Service-role internal function; per-run row lock; no finalization receipt; one-hour draft shipment heuristic | 0 runs; 7 older quotes and 18 shipments exist | Highest-priority defect. Typed source, stable shipment association and atomic unique receipt required. |
| Legacy booking quote | `krim_internal.create_quote_from_booking(...)` | May create draft shipment; creates quote and version 1; updates booking request quote/shipment IDs; sends quote | Locks booking request; requires idempotency key, but existing quote selection is by shipment and version-1 existence | 0 booking requests; 0 versions | Preserve as distinct legacy path. Review behavior if multiple quotes per shipment or a prior quote already exists. |
| Legacy booking orchestration | `krim_internal.start_quote_orchestration(...)` | Creates quote orchestration run from booking request | Idempotency key; writes booking request ID into shared orchestration source column | 0 booking requests/runs | Must populate typed booking FK, never the customer-service FK. |
| Customer quote presentment | `krim_internal_prepare_customer_quote(bigint)` | Loads latest quote version; updates quote amount/currency/validity/status to sent; appends `quote.sent` event | Requires a version; checks amount and expiry; does not itself prove notification delivery | 0 versions/events | Separate state transition from email delivery. Preserve exact version sent to customer and add delivery evidence before calling it notified. |
| Customer accept/reject (direct) | `krim_customer_accept_quote`, `krim_customer_reject_quote` | Directly updates quote status and appends quote event | Authenticated organization access; row lock; only sent quote accepted/rejected; expiry check on accept | 7 quotes; 0 quote events | Acceptance RPC does not enforce accepted partner quote/assignment. Map callers and decide if it is legacy-only or must be restricted; do not silently change accepted historical records. |
| Global quote acceptance | `krim_accept_global_quote(bigint)` | Validates customer access and partner award; confirms shipment and finalizes partner assignment | Requires sent quote, quoted shipment, accepted partner quote and exact accepted assignment for active verified partner; idempotent accepted branch verifies assignment | 3 partner opportunities; 0 partner quotes/assignments | This is the stricter partner-verified acceptance path. Keep its invariants. |
| Partner quote award | `krim_award_partner_quote_for_checkout(...)` | Locks partner quote/opportunity/shipment, selects or creates customer quote, creates/updates version and assignment/award path | Authenticated customer org access and permissions; validates opportunity/partner quote | 0 partner quotes; 0 assignments | Must preserve partner quote identity, shipment scope, currency/amount equality and assignment linkage. |
| Rate-card quote | `krim_create_tariff_quote(...)` | Calculates from approved rate card and creates/updates a quote for shipment | Authenticated org access and quote.create; mode/service tier/weight/validity; active route/rate gates | 7 quotes; no rate-card-specific production attribution inspected | Preserve market/rate-card/tax and transport-mode guards. Inventory quote versions/items behavior and caller. |
| Global/manual quote | `krim_create_global_quote(...)` | Creates or reuses a shipment quote with supplied amount/currency/validity | Shipment row lock; validates amount/currency/validity; further body must be reviewed before changes | 7 quotes total; source breakdown not established | Treat as distinct manual/admin path; identify who may invoke and how commercial evidence is recorded. |
| Commitment acceptance | `krim_internal.accept_quote_and_commit(...)` | Creates commercial commitment, quote acceptance and commitment event; marks quote and version accepted | Requires idempotency key; locks quote/version; requires booking request for quote | 0 commitments/acceptances/booking requests/versions | Depends on versioned legacy booking model. Not a replacement for direct/global acceptance. |
| Booking conversion | `krim_internal.convert_commitment_to_shipment(...)`, `create_booking_conversion(...)` | Creates conversion record; confirms shipment; updates booking request and commitment | Idempotency key and commitment status; conversion reuse | 0 commitments/conversions | Keep as a separate post-acceptance transition; test against shipment triggers. |
| Quote payment preparation | `krim_internal_prepare_payment_for_accepted_quote(bigint)` | Creates/reuses a row in `payments` with quote and shipment references | Requires quote accepted; looks up payment by quote ID; uses quote-based idempotency key | 4 payment rows, 0 quote-linked | Function can create quote-linked payment rows, but current production rows have no quote ID. Verify ACL/caller/provider flow and avoid creating new payment records during quote migration. |
| Payment-order checkout | `payment_orders`, provider/webhook functions | Creates payment order, receives provider events and records payment status | Provider signature/webhook reconciliation and shipment linkage | 6 orders, 4 payment rows, 10 webhook events | Separate payment subsystem from `payments`. No direct quote IDs in existing rows. Investigate 4 unprocessed webhooks in a separate read-only audit. |
| Invoice/payment application | `krim_invoices`, `krim_invoice_items`, `krim_invoice_payment_applications` | Invoice and payment application lifecycle | Not exercised by current quote records | All zero | No invoice/revenue path demonstrated for these quotes. Do not claim revenue or reconciliation. |

## 3. Critical path distinctions

### A. Customer-service orchestration is not the legacy booking flow

The current customer-service function uses `krim_customer_service_requests.id` but writes it into `krim_quote_orchestration_runs.booking_request_id`. The legacy booking orchestration writes `krim_booking_requests.id` into the same column. The finalizer always reads the value as a customer-service request ID.

This is a production source-identity defect. Future work must use explicit typed source columns and reject the wrong source type.

### B. Customer acceptance functions are not equivalent

- `krim_customer_accept_quote` accepts a sent quote after customer organization access checks and appends a quote event.
- `krim_accept_global_quote` additionally requires an accepted partner quote and matching accepted partner assignment for the exact shipment and a currently verified/eligible partner.

A broad rewrite that routes both through one generic “accept” operation could weaken partner controls or break existing flows. Caller inventory and explicit product policy are required first.

### C. Quote versions are a separate commercial record

- `krim_internal_prepare_customer_quote` requires a version and presents the latest version.
- `krim_internal.accept_quote_and_commit` requires a specific quote version.
- `krim_award_partner_quote_for_checkout` has its own partner-award version behavior.
- Existing production quotes have no version rows.

Do not create synthetic versions for the seven historical quotes or assume that current quote amount equals a verifiable historical version snapshot.

### D. Payments are not currently bound to the seven quotes

The `payments` table contains nullable `quote_id`; `payment_orders` contains nullable `krim_quote_id`. Both sets of current production records have zero quote links. Their shipment references alone cannot establish which quote, if any, they represent.

Do not infer or backfill quote/payment links. Any reconciliation must use provider transaction evidence, webhook verification, order/payment IDs and controlled financial review.

## 4. Required implementation sequence

### P0-B2i.1 — Caller inventory
- Enumerate every frontend RPC invocation, Edge Function invocation, scheduled job and admin action for each function in this matrix.
- Record caller role, authentication state, AAL/MFA requirement, function EXECUTE ACL and intended business flow.
- Trace both quote acceptance RPCs to exact UI buttons/routes.
- Identify which function is used by each of the seven existing production quotes, if provable from immutable audit evidence.

**Exit:** complete caller-to-function-to-state-transition map. Unknown callers remain a blocker.

### P0-B2i.2 — Historical quote preservation
- Preserve existing quote/shipment state without backfill.
- Determine historical origin and acceptance evidence from audit records, without reading or exporting unnecessary PII.
- Verify whether any of the 7 quotes are associated with provider transactions through provider-side references; do not join on amount/time alone.
- Keep existing accepted quote and confirmed shipment IDs unchanged.

**Exit:** documented preservation invariants and evidence-based relationship map.

### P0-B2i.3 — Payment reconciliation (separate workstream)
- Inspect only the metadata needed to classify 6 payment orders, 4 payment records and 10 webhook events.
- Verify 4 unprocessed webhook events with provider-side status before any update.
- Establish whether payment orders and payments are two distinct active subsystems or legacy/current representations.
- No webhook replay, payment status change, refund, capture or settlement without explicit approval.

**Exit:** verified payment/order/event lineage and reconciliation plan.

### P0-B2i.4 — Staging contract tests
- Use isolated synthetic records only after explicit approval for staging writes.
- Test direct customer accept/reject, partner award, global acceptance, legacy commitment, booking conversion and quote-payment preparation separately.
- Prove that the new typed orchestration/finalization path cannot enter the legacy booking or partner acceptance path.
- Verify all shipment triggers and market/corridor guards.

**Exit:** full regression matrix with evidence and no production writes.

### P0-B2i.5 — Architecture implementation proposal
- Update P0-B2g design with caller map and compatibility decisions.
- Generate migrations using Supabase CLI in a controlled environment.
- Stage migration only after separate approval.
- Keep merge, deployment and production migration as separate explicit approvals.

## 5. Stop conditions

Stop implementation if any of the following remains unresolved:
- Unknown frontend or service caller for a quote transition.
- Any existing quote/payment relationship inferred rather than evidenced.
- Accepted quote or confirmed shipment would be mutated by migration/backfill.
- Direct acceptance path bypasses partner controls for a workflow that requires a verified partner.
- Unprocessed payment webhook is replayed or altered without provider reconciliation.
- Migration history/schema drift between production and staging is not reconciled.
- Migration cannot be generated and validated through the proper Supabase CLI workflow.

## 6. Audit limits

- This is a read-only database dependency and aggregate-count inspection, not a complete source-code caller map.
- Function definitions and catalog metadata were inspected in production; frontend/Edge Function/scheduled caller tracing remains incomplete.
- No individual quote IDs, shipment numbers, payment IDs, customer details, monetary values or webhook payloads are included.
- Aggregate counts do not prove provider settlement, customer delivery, shipment completion or KRIM revenue.
- No production or staging rows were written; no DDL, migration, function replacement, deployment, schedule, merge, email or payment action occurred.

**Conclusion:** The next engineering step is caller tracing and payment lineage verification, not a quote migration. Protect the seven existing quotes, 18 shipments, and the separate payment/webhook records while the new quote orchestration is rebuilt behind typed relationships and a durable finalization receipt.
