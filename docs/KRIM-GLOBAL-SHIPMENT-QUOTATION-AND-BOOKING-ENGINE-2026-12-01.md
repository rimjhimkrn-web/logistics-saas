# KRIM Global Shipment, Quotation & Booking Engine
**Package S — 1 December 2026**

Status: global product and transaction architecture proposal. This document does not certify any quote, booking, shipment, provider, route, price, payment or market as operational.

## 1. Purpose and product boundary

The Shipment, Quotation & Booking Engine is the controlled transaction layer connecting:
1. A customer or enterprise buyer's logistics requirement.
2. Eligible routes, corridors, facilities and verified provider capabilities.
3. Provider quotations and comparable service options.
4. Customer selection and contractual acceptance.
5. Provider acknowledgement and booking confirmation.
6. Creation or conversion into an operational shipment.
7. Handover to execution, tracking, documents, notifications and support.

It must be global by design, but service availability is enabled only for verified markets, corridors, capabilities and providers. A user interface, quote form, database row or successful API response is not proof that a real shipment has been booked.

KRIM currently operates under a proposed India-first lead-generation/referral/coordination model: customers contract with and pay providers directly; KRIM does not collect or hold partner freight payments, invoice partner freight, split-settle or pay out freight funds. Any separate KRIM fee requires review of the actual service, contracts, tax and legal position before charging.

## 2. Core design principles

- One authoritative lifecycle for each request, quote, booking and shipment.
- Preserve the customer's original request and every material revision.
- Never present an indicative estimate as a confirmed provider quote.
- Never present a customer selection as a confirmed booking until the provider has acknowledged it under valid terms.
- Revalidate market, corridor, provider, capability, cargo, capacity, schedule and price at the moment of acceptance.
- Keep customer, provider, carrier, driver and KRIM responsibilities explicit.
- Make multi-leg routes and handoffs first-class records.
- Make every important transition idempotent, auditable and recoverable.
- Separate operational status from payment, invoice and accounting status.
- Protect tenant, customer, provider and commercial confidentiality.
- Essential shipment/security/service notifications cannot be disabled; marketing consent remains separate.
- Humans approve legally or financially consequential exceptions; AI can assist but cannot bind parties.

## 3. Canonical transaction objects

### Customer requirement / RFQ
A versioned statement of what the customer wants moved or serviced. Includes:
- Requesting person and customer organisation.
- Origin, destination, pickup/delivery zones and required dates.
- Cargo description, commodity classification where supplied, packaging, dimensions, weight, volume, quantity and handling needs.
- Dangerous goods, temperature control, high-value, oversized or other special declarations.
- Mode preferences, service level and transit constraints.
- Customs/trade/document requirements and declared Incoterms where relevant.
- Facilities, loading/unloading equipment, access and appointment constraints.
- Required insurance or customer procurement conditions.
- Attachments, supporting evidence and consent/legal basis.
- Currency, tax jurisdiction and quote presentation preferences.
- Request owner, version, timestamps, source and audit history.

Do not infer restricted-cargo eligibility from free text alone. Require structured declarations and specialist review when appropriate.

### Route option
A candidate sequence of eligible legs, providers, facilities, schedules, handoffs and capacity states. It must reference the Package R network model and pass server-side activation checks.

### Quote
A provider-originated commercial offer or clearly labelled KRIM estimate. Each quote must identify its issuer, recipient, scope, currency, price basis, included/excluded services, surcharges, assumptions, validity, transit estimate, capacity evidence, terms reference and version.

### Booking request
A customer's request to reserve the selected service. It is not yet a confirmed booking unless the provider's required acceptance/acknowledgement has been received and validated.

### Booking confirmation
A durable record of provider acceptance, service scope, route/legs, dates, price/terms reference, responsible provider, confirmation evidence and cancellation/amendment rules.

### Shipment
The operational consignment record created after the defined booking-confirmation gate. It owns the execution lifecycle, legs, parties, events, documents, custody, exceptions and delivery evidence.

## 4. Lifecycle state machines

