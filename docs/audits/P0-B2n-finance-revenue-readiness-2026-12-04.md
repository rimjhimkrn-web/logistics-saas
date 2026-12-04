# P0-B2n — Finance, revenue and income-source readiness audit
**Date:** 2026-12-04  
**Scope:** Read-only production schema, function, cron and aggregate-count inspection. No customer names, addresses, payment payloads, provider secrets, invoice contents or transaction references were read.

## Executive conclusion
KRIM has substantial finance-related schema and stored-function capability, but the production records show that the operational revenue cycle is not ready to activate. There are no KRIM invoices or invoice items, no referral records, no shipment revenue items, no revenue allocation runs/rules/allocations, no financial posting events, and no reconciliation runs/exceptions. A few legacy payment/payout/ledger rows exist, but they do not establish a functioning end-to-end revenue operation.

The current strongest safe income path remains a separately contracted referral/lead or software service fee, with the customer paying the logistics provider directly. Do not enable KRIM freight collection, partner settlement, automated commissions or SaaS billing based only on the presence of database tables/functions.

## Production inventory (aggregate only)
| Area | Observed count | Interpretation |
|---|---:|---|
| Customer invoices | 0 | No invoice issuance demonstrated |
| Invoice items | 0 | No itemized invoice evidence |
| Invoice payment applications | 0 | No invoice-to-payment application |
| Customer billing profiles | 0 | No configured customer billing profiles |
| Payment terms | 0 | No configured billing terms |
| Customer referrals | 0 | No referral conversions recorded |
| Shipment revenue items | 0 | No shipment revenue item records |
| Revenue allocation rules | 0 | Allocation engine has no configured policies |
| Revenue allocation runs / allocations | 0 / 0 | No revenue allocation execution |
| Financial posting events / DLQ | 0 / 0 | No financial event posting execution |
| Financial reconciliations / exceptions | 0 / 0 | No reconciliation run or exception evidence |
| Ledger transactions / entries | 0 / 0 | No double-entry ledger posting evidence |
| Ledger accounts | 14 | Chart-of-accounts records exist |
| Accounting posting rules | 3 (2 active, 1 suspended) | Some event mappings configured |
| Accounting account mappings | 5 active | Some account-role mappings configured |
| Payment orders | 6 (5 created, 1 paid) | Legacy payment-order records exist |
| Payments | 4 (2 paid, 2 pending) | Legacy payment rows exist |
| Webhook events | 10 (6 processed, 4 unprocessed) | Unprocessed events require separate provider-evidence review; do not replay |
| Partner payables | 0 | No current partner payable records |
| Legacy partner payouts | 1 paid | A legacy payout row exists; not evidence of a complete settlement workflow |
| Legacy revenue ledger | 1 reconciled | A legacy summary row exists; not a complete ledger |

No row-level payment, payout, revenue, customer or webhook data was inspected. Counts are a read-only snapshot and may change over time.

## Income source readiness

### 1. Referral / qualified lead fees
- A `krim_customer_referrals` table exists, but production row count is zero.
- Its visible schema tracks referrer/referred profile IDs, referral code, status, timestamps and metadata. It does not expose dedicated contractual fee amount, currency, fee basis, invoice, payment or reconciliation columns.
- No active referral commission or partner-referral settlement workflow was demonstrated.
- **Status: not monetization-ready.**
- Safe commercial model: written referral/marketing agreement defining qualifying event, fee basis, payer, tax treatment, invoice process, cancellation/dispute handling and payment due date. Customer continues to contract with and pay the carrier directly; KRIM invoices only its separately agreed service fee after the legal/tax/banking prerequisites are met.

### 2. KRIM coordination / managed-service fees
- No evidence of a dedicated service-fee contract/charge/receivable lifecycle was established in the inspected production tables.
- **Status: commercial design and operational billing still required.**
- Keep coordination services distinct from freight carriage and partner freight money. Define scope, service-level responsibility, fee, refund/dispute terms and who is contracting with the customer.

### 3. SaaS subscriptions / partner software plans
- The production inventory did not expose a dedicated subscription/billing-plan/subscription-invoice lifecycle among the finance tables inspected.
- Customer billing profiles and payment terms both have zero rows.
- **Status: not ready for paid self-service subscriptions.**
- Before charging, implement plan catalogue, entitlement lifecycle, trial/renewal/cancellation, tax invoices, proration/refunds, payment provider mapping, dunning, reconciliation and support controls. Do not use freight payment tables as a substitute for SaaS subscription billing.

