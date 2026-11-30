# KRIM Global Finance, Accounting, Payments, Treasury & Financial Control
**Package W — 1 December 2026**

Status: global architecture proposal. It does not assert that KRIM may collect freight funds, operate a payment intermediary, issue tax invoices in every jurisdiction, provide financial services or move money automatically. It activates no payment provider, bank rail, tax regime, invoice issuance or payout.

## 1. Purpose and operating model

KRIM requires finance infrastructure for a global software business and logistics network without confusing KRIM revenue with provider freight value or customer funds.

The architecture supports:
- KRIM SaaS subscriptions, software licences, implementation, integration, support and enterprise contracts.
- Legally approved referral, marketing or coordination fees.
- API, EDI and white-label licensing.
- KRIM's own expenses, taxes, cash, treasury, accounting and statutory reporting.
- Provider freight, warehouse, customs and other service charges as direct provider-to-customer transactions under the currently selected model.
- Future payment integrations only when legal entity, jurisdiction, business model, contract, tax treatment, bank and payment provider have approved the exact flow.

### Current India guardrails
1. Customer contracts and pays the logistics provider directly for freight and other provider services.
2. KRIM does not collect, hold, pool, escrow, split, settle or pay out provider freight funds.
3. KRIM does not issue provider freight invoices or report provider freight GMV as KRIM revenue.
4. Genuine KRIM software, implementation or referral/marketing/coordination fees are separate supplies, enabled only after CA/legal confirmation and required tax/banking readiness.
5. No payment gateway, Cashfree, Razorpay, bank transfer, wallet or payout workflow may bypass these restrictions.
6. GST application rejection does not establish exemption. Do not infer GST status from turnover alone or from an unsuccessful application.
7. A payment capability registry row or an existing gateway endpoint is not approval to transact.

Keep three domains separate:
- KRIM corporate finance: KRIM income, expenses, assets, liabilities, taxes, cash and equity.
- Customer/provider commercial records: provider contracts, freight invoices and direct provider payments.
- Optional regulated funds flows: collections, custody, escrow, split settlement, wallet, remittance, FX or payouts. These remain disabled unless independently authorised and approved.

## 2. Financial principles

- Double-entry accounting and immutable posted journals.
- Separate legal entity, branch, tax registration and functional currency.
- Transaction currency, functional/base currency and reporting currency are distinct.
- Exact decimal or minor-unit monetary representation; never floating point.
- Store ISO 4217 currency, FX source, timestamp, rate type and conversion policy.
- Separate contract, invoice, revenue recognition, payment, settlement and cash events.
- Revenue follows applicable accounting policy and contract performance, not booking value or cash alone.
- Provider freight GMV and pass-through amounts are never automatically KRIM revenue.
- Immutable audit, maker-checker and segregation of duties.
- Idempotent financial events and duplicate-webhook protection.
- Reconcile subledgers, payment provider statements, bank statements and general ledger.
- Automated actions require evidence, policy, limits, owner and exception handling.
- Correct posted journals by reversal/adjustment, never silent edits.
- Tax rules are jurisdiction-specific, versioned and reviewed by qualified advisers.
- No promise of guaranteed profit, passive income or continuous automated earnings.

## 3. Legal entity and accounting scope

Model the legal entity, jurisdiction, branches, registrations, effective dates, tax IDs, functional currency, fiscal calendar, accounting policies, chart of accounts, bank accounts, permitted signatories, finance roles and adviser access.

A configured country market or currency does not establish a KRIM legal entity, bank account, tax registration or permission to trade there. New entities and branches require a documented business case, local advice, banking and governance approval.

## 4. Revenue architecture and recognition

Potential revenue streams:
- Partner, warehouse, customer and enterprise SaaS subscriptions.
- Enterprise licences and recurring support.
- API/EDI access and usage-based integration.
- Implementation, onboarding, migration and professional services.
- White-label/software licensing.
- Approved referral, marketing and coordination fees.
- Premium listings only where transparent and lawful.
- Analytics/AI only after data rights, quality and customer demand are proven.