### Request lifecycle
Draft → Submitted → Validating → Needs information / Ineligible / Ready for sourcing → Sourcing → Quotes available → Customer reviewing → Selected → Booking requested → Converted to shipment / Cancelled / Expired / Closed.

Transitions require actor, timestamp, reason, validation result and event record. Re-submission after material changes creates a new version and invalidates affected quote comparisons where necessary.

### Quote lifecycle
Draft → Provider review → Issued → Viewed → Clarification requested → Revised / Accepted / Rejected / Withdrawn / Expired.

A revised quote is a new immutable version linked to its predecessor. Never overwrite the terms a customer previously saw or accepted. Quote acceptance is time-bound and only valid for the exact scope/version.

### Booking lifecycle
Requested → Provider pending → Provider accepted / Provider declined / More information required → Confirmed → Amendment requested → Amended / Cancellation requested → Cancelled / Completed / Disputed.

A timeout or missing provider response is not acceptance. Auto-confirmation is permitted only where a verified provider integration and written commercial agreement explicitly support it, with reliable acknowledgement evidence and idempotency.

### Shipment lifecycle
Created → Planned → Ready for pickup → Picked up → In transit → At transfer facility / Customs or inspection hold → Out for delivery → Delivered → Completed, with exception, delayed, damaged, lost, returned or cancelled branches as appropriate.

Operational events must not be collapsed into a single generic status. A shipment may have different states at consignment and leg level.

## 5. End-to-end workflow

1. Customer authenticates and selects an authorised organisation/workspace.
2. Customer creates a structured logistics request and saves a draft.
3. Server validates required fields, organisation membership, file permissions and supported service scope.
4. Network engine checks market and corridor activation, provider/capability eligibility, cargo constraints, capacity freshness, schedule feasibility and required compliance.
5. Eligible providers receive only the minimum necessary RFQ information under their access scope.
6. Providers respond with quotes or clarification requests through the provider workspace or approved integration.
7. Quote service validates provider authority, rate version, scope, validity, currency, exclusions, surcharges and capacity evidence.
8. Customer sees comparable options with transparent assumptions, source, freshness and uncertainty.
9. Customer selects an exact quote version and submits a booking request.
10. Server rechecks quote validity, price, provider status, route activation, capacity, schedules, cargo restrictions and terms.
11. Provider accepts or declines. The acceptance must bind to the exact request/quote version and terms.
12. Booking confirmation is created only after all required acknowledgements and checks succeed.
13. Shipment is created or converted exactly once, with route legs, parties, service scope and source booking references.
14. Customer, provider and authorised operations users receive in-app confirmation and the appropriate service notifications.
15. Execution systems take over for pickup, handoffs, tracking, customs, delivery, POD, claims and support.
16. All transitions, messages, documents and external acknowledgements are recorded for audit and recovery.

## 6. Quote sourcing and provider response

Provider sourcing must use the Package O verification model and Package R route/capacity eligibility:
- Only eligible verified providers receive RFQs.
- Each provider sees only the information required to quote and fulfil.
- Customer-identifying or commercially sensitive data is minimised until disclosure is necessary and authorised.
- RFQ deadlines, clarification windows and response status are explicit.
- Provider quote submission requires an authorised organisation member or authenticated integration.
- Quote changes retain full version history and reason.
- A provider cannot quote a capability, corridor, cargo or date outside its approved scope.
- Capacity declarations must show their state: indicative, declared, checked, held or committed.
- No provider quote is silently converted into a KRIM-issued offer.
- No automatic lowest-price award; selection criteria and customer procurement rules are respected.

If no eligible provider exists, return a clear unavailable/needs manual sourcing state rather than fabricating a quote or implying service coverage.

## 7. Quote comparison and customer decision

Comparison should normalise where possible:
- Provider identity and verification status.
- Route, mode, legs and transfer facilities.
- Service scope and delivery milestones.
- Total price and itemised components.
- Currency, tax basis, FX source/time where converted.
- Exclusions, surcharges, accessorials and assumptions.
- Transit estimate, schedule confidence and quote validity.
- Capacity confirmation state and timestamp.
- Insurance, liability and cancellation terms.
- Tracking, documentation and customer responsibilities.

