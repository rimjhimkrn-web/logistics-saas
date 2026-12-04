# P0-B2j — Frontend, Edge Function and payment caller map

**Date:** 2026-12-04  
**Repository ref inspected:** `staging/owner-admin-url-fix` at base commit `a35d7aec48bdeee15cdedf440a7560f15a197150`  
**Production project:** `logistics-saas` (`ebltviniygljwwseplph`) — read-only aggregate/catalog findings from P0-B2h/P0-B2i  
**Status:** Caller-tracing audit; no code or database changes.

## Executive finding

The inspected live customer-facing quote flow is the **partner-award path**, not the newer customer-service orchestration path:

1. Customer creates a shipment request through `public/shipper/booking-request.html`, which calls `krim_create_global_shipment_idempotent`.
2. Customer compares partner offers in `public/shipper/quote-comparison.html`; it reads eligible partner quotes, existing customer quotes and partner assignments.
3. Customer prepares a customer quote from a selected partner offer through `krim_customer_prepare_partner_quote`.
4. After the provider accepts the assignment, customer accepts through `krim_accept_global_quote`.
5. The customer is sent to `public/shipper/payment-checkout.html`, which is currently informational only and explicitly says KRIM does not create new freight-payment orders or collect freight charges.
6. Historical KRIM payment records can be checked through `krim-payment-verification-status`; this does not create a new payment.

The new `krim_request_quote_for_service_request` → pricing → finalization orchestration chain has no confirmed frontend caller in the inspected source set. Partner `submit-quote.html` and `quote-history.html` are explicitly local-only previews and do not submit or read live records.

## 1. Caller-to-function matrix

| Frontend / entry point | Direct backend call | Purpose and observed behavior | Caller status |
|---|---|---|---|
| `public/shipper/booking-request.html` | `krim_create_global_shipment_idempotent` | Creates an idempotent shipment request after customer org, route, active country/market/location and form checks. The page routes to the rate calculator after a returned shipment ID. | Confirmed source caller. |
| `public/shipper/quote-comparison.html` | `krim_customer_list_partner_quotes` | Reads partner-submitted offers for the selected shipment. Also reads `krim_quotes` and `krim_shipment_partner_assignments` directly under RLS. | Confirmed source caller. |
| `public/shipper/quote-comparison.html` | `krim_customer_prepare_partner_quote` | Prepares a customer quote from a selected partner quote and initiates the provider assignment offer. Expects returned shipment ID, partner quote ID and customer quote status `sent`. | Confirmed source caller. |
| `public/shipper/quote-comparison.html` | `krim_accept_global_quote` | Accepts the exact sent customer quote only after the provider assignment is accepted, shipment is quoted, quote is unexpired and partner remains eligible. | Confirmed source caller. |
| `public/customer-os/assets/quote-operations.js` | `krim_accept_global_quote` | Shared customer quote acceptance view. Requires a matching accepted/active partner assignment before enabling acceptance; displays direct-to-provider payment language. | Confirmed source caller. |
| `public/shipper/spot-approvals.html` | `krim_accept_global_quote` | Another customer quote-approval surface; it loads quote records and invokes the same global acceptance RPC. | Confirmed source caller. |
| `public/customer/quote-request.html` | Direct SELECT on `krim_shipments` and `krim_quotes` | Read-only quote-request register based on existing shipment/quote records; it does not create a new customer-service request or invoke quote orchestration. | Confirmed read-only caller. |
| `app/customer/index.html` | Direct count SELECT on `krim_shipments` and `krim_quotes` | Customer dashboard metrics only. | Confirmed read-only caller. |
| `public/customer-os/assets/quote-operations.js` | Direct SELECT on `krim_quotes`, `krim_shipments`, `krim_shipment_partner_assignments` | Loads organization-scoped quote list/detail and verifies matching assignment before acceptance. | Confirmed read-only caller. |
| `public/shipper/payment-checkout.html` | None | Static partner-direct payment guidance. Explicitly states no new KRIM freight-payment orders, gateway checkout or partner settlement. | Confirmed non-caller. |
| `public/payment-verification.html` | Edge Function `krim-payment-verification-status` | Authenticated status lookup for an existing payment order, shipment and quote; cannot mark a payment paid. | Confirmed Edge Function caller. |
| `public/shipment-confirmation.html` | Edge Function `krim-payment-verification-status` (only when legacy order reference is supplied) | Historical KRIM payment verification branch; otherwise evaluates partner-direct shipment/quote/assignment/readiness state. | Confirmed conditional caller. |
| `public/partner/submit-quote.html` | None | Uses fictional local opportunities and browser-only interaction. Its page text explicitly says it does not access Supabase, authenticate, submit an offer or create a shipment. | Confirmed non-caller. |
| `public/partner/quote-history.html` | None | Local illustrative data; explicitly says it does not access Supabase or live records. | Confirmed non-caller. |

## 2. Important function callers not found in the inspected frontend set

The following production routines were reviewed in P0-B2h/P0-B2i, but no direct browser caller was found in the inspected quote, booking, customer, partner and payment pages/assets:

- `krim_customer_accept_quote`
- `krim_customer_reject_quote`
- `krim_request_quote_for_service_request`
- `krim_internal_calculate_quote_pricing`
- `krim_internal_finalize_quote_from_orchestration`
- `krim_internal_prepare_customer_quote`
- `krim_internal_prepare_payment_for_accepted_quote`
- `krim_internal.start_quote_orchestration`
- `krim_internal.create_quote_from_booking`
- `krim_internal.accept_quote_and_commit`
- `krim_internal.convert_commitment_to_shipment`