These are hypotheses, not approved prices or guaranteed revenue. Validate willingness to pay, delivery costs, support burden, churn and contribution margin.

Recognition controls:
- Contract and performance obligation evidence.
- Separate contracted, delivered, invoiced, receivable and cash-collected states.
- Subscription revenue across the service period under approved policy.
- Implementation revenue tied to contractual deliverables and accounting policy.
- Usage revenue from verified metered events and contract tariffs.
- Referral income only after contractual earning conditions and evidence are satisfied.
- Correct-period treatment of refunds, credits, rebates, disputes and bad debt.
- Deferred revenue where cash precedes service; accruals only with supportable evidence.
- Provider freight value is not KRIM revenue merely because KRIM facilitated discovery.

## 5. Chart of accounts and general ledger

Use a controlled, versioned chart of accounts with account type, normal balance, entity, currency policy, tax treatment, allowed posting sources and effective dates.

Core account groups:
- Assets: cash/bank, receivables, prepayments, deposits, equipment and permitted capitalised assets.
- Liabilities: payables, accruals, taxes payable, deferred revenue and valid refund obligations.
- Equity: proprietor capital/drawings and retained earnings as applicable.
- Revenue: SaaS, enterprise licences, implementation, API/usage and approved referral income.
- Cost of revenue: hosting, payment fees for KRIM's own receipts, support and delivery costs.
- Operating expenses: payroll/contractors, marketing, legal/accounting, travel, rent, software and administration.
- Other income/expense: interest and FX gains/losses where applicable.

Each journal records legal entity, unique ID, source event/document, idempotency key, accounting date, creation/posting timestamps, fiscal period, currency and FX detail, balanced debit/credit lines, account and tax dimensions, preparer/approver/poster, approval evidence, status and reversal reference.

Enforce balanced totals, eligible accounts, period locks, duplicate-source protection and approval limits. Posted journals are immutable. Corrections create linked reversals or adjustments.

## 6. Subledgers and source records

Maintain separate subledgers for customer receivables, KRIM vendor payables, SaaS contracts/subscriptions, expenses, fixed assets where relevant, taxes, bank/cash, payment-provider balances, refunds/credits/disputes, FX and approved referral-fee receivables.

Subledger totals reconcile to general-ledger control accounts. Every posted item links to source contract, invoice, payment, expense, bank statement or approved adjustment.

Do not create a KRIM payable to a carrier merely because a partner quote exists. Under the current direct provider model, provider-to-customer freight receivables/payables remain outside KRIM books unless a separately approved legal model changes the accounting treatment.

## 7. Invoicing and accounts receivable

KRIM invoices only genuine KRIM supplies it is authorised and tax-ready to provide.

Lifecycle: Draft → Validated → Approved → Issued → Delivered → Partially paid/Paid → Overdue/Disputed → Credited or cancelled under applicable rules.

Controls include:
- Supplier legal identity, address and tax registration where applicable.
- Customer legal identity, billing address and tax identifiers where required.
- Unique jurisdiction-compliant invoice numbering and series.
- Supply description, service period and contract/order reference.
- Currency, line items, quantities, discounts and tax basis.
- Tax code/rate, place/time of supply and mandatory disclosures.
- Issue/due dates, payment terms and instructions.
- Required e-invoice/e-reporting references where applicable.
- Integrity, versioning, delivery evidence and retention.
- Credit/debit notes and cancellations linked to original documents.
- Duplicate prevention and audit history.

A generic receipt is not automatically a tax invoice. Do not generate GST-compliant invoices or claim input credits without current professional validation and required registration/eligibility. Support country-specific formats; never assume one global invoice format.

Receivables include aging, reminders, dispute/collection workflow, approved credit limits, write-off approval, partial/overpayment allocation and customer statements. Distinguish invoiced, recognised, collected and overdue values.