### 4. KRIM freight collection / marketplace commission
- Payment orders and payments exist, but P0-B2i found no quote linkage on the existing production payment orders and payment rows. Do not infer a quote from shipment, amount or timestamp.
- Invoice and payment application tables are empty; financial posting and reconciliation event tables are empty.
- P0-B2m found a legacy payment trigger that may create shipment financials with partner_cost=0. That is not a verified margin or partner settlement.
- **Status: keep KRIM freight collection and automated commission disabled.**

## Invoice and revenue-recognition path inspected
The function `krim_internal_create_customer_invoice_for_delivered_shipment(bigint)` is guarded:
1. Shipment must exist and be delivered.
2. An accepted quote must exist for that shipment.
3. A completed partner assignment must exist.
4. Independently verified delivery POD must exist for that assignment.
5. It creates a customer invoice and transport item idempotently if one does not already exist.

Important limitations:
- The inspected invoice creator sets `tax_amount = 0`; it is not a validated tax calculation or jurisdiction-aware tax invoice engine.
- No invoice rows exist in production, so the path has not been demonstrated on a real shipment.
- No automatic invoice trigger or scheduled invoice job was found in the inspected path; invocation/worker integration remains unproven.
- The revenue-recognition function requires an eligible issued/part-paid/paid invoice, then calls the allocation planner. Production has zero revenue allocation rules, runs and allocations; the function can return `awaiting_policy` rather than recognize revenue.
- The invoice and revenue-recognition functions are not proof of GST/VAT compliance, accounting review or legal readiness.

## Ledger and reconciliation findings
- Ledger accounts and some accounting posting rules/mappings exist, but no ledger transactions or entries exist in production at audit time.
- The financial-event orchestrator supports only specific event classes (customer payment, revenue recognition, partner settlement) and relies on configured accounting posting rules and mappings.
- The generic financial reconciliation functions exist, but the production cron inventory contained no job whose command referenced financial reconciliation, invoicing, revenue, payout or financial posting.
- Reconciliation functions have not been shown to run successfully on a controlled test fixture. The reconciliation exception table was empty at audit time.
- Four payment webhook events were unprocessed in the prior aggregate snapshot. Do not replay them or change their status without matching provider-side evidence, source order, signatures and an approved reconciliation procedure.

## Required gates before activating income
1. **Choose one first revenue product:** recommended initial option is a separately contracted qualified-lead/referral fee or a clearly scoped KRIM software/service subscription. Do not start with freight collection or partner payouts.
2. **Legal/tax readiness:** identify contracting entity, jurisdiction, tax registration/treatment, invoice requirements, refund/dispute policy, data-processing obligations and partner agreement. Existing Terms/Privacy remain drafts pending legal review.
3. **Commercial evidence:** signed agreement, approved fee schedule, objective qualification/conversion event, partner/customer consent and auditable fee calculation.
4. **Dedicated billing records:** persist contract, fee, currency, tax treatment, invoice, receivable, payment, credit note/refund and reconciliation links. Add idempotency and real foreign keys.
5. **Accounting readiness:** validate chart of accounts, posting rules, account mappings, multi-currency handling, tax accounts, receivables, revenue recognition and audit trail with an accountant.
6. **Provider readiness:** business bank account, approved payment provider, verified webhook signatures, idempotent order/transaction linkage, refunds and chargebacks. Keep payment collection disabled until tested.
7. **Staging proof:** synthetic end-to-end tests for agreement → qualified event → fee assessment → invoice → payment → ledger posting → reconciliation; also cancellation, dispute, refund, duplicate webhook and failure recovery.
8. **Production release gate:** review and explicitly approve legal terms, schema migration, Edge Functions, secrets, schedules and provider configuration. Never replay the four unprocessed historical webhook events as a test.

## Recommendation
Prioritize a low-capital, customer-direct model:
- KRIM publishes verified carrier profiles and routes genuine customer requirements to the provider.
- Carrier independently quotes, contracts and collects freight payment.
- KRIM earns only a separately agreed referral/marketing/coordination fee, invoiced and collected by KRIM after it has the legal, tax, bank and accounting readiness to do so.
- In parallel, design a paid SaaS plan, but do not switch on subscriptions until billing and entitlements are implemented and tested.

## Safety and limitations
- Read-only production inspection only.
- No DDL, migrations, writes, invoice creation, payout, payment capture, webhook replay, cron changes, deployment, merge, external email or provider action.
- This audit does not establish current tax registration, legal compliance, bank-account readiness, commercial agreements or actual KRIM revenue.
- Counts are aggregate production snapshot values; legacy records were not individually examined.
