# P0-B2p — KRIM operational activation roadmap
**Date:** 2026-12-04  
**Baseline:** `staging/owner-admin-url-fix`. This is a planning artifact, not a release approval.  
**Purpose:** Turn the verified P0 audit findings into one dependency-ordered path from authenticated customer request to fulfilled provider service and separately earned KRIM income.

## Executive decision
Do not add more public pages or activate payments first. KRIM's highest-value next work is to make one narrow, auditable operating loop work in staging:

**verified customer → valid shipment request → eligible partner opportunity → partner quote → customer quote → provider acceptance → customer acceptance → authorized driver assignment → verified delivery evidence → provider-direct settlement → separately contracted KRIM fee and invoice.**

Only activate a route and service combination after the entire loop passes controlled staging tests and its provider capacity, commercial terms, support owner and compliance evidence are verified. Global brand positioning can remain global; operational availability must be route-by-route and evidence-based.

## Priority order and dependencies

| Order | Work package | Main dependency | Exit evidence |
|---|---|---|---|
| P0-1 | Customer identity, consent, role routing and workspace provisioning | PRs #291 and #293; legal publication gate | Confirmed-email signup, consent event, MFA, one correct customer workspace, safe retries, no role escalation |
| P0-2 | Route/service activation and customer shipment intake | P0-1; approved locations, markets, corridors, modes, controls and rate data | Synthetic customer creates exactly one owned request; rejected route creates none |
| P0-3 | Canonical request/quote/shipment lineage and idempotent quote engine | P0-2; P0-B2g architecture; audits #301–#307 | One typed source per run, canonical pricing result, one finalization receipt, durable request↔shipment↔quote↔payment references |
| P0-4 | Live partner sourcing and quote submission | P0-3; verified partner organization, service coverage, eligibility, commercial terms | Partner sees only its invitations; submits one idempotent quote; customer sees only eligible offers |
| P0-5 | Customer quote acceptance and provider commitment | P0-3/P0-4; acceptance-policy review | Partner acceptance and customer acceptance are separate, authorized and auditable; no false booking confirmation |
| P0-6 | Driver dispatch, milestones and POD | P0-5; exact shipment-leg authorization and capacity reservation | Driver sees only assigned leg; milestone and evidence submissions pass ownership checks; POD reviewed before delivery completion |
| P0-7 | Customer/provider communication and exception handling | P0-3 through P0-6; outbox, provider readiness, worker lease model | Durable queued notifications, idempotent delivery, retry/dead-letter evidence and exception escalation |
| P0-8 | Invoice, fee assessment, ledger and reconciliation | P0-5/P0-6; signed agreements, legal/tax/bank readiness | Correctly linked invoice, tax treatment, receivable/payment, ledger postings and completed reconciliation |
| P0-9 | Controlled route launch | All above | Release checklist signed, monitored route, support ownership, rollback and evidence archive |

## Detailed work packages

### P0-1 — Close customer identity and consent
1. Review PR #291 workspace-role routing and PR #293 customer provisioning against the current base branch.
2. Regenerate PR #293's provisional migration with Supabase CLI in a proper CLI environment; do not merge or apply the provisional migration as-is.
3. Resolve function deployment order: secure workspace route and provisioning Edge Function must be deployed to staging before the updated login flow can pass integration tests.
4. Verify Auth email-confirmation settings, allowed redirect URLs, MFA enrollment/assurance requirements and recovery paths.
5. Obtain legal review and publish controlled Terms/Privacy versions before treating signup consent as final legal evidence.
6. Test confirmed and unconfirmed email, repeated signup/login, missing consent, forged user/role/org fields, conflicting memberships, concurrent provisioning, MFA AAL1/AAL2 and account recovery.
**Stop condition:** Any uncertain role, membership, consent, legal version or identity must fail closed without opening a workspace.

### P0-2 — Prove one route, not global coverage by assumption
1. Pick one route only after confirming an actual carrier/provider is willing and able to serve it.
2. Verify origin/destination place records, market mapping, corridor, transport mode, service tier, compliance requirements and rate-card evidence.
3. Require human approval for route, provider capability, service terms and customer-facing availability.
4. Use synthetic staging accounts and test shipment request creation, duplicate retries, unauthorized organization access and inactive/unsupported corridors.
5. Keep the public wording accurate: global network ambition, progressive verified coverage; never imply an inactive route is bookable.