## 8. Accounts payable and expense control

KRIM pays only its own approved vendors, contractors, staff and lawful obligations. Provider freight payouts are outside the current model.

Workflow:
1. Verify vendor identity, bank details and tax status.
2. Validate purchase order/contract or approved expense authority.
3. Confirm goods/service receipt or milestone evidence.
4. Check invoice validity, duplicates and bank-account changes.
5. Review tax/withholding and budget.
6. Prepare payment instruction by authorised maker.
7. Independent checker approves.
8. Verify bank/provider execution independently.
9. Reconcile statement and post accounting.
10. Investigate rejection, reversal or exception.

Bank-detail changes require out-of-band verification using previously known contact information, never just an email or attachment.

## 9. SaaS subscriptions and recurring billing

Lifecycle: Trial/quoted → Contracted → Active → Renewal pending → Renewed, Past due, Suspended, Cancelled or Expired.

Model plan catalogue, eligible markets/currencies, price versions, contract/order form, term, cadence, seat/organisation/API usage entitlements, trial terms, proration, upgrades/downgrades, service periods, invoice, payment consent/mandate, dunning, grace period, renewal notice, cancellation, refunds/credits, tax and accounting events.

No charge without clear price, user authorisation, terms and cancellation route. Cancellation must not be made unreasonably difficult. Do not improperly withhold shipment records or legally required data because a subscription is disputed.

## 10. Payment architecture and provider eligibility

Payment classes:
A. KRIM own-revenue receipts for approved KRIM SaaS/licence/implementation supplies.
B. Provider-to-customer payments handled directly by the provider under the current model.
C. Regulated/marketplace funds flows (collection, custody, escrow, split settlement, wallet, remittance, FX, payout), disabled unless separately licensed/approved.

For each country, legal entity, currency and payment provider, record merchant underwriting, permitted products, presentment/settlement currencies, domestic/cross-border support, refunds/disputes/recurring mandates, settlement account, timing, FX, KYC/KYB, fees/reserves, webhook verification, evidence, reviewer and expiry.

Generic provider country coverage is not proof KRIM is eligible. Activation requires documented provider confirmation, legal/tax/bank approval, contracts, security review and tested settlement/reconciliation.

Security: hosted/tokenised checkout; minimise PCI scope; never store card PAN/CVV or raw bank credentials; vault secrets; verify signed webhooks and replay windows; idempotent payment events; immutable provider references; controlled refunds/disputes; reconcile settlement files to receipts/fees; alert on provider outage. No manual status flip to paid without trusted evidence.

No payment provider or flow is activated by this document.

## 11. Banking and treasury

Treasury protects KRIM's own funds, not provider freight money.

Capabilities: verified KRIM-owned bank accounts; bank feed or controlled statement import; cash position; available vs ledger balance; pending movements; short-term cash forecast; runway/burn/committed spend; bank reconciliation; deposits, withdrawals and fees; FX exposure; approved transfers between KRIM-owned accounts; dual authorisation; fraud alerts; signatory/access reviews; outage and recovery procedures.

No money movement is fully autonomous. Software may prepare a payment batch or recommendation; a human maker and independent authorised checker approve. High-risk beneficiary changes require out-of-band confirmation.

## 12. Multi-currency and FX

Keep transaction, entity functional and group reporting currencies distinct. Preserve original amounts. Record ISO currency, FX source/time, rate type (spot, contractual, closing), precision and conversion method. Revalue monetary balances under applicable accounting policy; distinguish realised and unrealised FX. Record settlement fees/spreads transparently. Consolidate entities only when legal ownership and accounting policies are established.

Do not offer currency conversion or remittance as a KRIM service without required authorisation and provider support.

## 13. Tax and statutory compliance

Tax rules require jurisdiction, registration, supply type, place/time of supply, effective-dated code/rate, exemption/zero-rating evidence, customer/vendor status, tax-inclusive/exclusive treatment, reverse charge/withholding where applicable, invoice/e-reporting requirements, filing periods, return/payment status, source and adviser review.