Do not make non-equivalent offers look equivalent. Highlight missing data and non-comparable assumptions. Sponsored placement, if ever offered, must be disclosed and cannot bypass eligibility or distort the comparison.

## 8. Price, currency and quote validity

Every quote version must preserve:
- Original provider amount and currency.
- Unit and rate basis (shipment, weight, volume, pallet, container, kilometre, hour, service event or other defined unit).
- Itemised base rate and surcharges.
- Taxes, duties and third-party charges, clearly distinguished from KRIM fees.
- Included and excluded services.
- Minimum charges, free time, demurrage/detention and accessorial conditions.
- Quote issue time, validity start/end and timezone context.
- Provider rate-card/contract reference and revision.
- FX source, timestamp and calculation if a display conversion is shown.
- Approver and evidence where manual commercial override occurs.

Expired quotes cannot be accepted. Any price or scope change after acceptance requires a formal amendment and customer/provider acknowledgement. Never mutate an accepted quote in place.

## 9. Booking confirmation and provider acknowledgement

The booking confirmation gate requires:
- Correct customer organisation and authorised accepting user.
- Exact accepted request and quote versions.
- Eligible market, corridor, provider and capability at decision time.
- Provider acknowledgement from an authorised person or trusted integration.
- Capacity state sufficient for the service promised.
- Feasible schedule and route dependencies.
- Agreed price, exclusions, cancellation and amendment terms.
- Required cargo declarations and documents.
- Contracting parties and responsibility boundaries.
- Confirmation ID, timestamp, evidence source and audit event.

A customer clicking “Book”, receiving a success toast, or submitting a request does not itself prove provider acceptance. UI wording must distinguish “Request sent”, “Awaiting provider confirmation” and “Booking confirmed”.

## 10. Shipment conversion and operational handoff

On confirmed booking:
- Create the shipment once, or link to an existing shipment only through an explicit authorised conversion path.
- Link the shipment to the originating request, accepted quote and confirmed booking.
- Create ordered shipment legs from the accepted route.
- Assign responsible provider and operational parties to each leg.
- Preserve origin/destination, time windows, service scope and capacity references.
- Create required milestone and document checklists.
- Create initial in-app notifications and audit events.
- Expose only the relevant shipment view to customer/provider/driver roles.
- Hand off to execution and tracking with clear ownership.

Use a database transaction or equivalent reliable orchestration to prevent a confirmed booking without a shipment handoff record, or duplicate shipments from repeated webhook/API requests. Where cross-system atomicity is impossible, use an outbox/saga pattern with idempotent steps, retry, compensation and an operator exception queue.

## 11. Amendments, cancellation and exceptions

Amendments may affect cargo, pickup/delivery, route, provider, dates, quantity, service, price, capacity, documents or contracting terms. Every amendment:
- Creates a new version and identifies changed fields.
- Determines which prior confirmations become invalid.
- Rechecks eligibility, capacity, schedule, price and legal restrictions.
- Requires the affected parties' acceptance.
- Preserves prior values and evidence.

Cancellation must identify requester authority, cutoff, provider terms, reason, fees and downstream effects. Never mark a booking cancelled solely because a customer closed a page or a request timed out.

Exception categories include no provider response, quote expiry, capacity withdrawal, provider decline, schedule conflict, price change, cargo mismatch, missing documents, compliance hold, payment dispute between customer/provider, system outage, duplicate acknowledgement and shipment conversion failure. Each exception has owner, severity, due time, next action and audit trail.

## 12. Payments, invoicing and accounting boundary

Current KRIM operating guardrails:
- Customer and provider contract directly for freight service.
- Customer pays the provider directly under their agreed terms.
- KRIM does not collect, hold, split, escrow, settle or pay out partner freight funds.
- KRIM does not issue the provider's freight invoice or represent partner freight value as KRIM revenue.
- Any KRIM referral/marketing/coordination/SaaS/implementation fee is a separate service, contract and invoice subject to CA/legal review and applicable tax/banking requirements.
- The engine must not enable Cashfree/Razorpay freight collection, partner payout or settlement flows under this model.
- Record payment status only when supplied by an authorised party/integration and label its source; do not claim that KRIM processed payment.
- Freight GMV, provider quote value, KRIM recognised revenue, cash received and receivables remain distinct measures.