### P0-3 — Repair the quote and booking data model before connecting more UI
The audits identified a material polymorphic-ID problem: quote orchestration's shared `booking_request_id` is written from two different request tables, while the finalizer assumes one source. A numeric collision could associate a run with the wrong request.
1. Introduce explicit typed source relationships (separate FK columns and a CHECK that exactly one source is populated).
2. Reject unsupported legacy source types in the new customer-service finalizer until a dedicated adapter exists.
3. Add a canonical quote-finalization receipt uniquely keyed by orchestration run, with real FKs to pricing calculation, shipment, quote and version.
4. Add a unique link from pricing calculation to orchestration run after inventorying every writer.
5. Preserve transaction locks and make retries return the canonical existing calculation/finalization result; fail closed on mismatches.
6. Persist stable request↔shipment↔quote links and reconcile consumers before deprecating JSON-only result fields.
7. Trace every frontend, Edge Function, SQL and scheduled caller; preserve distinct customer acceptance and partner-award policies.
8. Link payment orders/payments to the exact accepted quote and contract; never infer links from shipment, amount or timestamp.
**Stop condition:** No quote worker, partner invitations, checkout or production migration until typed lineage, idempotency, compatibility and rollback are reviewed.

### P0-4 — Replace partner quote previews with real organization-scoped operations
1. Preserve the existing partner workspace authentication and organization checks.
2. Build an invitation/opportunity inbox backed by server-authorized rows and explicit partner eligibility, capability, service coverage, validity and expiry.
3. Build server-side quote submission with amount/currency, validity, service scope, exclusions, capacity/availability and immutable audit evidence.
4. Replace hard-coded quote history with RLS-scoped live reads.
5. Test cross-organization data isolation, forged opportunity IDs, duplicate submission, expired invitation, partner suspension and quote revision.
6. Keep manual email/referral fallback clearly labelled until automated sourcing and notification workers are proven.

### P0-5 — Make quote acceptance semantics explicit
1. Keep partner quote submission, partner acceptance of an assignment offer, customer quote acceptance and final shipment confirmation as distinct state transitions.
2. Validate price, currency, expiry, tax treatment, provider terms and assignment acceptance server-side.
3. Use idempotency keys and durable acceptance receipts.
4. Make customer UI say exactly what happened; acceptance must not imply dispatch, delivery or payment completion.
5. Do not collapse `krim_customer_accept_quote` and `krim_accept_global_quote` until every caller and policy has been reviewed.

### P0-6 — Restore driver execution only after exact-leg controls
1. Implement exact driver assignment → partner assignment → shipment leg binding for single- and multi-leg shipments.
2. Bind dispatch authorization to active capacity reservation and current partner/driver compliance.
3. Replace the early-return milestone guard only after server-side checks and RLS are verified.
4. Bind POD object storage path and metadata to authenticated driver, assignment, partner assignment and exact shipment leg.
5. Require evidence review/verification before marking delivery complete; define rejected evidence, replacement and retention behavior.
6. Test cross-driver access, cross-assignment uploads, duplicate milestone/POD, expired assignments, revoked membership and partial multi-leg completion.
**Stop condition:** Do not enable current milestone/POD handlers by simply deleting their early returns.

### P0-7 — Notifications and workflow runtime
1. Retain existing shipment-status workflow runtime only for its verified scope.
2. Add explicit quote, partner invitation, acceptance, dispatch, delivery, invoice and exception business events with versioned payload contracts.
3. Use a transactional outbox and event-specific worker leases; do not repurpose workflow-action lease tables for quote runs.
4. Implement verified provider configuration, recipient authorization, idempotency, retry limits, dead-letter review and delivery receipts.
5. Verify cron invocation and actual provider delivery with synthetic recipients; HTTP 200 alone is not delivery proof.
6. Keep customer email and partner notifications disabled until provider configuration and opt-out/privacy handling are verified.