No global default tax rate. No GST exemption inferred from application rejection or turnover alone. No AI-only tax determination. No cross-country rule reuse, backdated registration/invoice or unsupported tax-credit claim. Retain records according to local law. Accounting standards and statutory reporting are configured per entity and reviewed by qualified advisers.

## 14. Budgeting and profitability

Internal reporting: approved budgets, cost centres, project/market/product costs, commitments, actual-vs-budget, forecast variance, revenue by stream, gross/contribution margin, hosting/AI/messaging/payment/support/onboarding costs, CAC/payback, MRR/ARR/churn/NRR, collection days, burn/runway and concentration.

Always distinguish:
- Provider freight GMV.
- KRIM contracted billings.
- Recognised KRIM revenue.
- Cash collected.
- Accounts receivable.
- Refunds/credits.
- Tax collected/payable.
- Provider amounts paid directly outside KRIM.

Pipeline, quoted freight, booking value and expected commission are not revenue before recognition criteria are met.

## 15. Financial controls and fraud prevention

Roles: requester, finance maker, budget owner, approver/checker, payment releaser, reconciler, auditor and system administrator. Separate duties for sensitive actions.

Controls: amount/risk-based approvals; dual control for transfers/refunds/beneficiary changes/journal adjustments; no self-approval; per-user/day limits; duplicate vendor/customer detection; bank-detail verification; action fingerprints; immutable approval events; period locks; suspicious activity alerts; access revocation; emergency stop preserving evidence.

AI may classify documents, detect anomalies, draft reconciliation suggestions and forecast cash. It cannot approve payments, change bank details, issue refunds, file tax returns, alter journals, create liabilities or move funds autonomously.

## 16. Reconciliation and financial close

Reconcile:
- Invoice ↔ receivable subledger ↔ general ledger.
- Payment intent ↔ provider event ↔ settlement ↔ bank credit.
- Bank statement ↔ cash ledger.
- Vendor invoice ↔ payable ↔ payment ↔ bank debit.
- Subscription entitlement ↔ billing period ↔ invoice ↔ receipt.
- Tax ledger ↔ return/filing ↔ payment.
- FX conversion ↔ settlement/revaluation.
- Source event ↔ posting event ↔ ledger transaction/entries.

Daily process: ingest source evidence, match references/amount/currency/timing, identify partial/duplicate/missing/fee/FX/reversal items, create owned exceptions and prevent close while material exceptions remain.

Period close: establish cutoff; reconcile subledgers and statements; review accruals, deferred revenue, receivables/payables and FX; review tax liabilities; investigate suspense/exceptions; obtain approvals; lock period; retain close package. Reopening requires approval and reason.

## 17. Financial automation and event processing

Each event records unique ID, source/version, entity/organisation, currency, amount/direction, event/accounting date, contract/invoice/payment reference, idempotency/correlation IDs, authorised producer, approval policy, posting outcome and retry/exception state.

Processing: validate source and tenant/entity; check legal activation flags; verify evidence and idempotency; derive treatment from approved posting rules; draft journal/tax dimensions; apply approval and segregation; post immutable balanced journal; publish durable outbox event; reconcile external statement; quarantine discrepancies.

Use at-least-once delivery with idempotent consumers. Failed posting enters monitored dead-letter queue; replay is safe and audited. Do not claim exactly-once transport.

## 18. Existing KRIM schema evidence and read-only snapshot

Read-only inspection of production and staging on 1 Dec 2026 identified matching finance-related table families and column shapes in the inspected scope:
- Financial accounts and transactions.
- Ledger accounts, transactions and entries.
- Accounting account mappings, periods and posting rules.
- Posting events, dead-letter queue and monitoring alerts.
- Approval policies, requests and approval events.
- Reconciliations, exceptions and exception events.
- Invoices, invoice items and payment applications.
- Customer billing profiles and payment terms.
- Payment capability registry and tax rules.
- Legacy payments, payment orders, payment webhook events, partner payouts, revenue ledger and shipment financials.

