# KRIM Global Customer, Shipper & Enterprise Buyer Operations
**Package P — 1 December 2026**

Status: global product and operating architecture proposal. This document does not establish live customer acquisition, operational readiness, legal clearance, provider capacity, shipment completion or revenue.

## 1. Executive direction

KRIM's customer ecosystem serves individuals and businesses that need to discover, compare, procure, coordinate, manage and understand logistics services across borders and transport modes.

Build one coherent customer journey across individuals and occasional shippers; SMEs and recurring shippers; importers, exporters, manufacturers, distributors and retailers; enterprise procurement and supply-chain teams; and developers/integrators using approved APIs.

Global by design means supporting international identity, addresses, languages, currencies, time zones, units, documents and multi-leg movements from the foundations. It does not mean every route, provider, currency settlement or country is currently available. Each service and corridor must pass activation gates.

The customer promise is clarity and control: know who provides each service, what is included, what it costs, what remains uncertain, what happens next and whom to contact when an exception occurs.

## 2. Customer segments and jobs to be done

### Individuals and occasional shippers
- Understand whether KRIM serves their origin, destination and cargo.
- Submit a clear service request without repeated data entry.
- Compare provider responses and material terms.
- Know the provider responsible for fulfilment and how to contact them.
- Receive shipment milestones, delay and delivery notifications.
- Access documents, history, support and dispute pathways.

### SME and recurring shippers
- Save verified business profiles, locations, contacts and shipment preferences.
- Reuse templates and recurring lanes.
- Request multiple quotes and compare like-for-like terms.
- Manage bookings, documents, shipment events and exceptions.
- Track service-provider performance and recurring spend.
- Delegate tasks to authorised colleagues.

### Enterprise procurement and supply-chain teams
- Manage multiple legal entities, business units, facilities, users and countries.
- Configure role-based access, approval thresholds and procurement policies.
- Source providers through approved supplier panels.
- Compare total cost, service, compliance, capacity and risk.
- Integrate ERP, TMS, WMS, procurement, EDI and reporting systems.
- Maintain audit trails, contracts, spend visibility and business continuity.

### Developers and platform integrators
- Discover documented APIs, event subscriptions and sandbox tools.
- Use scoped credentials, idempotency and versioned schemas.
- Monitor usage, errors, webhooks and data access.
- Operate within published data, privacy and rate-limit rules.

## 3. Customer identity, organisation and account model

Keep person identity distinct from customer organisation and shipment party.

Canonical concepts:
- Person / authenticated user.
- Customer organisation and legal entity.
- Organisation membership and role.
- Business unit, department and cost centre.
- Billing/contact profile where applicable.
- Shipper, consignee, notify party, payer and other shipment parties.
- Facility, pickup and delivery address.
- Contract, procurement policy and approval delegation.
- User preference, communication channel and consent record.
- Customer support relationship and case history.

A person may belong to multiple organisations and legal entities. Every action must occur in an explicit active organisation context, validated server-side from current membership and permission. Never trust an organisation ID supplied by the browser as proof of access.

Use stable immutable identifiers. Emails, phone numbers, display names and addresses can change and must not serve as primary keys. Verify contact channels and preserve audit history for material changes.

## 4. Customer lifecycle

Recommended lifecycle:
1. Anonymous visitor — public information and honest route/service coverage disclosures.
2. Enquiry — submits a limited request with clear privacy notice.
3. Registered — creates account and verifies required contact method.
4. Organisation setup — creates or joins a customer organisation.
5. Profile ready — adds authorised contacts, addresses and relevant business information.
6. Qualified demand — submits a complete request within a supported service scope.
7. Quote review — receives and compares provider offers with explicit terms and expiry.
8. Booking requested — customer asks provider to accept/confirm the offer.
9. Provider-confirmed — direct provider acceptance is recorded under the approved model.
10. In execution — customer sees authorised shipment/leg milestones and exceptions.
11. Completed — delivery evidence and final status available subject to permissions.
12. Repeat / retained — customer reuses workflows, templates and approved suppliers.
13. Restricted / closed — access, data retention and active-work continuity handled.

Track state transitions, responsible actor, timestamps, reasons, notifications and audit references. A website visit, sign-up or quote request is not a shipment or revenue event.

## 5. Acquisition and demand generation

