# P0-B2k — Deployed Edge Functions, cron workers and database trigger audit

**Date:** 2026-12-04  
**Production project:** `logistics-saas` (`ebltviniygljwwseplph`)  
**Staging project:** `KRIM Logistics Staging` (`qrpcivhdxobiaofppbkl`)  
**Scope:** Read-only inventory of deployed Edge Functions, cron schedules/run history, relevant database triggers and aggregate operational queue counts.

## Executive result

KRIM production has several active backend services and scheduled database jobs, but the deployed automation does **not** currently demonstrate an end-to-end customer quote, partner bid, customer email or freight-payment workflow.

Key distinctions:

- Production has an active workflow-runtime cron every minute, but no quote-specific orchestration/pricing/finalization worker is scheduled.
- Production has a five-minute notification retry cron that calls an active Edge Function, but that worker processes founder Telegram enquiry/follow-up retry queues—not customer quote emails.
- A Resend email worker is deployed in **staging only**. It is absent from the production Edge Function inventory, and staging has no cron schedule invoking it.
- Production's notification-provider adapter source explicitly reports `sending_enabled: false` for Resend.
- Production quote/customer notification outbox and delivery tables are empty.
- Payment/webhook triggers exist, but they do not establish a new customer quote-to-payment journey. Existing payment records remain unbound to quote IDs as documented in P0-B2i.
- No production changes were made.

## 1. Deployed Edge Function inventory

### Production

Read-only deployed inventory returned **22 active Edge Functions**. Relevant entries:

| Function | Production state | What this establishes |
|---|---|---|
| `krim-auth-workspace-route` | Active, version 1 | Workspace-role routing boundary is deployed. |
| `razorpay-webhook` | Active, version 28 | Public provider webhook endpoint is deployed; source validates HMAC signature and event ID before reconciliation. |
| `verify-razorpay-payment` | Active, version 25 | Razorpay payment verification handler is deployed; source has a freight-collection approval environment gate. |
| `krim-payment-verification-status` | Active, version 14 | Authenticated payment status/reconciliation lookup is deployed. |
| `krim-notification-retry-worker` | Active, version 14, JWT verification disabled | Cron-authenticated worker is deployed; source processes founder Telegram enquiry and follow-up retry queues. |
| `krim-notification-provider-adapter` | Active, version 18 | Admin provider capability/status endpoint is deployed; Resend branch returns `sending_enabled: false`. |
| `create-razorpay-order`, `create-global-razorpay-order`, `create-global-cashfree-order`, `process-payment--` | Active | Payment-order related endpoints are deployed, but their presence does not prove a safe public checkout or quote-bound collection is enabled. |
| `cashfree-payment-webhook`, `verify-global-cashfree-payment` | Active | Legacy Cashfree endpoints remain deployed; do not treat them as active approved commercial routes. |

**Not present in production inventory:**
- `krim-resend-email-worker`
- `krim-provision-customer-workspace`
- `krim-customer-quote-request`

The latter two exist as source in draft PR #293 and PR #297, but are not deployed in production. The workspace routing function is deployed, but that alone does not deploy customer workspace provisioning.

### Staging

The staging Edge Function inventory returned seven active functions, including:
- `krim-resend-email-worker` (version 2)
- `global-admin-control`
- `owner-testing-authorize`
- Phase 00 test invite/provision functions
- `krim-public-contact-inquiry`

The staging Resend worker is not evidence of a production email worker. It has no matching scheduled job in the staging `cron.job` inventory.

## 2. Production cron inventory and observed execution

Nine active production cron jobs were found:

| Job ID | Schedule | Work | 7-day run result |
|---:|---|---|---|
| 2 | Every minute | `krim_internal_process_workflow_runtime_batch` | 10,080 succeeded / 10,080 |
| 3 | Every 5 minutes | `krim_internal_process_growth_signals` | 2,016 succeeded / 2,016 |
| 13 | Every 5 minutes | Queue due inquiry follow-up reminders | 2,016 succeeded / 2,016 |
| 14 | Every 5 minutes | Process due exception escalations | 2,016 succeeded / 2,016 |
| 15 | Every 5 minutes | Expire capacity holds | 2,016 succeeded / 2,016 |
| 17 | Every 5 minutes | HTTP POST to `krim-notification-retry-worker` | 2,016 succeeded / 2,016 |
| 18 | Every 5 minutes | Expire stale driver tracking sessions | 2,016 succeeded / 2,016 |
| 21 | Every 5 minutes | Expire partner assignment offers | 2,016 succeeded / 2,016 |
| 22 | Every 5 minutes | Refresh vehicle expiry state | 2,016 succeeded / 2,016 |

All recorded runs for these jobs in the seven-day window had status `succeeded`. For job 17, the HTTP response table also contained 72 retained responses in the seven-day window, all HTTP 200. This proves successful HTTP responses for those retained requests; it does **not** prove that customer emails were sent or that every notification reached an end user.

The staging cron inventory contains only:
- Every minute: `krim_internal_process_workflow_runtime_batch`
- Every minute: `krim_internal_expire_capacity_holds`

No staging cron job invokes `krim-resend-email-worker`.

### Missing scheduled business workers

No production cron job was found for:
- Quote orchestration calculation/finalization.
- Customer quote notification delivery.
- Resend email outbox processing.
- Partner opportunity creation/invitation from a new customer-service quote.
- Payment reconciliation queue processing for the unprocessed webhook events.