### Selected row counts
| Table | Production | Staging |
|---|---:|---:|
| krim_financial_accounts | 0 | 0 |
| krim_financial_transactions | 1 | 0 |
| krim_ledger_accounts | 14 | 0 |
| krim_ledger_transactions | 0 | 0 |
| krim_ledger_entries | 0 | 0 |
| krim_invoices | 0 | 0 |
| krim_invoice_items | 0 | 0 |
| krim_financial_reconciliations | 0 | 0 |
| krim_financial_reconciliation_exceptions | 0 | 0 |
| krim_financial_approval_requests | 0 | 0 |
| krim_payment_capability_registry | 45 | 0 |
| krim_tax_rules | 0 | 0 |
| payments | 4 | 0 |
| payment_orders | 6 | 0 |
| payment_webhook_events | 10 | 0 |
| partner_payouts | 1 | 0 |
| revenue_ledger | 1 | 0 |
| shipment_financials | 1 | 0 |

Counts are a point-in-time inventory, not proof that records are valid, integrations work or money was collected/paid. No transaction payloads or personal/financial details were read.

### Observations and gaps
- Staging has zero rows in the selected finance tables; do not copy production financial data wholesale.
- Production has legacy payment/payout/revenue records. Their existence is not permission to use them. Audit callers, Edge Functions, triggers, RLS, grants, provider endpoints and UI references before disabling/changing anything.
- Forty-five production payment capability rows do not establish merchant eligibility, provider activation, checkout or settlement approval.
- Fourteen ledger account rows without posted ledger transactions/entries do not prove a working double-entry accounting system.
- One financial transaction row does not prove a completed/reconciled transaction.
- Legacy shipment-financial fields include customer amount, partner cost, platform margin and payout status; they must not drive current marketplace fund collection or be treated as KRIM revenue.
- This read-only audit did not verify RLS correctness, grants, triggers, privileged functions, Edge Function behaviour, credential state, bank connections, tax logic or end-to-end accounting.
- Earlier audits found divergent production/staging migration histories and security findings. Reconcile schema/migrations before DDL or seeding. No blind db push, migration-ledger rewrite or production data copy.

## 19. Implementation sequence

**Phase 1 — Financial safety audit:** map payment/order/payout/revenue UI, APIs, Edge Functions, triggers, webhook handlers, policies and provider credentials. Classify each as KRIM own revenue, provider-direct, legacy marketplace or unknown. Any disablement/removal requires impact analysis and approval.

**Phase 2 — Legal entity and policy:** confirm legal entity, business bank account, tax registrations, permitted supplies, invoice obligations, accounting method, fiscal calendar, functional currency and CA-approved treatment.

**Phase 3 — Synthetic ledger proof:** isolated staging only; define chart of accounts, balanced journal, reversal, period lock, idempotency, approvals and tenant isolation. Use synthetic data; verify trial balance and rebuild/reconciliation.

**Phase 4 — KRIM own-revenue pilot:** only after legal/bank/provider approval, pilot one low-risk SaaS or implementation fee. Reconcile invoice, provider, bank credit, fees, tax and ledger. Exclude freight.

**Phase 5 — Receivables/payables/close:** add invoices, vendor bills, expenses, approvals, bank statement import and monthly close; run parallel reconciliation before reliance.

**Phase 6 — Multi-currency/tax packs:** add one jurisdiction at a time with qualified review, source evidence and statutory validation.

**Phase 7 — Treasury automation:** add bank APIs and cash forecasting; retain human approval for money movement. Integrate ERP/accounting systems only when ownership and controls are clear.

**Phase 8 — Optional regulated model review:** if KRIM ever proposes collecting/settling provider funds, stop and obtain specialist legal, regulatory, tax, bank and provider approval for each market. Redesign contracts, entity roles, safeguarding, custody, AML/KYC, consumer protection, chargebacks, FX, settlement and audit. This is a separate business model, not a feature toggle.