### P0-8 — Revenue, billing and finance
1. Start with a separately contracted referral/lead fee or a clearly scoped KRIM software/service fee; the carrier contracts with and collects freight money directly.
2. Define qualifying event, payer, fee basis, currency, tax treatment, dispute/cancellation/refund terms and invoice due date in signed agreements.
3. Build contract/fee assessment/receivable/invoice/payment/credit-note/reconciliation links and enforce idempotency.
4. Review the invoice creator's current zero-tax behavior; it is not a tax-compliant invoice engine.
5. Configure revenue allocation policies and ledger mappings only after accountant review; verify debit/credit balance, currency and tax accounts.
6. Do not interpret legacy shipment financial rows with partner_cost=0 as margin or partner settlement.
7. Audit four unprocessed historical payment webhooks using provider-side evidence and a separate approved procedure; never replay them as test data.
8. Do not enable KRIM freight collection, automatic commissions, partner payouts or SaaS subscriptions until their separate billing and legal workflows pass.
**Stop condition:** No income activation without legal/tax/bank/provider readiness, signed terms, linked invoice/payment records and a successful reconciliation.

## Staging acceptance journey
Use synthetic identities, synthetic partner organizations, test-only route/rate data and provider sandbox credentials. Capture redacted evidence for each test.

1. Customer registers with confirmed email, accepts the current published legal versions and completes required MFA.
2. Customer creates one shipment request on an approved synthetic route; retry produces the same request.
3. Eligible partner receives exactly one invitation; ineligible partner cannot see it.
4. Partner submits one quote; duplicate retry returns the same quote.
5. Customer sees the quote and all relevant terms; no other organization's data is visible.
6. Partner accepts assignment offer; customer separately accepts the exact quote.
7. One canonical finalization receipt links the source request, shipment, quote, quote version and pricing calculation.
8. Assigned driver sees only the authorized shipment leg and records allowed milestones.
9. Driver submits POD bound to that exact leg; reviewer verifies it; delivery status changes once.
10. Provider-direct freight payment remains outside KRIM in the first operating model.
11. KRIM's separately contracted fee is assessed, invoiced and paid through an approved business billing path.
12. Ledger postings balance and reconciliation completes with no unexplained exceptions.
13. Duplicate events, worker crash, timeout, webhook retry, refund, cancellation, dispute and revoked access are tested.
14. Audit logs prove actor, organization, source, time, before/after state and idempotency key without exposing secrets or unnecessary PII.

## Immediate implementation sequence after this roadmap
1. **First code tranche:** finish P0-1 staging integration and correct the provisional migration workflow. Do not start another UI expansion.
2. **Second code tranche:** implement P0-3 typed quote lineage and canonical finalization receipt, with compatibility inventory and synthetic tests.
3. **Third code tranche:** build live partner opportunity/quote backend and replace the preview-only partner pages.
4. **Fourth code tranche:** implement driver exact-leg dispatch and POD authorization, then restore the paused actions.
5. **Fifth code tranche:** event/outbox workers, invoice/revenue/ledger reconciliation, then controlled route activation.

## Explicitly out of scope until gates pass
- Merging draft PRs or deploying Edge Functions/migrations.
- Production schema changes, data writes, route/rate activation or synthetic production activity.
- Live customer/partner/driver onboarding or external shipment promises.
- KRIM freight collection, automated commission deductions, partner payouts or SaaS subscription charges.
- Replaying historical payment webhooks, sending external emails or changing cron/secrets.
- Claiming 424 pages, global branding or a populated directory proves an operational network.

## Completion definition
A single synthetic staging shipment must traverse the complete controlled journey with correct identity, typed lineage, partner quote, customer acceptance, driver authorization, verified POD, provider-direct payment boundary, separate KRIM fee invoice, balanced ledger and completed reconciliation. Every critical action must be idempotent, auditable and access-scoped. Only then should one real route be considered for a separately approved, monitored pilot.

## Safety
This document is a dependency-ordered plan based on the existing P0 audit findings. It does not authorize merges, migrations, deployments, production writes, payment activation, provider communication or real-world bookings.