Use a trust-led acquisition system:
- Clear global homepage and service/market availability pages.
- Search content answering real shipping and procurement questions without claiming unsupported coverage.
- Partner-led referrals with transparent attribution and disclosure.
- Direct outreach to shippers, importers/exporters, manufacturers, retailers and enterprise procurement teams.
- Industry associations, trade events, local business networks and logistics communities.
- Useful tools such as route enquiry, shipment planning checklist and document checklist, with clear limitations.
- Customer referrals based on genuine service experience and transparent terms.
- Case studies only with verified outcomes and permission.

Acquisition funnel:
Reach → relevant visit → qualified enquiry → account/organisation setup → complete request → provider response → accepted quote → confirmed service → completed fulfilment → repeat usage → referral/expansion.

Measure each stage and segment by channel, country, service, route and customer type. Avoid vanity metrics. Do not purchase scraped personal data, send unsolicited bulk messages, fabricate reviews, claim guaranteed savings or publish unverified shipment case studies. Respect local marketing, privacy, cookies and electronic communications laws.

## 6. Service discovery and availability disclosure

Discovery must be grounded in current server-authoritative activation data.

For every service result show:
- What the service includes and excludes.
- Actual service provider identity as appropriate.
- Origin/destination and eligible cargo.
- Mode, handling restrictions and service level.
- Quote basis, currency, taxes/charges and exclusions.
- Estimated schedule and confidence/assumptions.
- Capacity state: indicative, provider-declared, checked, confirmed or unavailable.
- Required documents and customer responsibilities.
- Insurance/liability summary and applicable contract link.
- Quote validity and provider response deadline.
- Who contracts with whom and who receives payment.

Do not display “available worldwide” merely because the UI or country selector supports a location. A configured market, active market row, provider directory listing or route record is not enough to activate a bookable service. Verify provider, capability, capacity, commercial terms, legal jurisdiction, support and corridor controls at enquiry/booking time.

## 7. Quote and comparison experience

Customer request capture should collect the minimum information needed for a meaningful provider response:
- Origin and destination addresses/locations.
- Pickup/delivery date or acceptable window and timezone.
- Cargo description, package count, weight, dimensions and units.
- Commodity and handling requirements, including regulated cargo disclosures.
- Transport mode/service preference where known.
- Customs/import/export details where relevant.
- Special handling, temperature, insurance and delivery requirements.
- Contact and organisation authority.
- Supporting documents only when necessary.

Validation should explain missing or inconsistent information. Preserve source units and normalised values. Do not silently infer hazardous status, customs classification, insurance value or legal declarations.

Compare quotes on a like-for-like basis: provider identity and capability eligibility; exact leg(s), service scope and exclusions; base rate, accessorials, taxes and other charges; currency, FX assumptions and validity; transit estimate and service commitments; capacity confirmation state; insurance/liability and claims terms; cancellation, amendment and detention/storage terms; required customer actions and documents.

Do not rank only by cheapest price or commission. Distinguish estimated charges from fixed/confirmed charges and show assumptions. Sponsored placement must be disclosed and must never bypass provider eligibility or customer safety filters.

## 8. Booking and contract handoff

Under the current India-first model pending qualified CA/legal clearance:
- Customer and provider negotiate, contract and transact directly.
- Customer pays the provider directly.
- KRIM does not collect, pool, hold, route or settle provider freight funds.
- KRIM does not issue provider freight invoices or represent itself as freight principal by default.
- Any KRIM referral, marketing or coordination fee must be a separate genuine service, with legal/tax review of the actual arrangement.
- KRIM SaaS, implementation and integration fees are separate from provider freight value.
- Provider freight value/GMV is not KRIM revenue.
- GST application rejection does not establish exemption or permission to operate a particular marketplace model.

The system should capture the provider offer, customer acceptance, provider confirmation, exact legal parties, price version, terms, timestamp and evidence. A booking request must not be represented as provider-confirmed until the provider accepts through an authorised process.

Prevent duplicate submissions using idempotency keys and server-side transaction boundaries. Preserve amendments and cancellations as events rather than overwriting history. Define when a quote expires, when provider capacity is reconfirmed and how customer changes affect the offer.

## 9. Shipment visibility and customer control