## 20. Mandatory acceptance tests

1. Legal entity and functional currency are explicit for each ledger.
2. Tenant cannot read or modify another organisation's finance data.
3. Finance user cannot self-approve restricted transactions.
4. Maker and checker are distinct where required.
5. Posted journals balance and cannot be edited/deleted.
6. Correction creates linked reversal/adjustment.
7. Duplicate source event cannot duplicate posting.
8. Retry and dead-letter replay are idempotent.
9. Fiscal period lock blocks unauthorised backdated posting.
10. Subledger totals reconcile to general ledger.
11. Invoice number uniqueness and local sequence are enforced.
12. Supplier tax identity and customer billing details are validated.
13. Tax rules are effective-dated, sourced and jurisdiction-specific.
14. GST eligibility is not inferred from application rejection or turnover alone.
15. Credit note links to original invoice and preserves audit.
16. Revenue recognition follows contract/service policy, not booking value.
17. Freight GMV is excluded from KRIM revenue unless an approved legal/accounting role change occurs.
18. Provider direct payments cannot create KRIM custody or payout liabilities.
19. KRIM SaaS invoice and receipt reconcile to bank/provider settlement.
20. Webhook signature, replay window and idempotency are enforced.
21. Client cannot set payment status to paid without trusted evidence.
22. Refund requires policy, evidence and approval.
23. Provider eligibility is verified for entity, country, currency and product.
24. Registry row alone cannot enable checkout.
25. Payment UI does not expose secrets or store card security codes.
26. Settlement amount, fee, FX and bank credit reconcile.
27. Bank account change requires out-of-band verification and dual approval.
28. Bank transfer requires maker-checker and policy limits.
29. No unattended autonomous money movement occurs.
30. Bank statement import detects duplicate transactions.
31. Partial payment, overpayment and allocation are correct.
32. Receivable aging distinguishes billed, recognised, collected and overdue.
33. Payable requires verified vendor, valid invoice and service evidence.
34. Multi-currency preserves original amount and FX source/time.
35. Realised and unrealised FX differences are distinct.
36. Subscription billing honours price, cadence, consent, renewal and cancellation.
37. Dunning does not misrepresent status or withhold required records.
38. Tax return totals reconcile to ledger and invoices.
39. Expense/budget changes preserve approval history.
40. Cash forecast distinguishes actual cash from expected receipts/payments.
41. Reconciliation exception has owner, reason, evidence and resolution history.
42. Period close cannot complete with material unresolved exceptions.
43. Financial export is permissioned, audited and minimised.
44. AI cannot post journals, approve payments, change bank details or file tax.
45. Production/staging secrets and financial records remain isolated.
46. Legacy payment/payout routes are blocked from the current no-collection model.
47. No partner payout executes under the current direct-payment model.
48. Emergency stop disables execution while preserving evidence.

## 21. Immediate next actions

1. Map every financial UI, API, Edge Function, trigger and provider endpoint to tables and business model.
2. Confirm no legacy payment/payout route can collect or settle partner freight.
3. Obtain CA/legal review of India service-fee, GST, invoice, e-commerce/agency and banking position.
4. Confirm KRIM business bank account and permitted receipts before paid pilot.
5. Define synthetic staging-only double-entry proof and cross-tenant tests.
6. Reconcile production/staging schema and migration history before structural work.
7. Validate posting, reconciliation and approval architecture before automation.
8. Pilot only KRIM's own approved SaaS/service fee; never mix provider freight.
9. Add global tax/payment capability one jurisdiction at a time after evidence.

## 22. Change record

Documentation-only proposal. Database inspection was read-only. No financial record, payment, invoice, ledger entry, tax rule, approval, bank account, provider connection, credential, payment endpoint, webhook, payout, schema, migration, production setting or deployment was changed.