The generic workflow-runtime cron is active, but it is not proof of quote processing: previous P0-B2 audits found no active quote workflow definition/worker path and zero quote orchestration runs.

## 3. Notification worker source review

### Production `krim-notification-retry-worker`

Source review confirms:
- POST-only endpoint.
- Accepts a configured high-entropy cron secret through a dedicated header or Bearer token.
- Otherwise requires an authenticated platform administrator with `admin.platform` permission.
- Uses service role only after authorization.
- Claims two retry queues:
  - `krim_internal_claim_founder_telegram_retries`
  - `krim_internal_claim_founder_followup_telegram_retries`
- Sends those messages through Telegram `sendMessage`.
- Finishes each claimed item through matching finish RPCs.

This is a founder Telegram retry worker. It is not a Resend customer email worker and does not claim `krim_notification_outbox` or `krim_notification_deliveries`.

### Staging `krim-resend-email-worker`

Source review confirms:
- Requires `x-krim-cron-secret` matching the configured `KRIM_NOTIFICATION_CRON_SECRET`.
- Requires Supabase service credentials and Resend configuration.
- Claims work through `krim_internal_claim_resend_email_batch`.
- Checks recipient email availability/confirmation.
- Sends via Resend API using an idempotency key.
- Finishes through `krim_internal_finish_resend_email`.

It is currently staging-only in the deployed inventory. Its production deployment, production secrets, production cron schedule, live delivery and customer-quote integration are all unverified/not present in this audit.

### Production `krim-notification-provider-adapter`

The deployed source's Resend capability response includes:
- `adapter_ready` based on whether a Resend credential exists.
- `sending_enabled: false`.

Thus the adapter does not enable Resend sending even if a credential were present. The actual credential value was not read.

## 4. Production database trigger inventory

Relevant production triggers include:

### Quotes and partner offers
- `krim_quotes`: AFTER INSERT quote-creation audit trigger.
- `krim_partner_quotes`: BEFORE INSERT/UPDATE leg-sourcing-state guard and leg-scoped quote validation.

No quote-specific notification trigger was found on `krim_quotes` or `krim_partner_quotes` in the inspected trigger inventory.

### Shipments
- Market activation and corridor compliance guards before shipment INSERT/UPDATE.
- Shipment readiness and dispatch/capacity guards.
- Initial shipment-leg creation.
- Shipment status event, audit and status-history triggers.
- Shipment operational snapshot refresh.
- Capacity release on terminal shipment state.

These are important operational controls, not proof of partner/customer notifications or completed delivery.

### Payments
- `payment_orders`: updated-at trigger, payment transaction synchronization, customer-payment-paid notification trigger and financial synchronization trigger.
- `payments`: financial creation trigger on INSERT/UPDATE.

These triggers are attached to the payment lifecycle. They do not repair missing quote/payment foreign-key lineage, and no new payment workflow should be enabled on their presence alone.

## 5. Aggregate production records

Read-only counts returned:

| Table | Rows |
|---|---:|
| `krim_quotes` | 7 |
| `krim_partner_quotes` | 0 |
| `krim_quote_orchestration_runs` | 0 |
| `krim_customer_service_requests` | 0 |
| `krim_notification_outbox` | 0 |
| `krim_notification_deliveries` | 0 |
| `payment_orders` | 6 |
| `payments` | 4 |
| `payment_webhook_events` | 10 |

The seven quotes and payment records remain separate populations: P0-B2i established that none of the six payment orders or four payment rows had a direct quote ID. Do not infer quote/payment linkage from shipment IDs, amounts or timestamps.

## 6. P0 blockers and next actions

1. **Customer quote automation:** Build and validate one canonical customer request path; implement the dedicated quote worker with safe lease/idempotency and typed request lineage. Do not reuse the generic workflow queue until its contract is explicitly extended and proven.
2. **Customer/partner email:** Decide whether the staging Resend worker is suitable for production. Before deployment, review its full security, recipient scope, template and data minimization, rate limits, retry/dead-letter behavior, provider webhook/bounce handling, cron secret rotation and idempotency. Do not deploy or schedule it yet.
3. **Partner offer submission:** Replace the local-only partner bid preview with an authenticated, organization-scoped backend flow and real acceptance tests.
4. **Notifications:** Wire quote/assignment events to durable outbox records and prove delivery separately from state transitions. The current founder Telegram worker is not a customer communication channel.
5. **Payment reconciliation:** Audit the four unprocessed webhook records separately using provider-side evidence. Do not replay, mutate or mark them processed in this audit.
6. **Payment activation:** Keep KRIM freight collection and partner payouts disabled until quote/payment lineage, provider verification, accounting, tax, refunds, legal terms and reconciliation are proven.

## 7. Safety and evidence boundaries

- Read-only project Edge Function inventory and source retrieval.
- Read-only cron schedule and seven-day run-history inspection.
- Read-only `information_schema.triggers` inventory.
- Read-only aggregate counts; no row-level customer or webhook payloads were read.
- No DDL, migration, database writes, staging fixtures, Edge Function deployment, secret/configuration read or change, webhook replay, payment action, cron change, email send, merge or production change.

**Conclusion:** Production has operational cron activity and deployed backend endpoints, but the scheduled notification worker is for founder Telegram retries, not customer email. The production Resend worker is absent, quote orchestration has no dedicated worker, and quote notification queues are empty. KRIM should not be described as having automated customer quote notifications or a fully operational quote-to-payment journey yet.