Provide one understandable journey across multiple legs:
- Shipment overview and reference.
- Leg-by-leg provider and custody responsibility.
- Planned and actual pickup/delivery windows.
- Milestone history with source, timestamp and timezone.
- Tracking freshness and last-updated status.
- Document and proof-of-delivery access.
- Exceptions, delay reasons and next action.
- Customer tasks and missing information.
- Support contact and escalation status.

Differentiate estimated, provider-reported, device-derived, system-generated and verified events. Do not label GPS or carrier feed data as verified delivery proof. Show stale data honestly. Public tracking references must expose only minimum authorised information and must not reveal personal addresses, identity documents, commercial rates or internal notes.

For multimodal shipments, preserve leg ownership, handoff events, provider identities and responsibility at each stage. A single tracking status must not hide a delayed or unconfirmed leg.

## 10. Customer workspace

Core workspace modules:
- Overview and next actions.
- Enquiries and quote comparisons.
- Booking requests and confirmations.
- Active shipments and leg timelines.
- Documents and evidence.
- Saved addresses, contacts and shipment templates.
- Organisation users, roles and approvals.
- Supplier/provider preferences and contract references.
- Notifications and communication history.
- Support cases, disputes and claims.
- Spend and service analytics where records justify it.
- Integration/API settings for authorised enterprise admins.
- Account, privacy, data export and closure controls.

Use progressive disclosure so occasional users are not overwhelmed by enterprise features. Keep mobile workflows usable, accessible and resilient on slower networks. Maintain KRIM's homepage identity and blue/white design system, consistent navigation and global language support.

## 11. Enterprise procurement and governance

Enterprise capabilities may include multiple legal entities, countries, business units and locations; procurement categories and approved provider panels; contract and rate-card references with version/effective dates; quote thresholds and multi-level approval chains; cost centres, purchase order references and budget checks; user roles, segregation of duties and delegated authority; audit export and retention controls; ERP/TMS/WMS/procurement integration; consolidated reporting with entity/currency/timezone filters.

Do not claim a purchase order is a provider contract or that an internal approval reserves carrier capacity. Approval policies must be explicit, versioned and enforced server-side. Financial approval does not enable KRIM to collect or settle provider freight payments.

## 12. Customer notifications and communication history

Notifications are mandatory across the customer journey.

Essential service, security, account, booking, shipment, delay, cancellation, document, delivery and dispute notifications must not be silently disabled where needed for safety, service delivery, security or legal obligations. Marketing communications must be separate, consent-based where required, and independently configurable.

Required architecture:
- Domain event generated by authoritative workflow transaction.
- Durable in-app notification record and customer-visible history.
- Delivery outbox with idempotent event identity.
- Channel-specific delivery attempts and states.
- Retry with bounded backoff and dead-letter/exception queue.
- Provider response and failure reason.
- Preference/consent evaluation by notification category and jurisdiction.
- Template version, locale and time zone.
- Audit trail and support replay controls.

A booking-created event must create an in-app notification/history record, not merely attempt an email. Email, SMS, push and WhatsApp are separate channel deliveries; failure in one channel must not erase the in-app record. Avoid duplicate messages during retries. Never include sensitive documents or full personal data in notification payloads.

Channels can include in-app, email, SMS, push and WhatsApp only when provider, user permission, jurisdiction and operational status permit. Marketing consent must not be bundled with essential operational notifications.

## 13. Customer support, service recovery and disputes

Support model:
- Self-service help and contextual guidance.
- Enquiry and account support.
- Quote and booking assistance.
- Shipment exception and delay response.
- Document and customs coordination support within KRIM's authorised role.
- Provider complaint and service quality escalation.
- Claims/insurance referral and evidence collection without misrepresenting KRIM as insurer or claims decision maker.
- Privacy/security/account takeover escalation.
- Enterprise account and integration support.

Each case needs customer and organisation context; related enquiry, quote, booking, shipment and leg; severity, category and impact; responsible provider and KRIM owner; first response and next update target; evidence and communication history; resolution, root cause and customer confirmation where appropriate; escalation and appeal route.

Define service targets only when staffing and provider agreements support them. Do not advertise 24/7 support unless staffed and monitored. Keep support access least-privilege, time-limited and audited; mask sensitive documents by default.

## 14. Retention, trust and customer success