**Important limitation:** “Not found in the inspected frontend set” is not proof that no caller exists anywhere. Full repository-wide code search did not return indexed results. Server-side SQL callers, triggers, scheduled jobs, older pages, external clients and manually invoked admin routines still require exhaustive inventory. Do not remove or revoke any of these routines based on this audit alone.

## 3. Payment Edge Function boundary

### Existing payment verification

`public/payment-verification.html` invokes `krim-payment-verification-status` with `payment_order_id`, `shipment_id` and `quote_id`.

The Edge Function:
- Requires authenticated user and valid references.
- Loads a Razorpay payment order and verifies its customer/organization access.
- Requires the exact order shipment and quote IDs to match the request.
- Verifies quote organization, partner quote, shipment organization, amount and currency.
- Requires a matching financial transaction/provider reference before reporting a fully verified paid state.
- Returns reconciliation-pending when a paid-looking order lacks the complete financial evidence.

This is a **read/status verification path**, not payment initiation.

### Razorpay verification handler

The repository contains `supabase/functions/verify-razorpay-payment/index.ts`. Source inspection shows:
- It requires Razorpay payment ID, order ID and signature.
- It loads the existing `payment_orders` row.
- New freight collection is gated by `KRIM_FREIGHT_COLLECTION_ENABLED=true` and approval version `2026-11-15-v1`.
- New payment verification requires a bound customer quote, partner quote and customer organization.
- It checks shipment state, customer access and exact quote/partner assignment linkage before accepting a new payment.
- Same-payment retries for an already-paid order have a recovery path.

The source file's presence does not prove the Edge Function is deployed, configured or callable in production. The environment gate's actual production value was not inspected. Do not enable it.

### Current customer checkout

`public/shipper/payment-checkout.html` is not a payment gateway. It explicitly states that KRIM does not currently create new freight-payment orders, collect freight charges or settle partner funds. The quote-comparison link to this page is payment guidance after accepted partner assignment, not checkout.

Production payment records identified in P0-B2i remain unbound to the seven quote IDs. Do not backfill or replay payment/webhook records based on shipment linkage alone.

## 4. Quote workflow gaps demonstrated by caller map

1. **Customer-service quote intake is not wired into the inspected UI.** The current booking form creates a shipment request through a different RPC. No verified UI caller invokes `krim_request_quote_for_service_request`.
2. **The partner bid UI is a preview.** The visible partner quote submission page cannot submit a real offer. Live partner quote entry must be proven through another authorized interface or built with backend validation.
3. **Customer quote creation from partner offers is wired.** `krim_customer_prepare_partner_quote` is invoked from quote comparison.
4. **Partner-gated customer acceptance is wired.** The visible customer interfaces use `krim_accept_global_quote`, not the less restrictive `krim_customer_accept_quote`.
5. **Direct acceptance/rejection functions appear legacy or unconnected in inspected pages.** Do not remove them until external, server-side and older callers are ruled out.
6. **Quote notification is not proven.** The source call confirms quote preparation and assignment offer initiation; this audit does not establish successful email/SMS delivery or customer notification.
7. **Payment is partner-direct at the current customer-facing checkout.** Historical payment verification remains for recovery only; this is not evidence that new KRIM freight collection is enabled.

## 5. Next engineering priorities

### P0-B2j.1 — Complete caller inventory
- Search every repository source file and migration for all function names and REST/RPC call patterns.
- Enumerate Edge Function-to-RPC calls, SQL function-to-function calls, trigger invocations, cron jobs and external webhook callers.
- Inspect deployed Edge Function inventory and configuration without exposing secret values.
- Identify the exact route/role/AAL requirements for every caller.

### P0-B2j.2 — Decide canonical customer request entry
- Decide whether customer onboarding should create a `krim_customer_service_requests` record or whether the existing shipment request flow remains canonical.
- Do not wire a new quote orchestration call to the booking form until request ownership, idempotency, required fields and source FK are aligned.
- Keep the current partner-direct model: customer pays the provider directly.

### P0-B2j.3 — Real partner quote submission
- Replace the illustrative partner submit/history preview only after verifying partner opportunity eligibility, active organization membership, role permission, compliance, route coverage, capacity, currency, validity, duplicate protection and audit event.
- Do not expose or enable the current local-only preview as a real bid workflow.

### P0-B2j.4 — Notification evidence
- Trace the assignment-offer and customer-quote notification outbox paths.
- Prove actual delivery and retry behavior separately from quote status transitions.

### P0-B2j.5 — Legacy function disposition
- Keep direct accept/reject, booking orchestration, commitment/conversion and quote-payment functions unchanged until all callers are identified.
- Produce an explicit retain/replace/deprecate matrix with tests.

## 6. Evidence and safety limits

- Repository source inspected at the recorded staging base commit.
- Key files: `public/shipper/booking-request.html`, `public/shipper/quote-comparison.html`, `public/customer-os/assets/quote-operations.js`, `public/shipper/spot-approvals.html`, `public/customer/quote-request.html`, `public/partner/submit-quote.html`, `public/partner/quote-history.html`, `public/shipper/payment-checkout.html`, `public/payment-verification.html`, `public/shipment-confirmation.html`, `supabase/functions/verify-razorpay-payment/index.ts`, and `supabase/functions/krim-payment-verification-status/index.ts`.
- This is a targeted caller map, not a complete repository-wide or deployed-runtime inventory.
- No production or staging rows changed. No DDL, migration, Edge Function deployment, secret/configuration change, webhook replay, payment action, schedule, email, merge or production modification occurred.

**Conclusion:** The current visible customer journey is partner-offer → customer quote → provider acceptance → customer acceptance → direct-to-provider payment guidance. The new customer-service orchestration engine is not yet proven to be wired into that journey. The next safe work is exhaustive caller and deployed-runtime inventory, then a deliberate choice of one canonical customer request path.