Do not activate paid booking or transaction flows until the actual business model, GST/tax position, consumer/commercial terms, invoicing, data protection and any e-commerce/agency/intermediary obligations are reviewed for the relevant jurisdiction.

## 13. Notifications and customer communication

Booking creation must create a durable in-app notification/event record with:
- Event ID and idempotency key.
- Recipient, organisation and permitted channel.
- Template and locale version.
- Created, queued, sent, delivered, failed and read timestamps where available.
- Provider response/reference ID.
- Retry count, next retry and terminal failure reason.
- User-visible history and support trace.

Essential booking, status, safety, security, disruption, cancellation and document-action notifications cannot be disabled. Marketing and promotional communications require separate consent and preferences. Email, SMS, push and WhatsApp are not considered operationally verified until provider configuration, deliverability and end-to-end tests pass. Avoid sending sensitive shipment or identity data in notification previews.

## 14. Documents and declarations

Attach documents to the correct request, quote, booking, shipment, leg or party with:
- Document type, issuer, owner, jurisdiction and validity.
- Version, issue/expiry date and verification state.
- Access classification and retention policy.
- Malware scanning and content validation.
- Immutable audit of upload, view, download, replacement and sharing.
- Secure private storage and short-lived authorised access.

Do not assume an uploaded file is authentic or legally sufficient. Customs, dangerous goods, insurance and trade documents require qualified review where applicable. Never expose one customer's or provider's documents to another tenant.

## 15. Identity, permissions and commercial confidentiality

Use organisation-scoped RBAC and resource-level checks:
- Customer requester can create/view permitted organisation requests.
- Procurement approver can approve within delegated limits.
- Finance viewer sees only authorised commercial/accounting records.
- Provider sales user sees assigned RFQs and its own quote versions.
- Provider operations user sees accepted bookings and relevant shipment details.
- KRIM sourcing/operations can access only assigned records for a documented purpose.
- Support access is time-limited, reason-coded and audited.
- Platform admin access is restricted and monitored.

The server must resolve active organisation membership and resource relationships. Never trust an organisation, provider, quote or shipment ID supplied by the browser without authorisation. Test horizontal and vertical privilege escalation, cross-tenant leakage and attachment access.

## 16. Enterprise procurement and approvals

Enterprise buyers may require:
- Approved supplier panels and restricted provider lists.
- RFQ invitation rules and competitive bidding.
- Multi-step approval thresholds by amount, service, geography or risk.
- Purchase order references and budget/cost-centre allocation.
- Contract and rate-card references.
- Incoterms and trade compliance controls.
- Quote comparison exports and audit trails.
- Delegated users and role separation.
- Multi-entity, multi-country and multi-currency workspaces.
- SSO/SCIM and ERP/TMS/WMS integrations when justified.

Approval workflows must be configurable and versioned. The person who creates a request should not bypass required procurement approvals. KRIM must not claim to be the buyer's procurement agent unless expressly contracted and legally reviewed.

## 17. API and event architecture

Core command/API concepts:
- Create/update/submit request.
- Validate and source request.
- Submit provider quote / request clarification.
- Issue quote version.
- Accept/reject quote.
- Create booking request.
- Acknowledge/decline booking.
- Confirm booking.
- Amend/cancel booking.
- Convert booking to shipment.
- Retrieve request/quote/booking/shipment timelines.

Event concepts:
RequestSubmitted, RequestValidated, RFQIssued, ProviderQuoteReceived, QuoteRevised, QuoteExpired, QuoteAccepted, BookingRequested, ProviderBookingAcknowledged, BookingConfirmed, BookingAmended, BookingCancelled, ShipmentCreated, ShipmentHandoffFailed, NotificationQueued and ExceptionRaised.

Every command needs authentication, authorisation, schema validation, idempotency, rate limiting, audit and consistent error semantics. Events need unique IDs, aggregate/version ordering, source, occurred-at and recorded-at timestamps, schema version and replay protection. Webhooks must be signed, timestamp-checked, deduplicated and retried safely.