Retention should come from measurable operational value: faster, clearer quote procurement; fewer repeated data-entry steps; more reliable shipment updates; better document completeness; faster exception resolution; transparent provider terms and performance; reusable workflows and integrations; exportable customer records and fair account closure.

Customer success practices include guided first request and first completed shipment; clear onboarding checklist; follow-up after meaningful milestones; recurring-lane and template support; proactive document/expiry reminders where relevant; periodic business reviews for enterprise accounts; churn and inactivity interviews; data export and cancellation without dark patterns.

Do not trap customers through inaccessible data, hidden cancellation, opaque fees or disabled essential records. Avoid aggressive upselling during an unresolved shipment exception.

## 15. Privacy, security and accessibility

- Collect only information required for a clear purpose.
- Classify contact, identity, shipment, cargo, customs, financial and location data.
- Provide clear privacy notices and lawful processing/retention rules by jurisdiction.
- Use tenant-scoped RLS and server-side authorisation on every record and action.
- Protect private shipment documents and proof of delivery.
- Require MFA/step-up for enterprise admins, privileged exports and sensitive account changes.
- Log access to sensitive records and support impersonation.
- Support correction, access, portability, retention and deletion/legal hold as applicable.
- Do not expose shipment details through predictable IDs.
- Provide accessible keyboard, screen-reader, contrast, zoom and touch-target support.
- Localise dates, number formats, currencies, units, addresses and languages; preserve canonical values and timezone provenance.
- AI can help classify, summarise or draft but cannot autonomously make customs declarations, accept quotes, change contracts, approve claims or move money.

## 16. Customer data and analytics

Core metrics: qualified enquiries by segment, market, service and route; request completion and abandonment; provider response rate/time; quote comparability and acceptance; provider confirmation rate; completed shipments and repeat usage; on-time milestones and event freshness; exception rate, severity and resolution time; notification in-app creation and channel delivery success; customer satisfaction and complaint rate; cohort retention, churn and expansion; enterprise adoption and integration reliability.

Financial metrics must distinguish provider freight value, KRIM recognised revenue, cash collected, accounts receivable, refunds and taxes. Never treat enquiry count, booking request, provider freight value or uncollected commission as KRIM revenue.

Use minimum necessary data, role-scoped analytics and aggregated reporting where possible. Do not train models on customer data without appropriate rights, transparency and controls.

## 17. Existing KRIM customer ecosystem evidence boundary

Prior project records:
- Customer route inventory was expanded to a 72-page scope, excluding review directory; an earlier deduplicated baseline was 64 pages. The 72-page scope is the more recent working inventory, but it is not a current runtime quality certification.
- Customer journey requirements include in-app notifications with history, delivery states and retry handling; email/push delivery has not been fully verified.
- Customer booking-created events should create durable in-app notification records.
- Earlier read-only schema audits identified structures for booking requests, booking legs/events/conversions, shipments/legs, notification outbox/deliveries/preferences. Presence of these tables does not prove end-to-end functionality, RLS correctness, delivery reliability or customer-facing readiness.
- Existing customer UI must preserve KRIM's homepage master identity, blue/white palette, clear navigation, language support and mobile responsiveness.

No customer account, booking, quote, shipment, notification, contract, price or payment was created or changed by this document.

## 18. Phased implementation

### Phase 1 — Journey and data audit
- Map all 72 customer pages to real user journeys and canonical routes.
- Identify duplicate/legacy routes and shared components.
- Map database readers/writers, RLS policies, Edge Functions and notification event flows.
- Identify customer organisation and shipment-party ownership.
- Verify current public/staging route behaviour without exposing production data.

### Phase 2 — Customer identity and first request
- Synthetic customer and multi-organisation accounts.
- Secure organisation context and membership management.
- Profile, address and cargo request validation.
- Clear supported-service and route availability disclosure.
- Accessibility and mobile journey tests.

### Phase 3 — Quote and provider handoff
- Quote comparison with complete terms and expiry.
- Provider response and customer acceptance workflow.
- Direct provider contracting/payment under current model.
- Idempotent booking request and provider confirmation.
- Durable in-app notification creation and history.

### Phase 4 — Shipment and support
- Leg-by-leg shipment timeline and evidence.
- Exception and customer task handling.
- Support case and dispute workflow.
- Document access, privacy and retention controls.
- Notification retry, delivery and dead-letter handling.

### Phase 5 — Enterprise and integrations
- Multi-entity procurement and approvals.
- Supplier panels and spend visibility.
- API/EDI/ERP integrations.
- Enterprise reporting and audit exports.
- Localised enterprise onboarding.

### Phase 6 — Retention and global expansion
- Cohort-based customer success and repeat-lane tools.
- Add services/markets only after provider and market activation gates.
- Country-specific privacy, tax, contract and support readiness.
- Measure economics and service quality before scaling acquisition spend.

## 19. Mandatory acceptance tests

1. Customer A cannot read Customer B's organisation, quote, booking, shipment, document or support case.
2. A user belonging to multiple organisations cannot cross contexts without active membership and permission.
3. A customer cannot view another organisation's confidential quote or contract.
4. Booking requests are idempotent and do not create duplicates on retry.
5. Booking request is not shown as provider-confirmed before authorised provider acceptance.
6. Quote acceptance validates provider, capability, exact leg, price version and expiry.
7. Unsupported country/service/corridor cannot be booked by manipulating client requests.
8. Market active status alone cannot bypass blocked operational activation controls.
9. Shipment events show source, timestamp, timezone and freshness.
10. Public tracking exposes only permitted fields for an unguessable secure reference.
11. Private documents and POD are inaccessible to unauthorised users and public CDN.
12. Essential booking/shipment/security event creates an in-app notification record.
13. Notification retries do not duplicate in-app records or external messages.
14. Failed email/push delivery does not delete in-app history.
15. Marketing opt-out does not suppress essential security or service notifications.
16. Consent and channel preferences are enforced by category and jurisdiction.
17. Support users have limited, audited, time-bound access.
18. Enterprise approval thresholds and segregation of duties are enforced server-side.
19. Customer export and account closure preserve legal holds and active shipment continuity.
20. KRIM does not collect or settle provider freight money under the current model.
21. Provider freight value/GMV is never counted as KRIM revenue.
22. AI-generated summaries or suggestions cannot accept quotes, declare customs data or approve claims.
23. Locale formatting never changes canonical currency, units or event timestamps.
24. Staging preview access cannot grant production customer or admin access.

## 20. Prioritised implementation register

| Priority | Work | Required evidence |
|---|---|---|
| Critical | Customer tenant isolation and org context | Synthetic multi-customer runtime tests |
| Critical | Booking/quote transaction integrity | API tests for idempotency, concurrency and provider confirmation |
| Critical | Service/corridor activation | Server-side blocked-route negative tests |
| Critical | Durable in-app notifications | Event-to-record tests and retry/deduplication evidence |
| Critical | Shipment/document privacy | Cross-tenant RLS and storage tests |
| High | 72-page route and journey map | Page inventory with owner, canonical route and acceptance criteria |
| High | Quote comparison and terms | Complete pricing/exclusions/validity tests |
| High | Multi-leg shipment timeline | Leg ownership, custody and event provenance tests |
| High | Customer support workflow | Case lifecycle, access and escalation tests |
| High | Privacy and data lifecycle | Export, correction, retention and closure tests |
| Medium | Enterprise procurement | Approval/PO/contract separation tests |
| Medium | Customer success analytics | Cohort and attribution validation |
| Medium | Acquisition measurement | Channel attribution, consent and qualified-demand metrics |

## 21. Immediate next actions

1. Audit all 72 customer pages and map each to a canonical journey, route, data source, permission and test.
2. Trace one complete synthetic journey: customer registration → organisation selection → service request → provider quote → customer acceptance → provider confirmation → shipment creation → in-app notification → shipment event → delivery evidence → closure.
3. Test tenant isolation with two synthetic customers and two organisations.
4. Validate notification outbox, delivery history, retry and deduplication paths.
5. Test unsupported market/corridor blocking at the API/database boundary.
6. Review existing customer booking and notification PRs; require automated tests and staging evidence before merge.
7. Only after provider/legal activation gates, invite real customers to a narrow, clearly disclosed pilot.

## 22. Change record

This package creates a documentation proposal only. No customer account, quote, booking, shipment, notification, payment, contract, market activation, database row/schema, Auth setting, Storage policy, provider status, production code or deployment was changed.