## 18. AI and automation boundaries

AI may:
- Extract draft shipment details from user-provided documents.
- Identify missing fields and ask clarifying questions.
- Classify likely service needs for human/provider confirmation.
- Summarise provider quotes and explain differences.
- Suggest eligible options and surface uncertainty.
- Detect anomalies, stale data or conflicting schedules.
- Draft customer/provider communications.

AI must not:
- Invent provider quotes, capacity, permits or route availability.
- Approve restricted cargo or customs declarations.
- Bind customer or provider to a contract.
- Accept quotes or confirm bookings without explicit authorised action or a separately approved deterministic integration rule.
- Change price, terms, route or provider without required consent.
- Override market activation, provider eligibility, safety, insurance or legal gates.
- Process or settle freight funds under the current model.
- Conceal uncertainty or fabricate shipment status.

Log model/version, inputs/data provenance, outputs, confidence/limitations and human approvals where AI materially influences a decision.

## 19. Existing KRIM schema evidence and gaps

Prior Package J read-only audits identified these objects in both production and staging:
- `krim_booking_requests`
- `krim_booking_request_legs`
- `krim_booking_request_events`
- `krim_booking_shipment_conversions`
- `krim_quotes`
- `krim_partner_quotes`
- `krim_shipments`
- `krim_shipment_legs`
- `krim_shipment_parties`
- `krim_operational_execution_events`
- `krim_notification_outbox`
- `krim_notification_deliveries`

The presence of these tables does not prove that state transitions, RLS, transactional conversion, idempotency, provider acknowledgement, notification delivery or real booking flows work. Production and staging had schema/FK differences and divergent migration histories in the earlier audit. Reinspect exact columns, constraints, indexes, triggers, RLS policies, grants, functions, storage and callers before proposing implementation. Do not assume a table's name or row count establishes its semantics.

Known product requirement: a booking-created event must create a durable in-app notification/history record with delivery state and retry handling. Email/push delivery was not yet fully verified in the prior staging review.

## 20. Implementation sequence

### Phase 1 — Evidence audit
- Map current request, quote, booking, conversion, shipment and event tables to application pages, API routes, Edge Functions and workflows.
- Inspect RLS, grants, constraints, indexes, triggers, SECURITY DEFINER functions and cross-tenant paths.
- Trace one synthetic request through the current implementation without production writes.
- Identify duplicate/legacy workflows and canonical ownership.

### Phase 2 — Lifecycle and contract specification
- Define state machines, allowed transitions, actor authority and transition guards.
- Define quote versioning, provider acknowledgement and booking confirmation evidence.
- Define shipment conversion idempotency and failure recovery.
- Define notification event/outbox/delivery semantics.

### Phase 3 — Safe staging implementation
- Use isolated branch and reviewed migrations only after schema reconciliation.
- Use synthetic organisations, users, providers, cargo and route data.
- Implement server-side activation and eligibility checks.
- Keep production freight payment and settlement paths disabled.
- Do not weaken RLS or expose public booking writes.

### Phase 4 — End-to-end validation
- Run API and browser journeys for customer, provider, procurement approver and operations roles.
- Verify exact quote version acceptance and provider acknowledgement.
- Verify exactly-once shipment conversion under retries/concurrency.
- Verify notification history, delivery retries and failure handling.
- Test cross-tenant isolation, attachments and audit logs.

### Phase 5 — Controlled pilot readiness
- Select only a corridor with independently verified providers, capacity, commercial/legal terms and support.
- Obtain customer/provider approval for pilot scope.
- Establish incident, cancellation, dispute and stop procedures.
- Start with manual human oversight and a small volume.
- Expand only from completed, evidenced outcomes.

## 21. Mandatory acceptance tests

1. A customer cannot submit a request for an operationally blocked market/corridor as if it were bookable.
2. An active market row cannot bypass a blocked operational activation control.
3. An unverified, suspended or expired provider cannot receive an actionable RFQ or win a booking.
4. Customer organisation membership is checked server-side on every request.
5. Provider users can access only RFQs and quotes assigned to their provider organisation.
6. Customer A cannot view or infer Customer B's requests, quotes, bookings, shipments or documents.
7. A quote clearly distinguishes estimate, provider-declared and provider-confirmed status.
8. Quote versions are immutable; revisions preserve prior values and customer visibility.
9. Expired or withdrawn quote versions cannot be accepted.
10. Quote acceptance is bound to exact scope, price, currency, validity and terms version.
11. Material cargo changes trigger revalidation and affected quote invalidation.
12. Restricted cargo and missing declarations enter a safe manual-review state.
13. Route options contain ordered eligible legs, providers and feasible transfer schedules.
14. Stale or indicative capacity cannot be represented as committed.
15. Concurrent booking requests cannot oversell capacity or create duplicate holds.
16. Customer selection alone does not create a confirmed booking.
17. Booking confirmation requires valid provider acknowledgement and all required checks.
18. Duplicate provider webhooks do not create duplicate confirmations.
19. Shipment conversion creates exactly one shipment for a confirmed booking.
20. Failed conversion is retried or placed in a visible exception queue without losing the booking.
21. Amendments preserve history and require affected-party acceptance.
22. Cancellation follows authority, terms, cutoff and fee rules.
23. In-app booking notifications are durable, deduplicated and visible in history.
24. Notification failures retry safely and expose terminal failure to authorised operators.
25. Essential service/security notifications cannot be disabled; marketing preferences remain separate.
26. Email/push/WhatsApp delivery is not claimed until end-to-end verified.
27. Provider/customer payment status is source-labelled and KRIM freight collection/settlement remains disabled.
28. Quote comparison discloses exclusions, surcharges, currency, tax basis and uncertainty.
29. Procurement approval thresholds cannot be bypassed by the request creator.
30. Support/admin access is purpose-limited, time-bound where appropriate and audited.
31. AI cannot accept a quote, bind a booking, override eligibility or invent availability.
32. API/webhook commands enforce authentication, authorisation, idempotency, replay protection and rate limits.
33. A staging preview or synthetic booking cannot create or expose production records.
34. All key state transitions have actor, timestamp, reason and immutable event history.

## 22. Prioritised implementation register

| Priority | Work | Evidence required |
|---|---|---|
| Critical | Server-side market/corridor/provider eligibility | Negative API tests for blocked/ineligible cases |
| Critical | Quote versioning and validity | Immutable version and acceptance tests |
| Critical | Provider acknowledgement gate | No false booking-confirmed state |
| Critical | Booking-to-shipment conversion | Exactly-once and recovery tests |
| Critical | Tenant isolation and private documents | Multi-org role and storage tests |
| Critical | Freight payment boundary | No KRIM collection/settlement path enabled |
| High | Notification outbox/history/retries | Durable in-app and delivery-state tests |
| High | Amendment/cancellation workflows | Consent, terms and audit tests |
| High | Enterprise procurement controls | Approval and delegated-authority tests |
| High | RFQ and quote comparison | Comparable, provenance-rich offers |
| Medium | AI-assisted document and quote analysis | Human-review and no-autonomy tests |
| Medium | ERP/TMS/WMS/API integrations | Sandbox, security and reconciliation evidence |

## 23. Immediate next actions

1. Trace existing customer request, RFQ, quote, booking, shipment and notification journeys in code and staging.
2. Map all callers and state transitions to the canonical objects above.
3. Compare production/staging schemas and migration histories before any database change.
4. Build a synthetic two-customer/two-provider test matrix.
5. Test provider acknowledgement and booking-to-shipment conversion under duplicate and failed requests.
6. Verify booking-created in-app notification history, retry and terminal failure behaviour.
7. Keep all operational markets/corridors blocked until evidence and approvals pass.
8. Do not enable paid booking, freight collection, partner payouts or live customer transactions until jurisdiction-specific legal, tax, bank and operational review is complete.

## 24. Change record

This package creates a documentation proposal only. No application code, database schema/data, Auth, Storage, payment settings, provider configuration, market/corridor activation, customer transaction, booking, shipment or deployment was changed.
