# KRIM Global Partner, Carrier & Logistics Network Operations
**Package O — 1 December 2026**

Status: global operating architecture and evidence register. This is a proposal for controlled implementation, not proof that providers are verified, contracted, insured, available or legally authorised.

## 1. Executive direction

KRIM's Network is the trusted supply side of the Global Logistics Operating System. It connects independent logistics providers and specialist organisations to customer demand and to KRIM operating software.

The network must be global by design, but every service is activated at a specific level:
**provider × legal entity × capability × origin/destination × transport mode × service level × date/capacity × jurisdiction**.

A company being listed, contacted, reviewed, invited or onboarded does not establish that it can fulfil a shipment. No provider or corridor is commercially active until evidence gates are met and a responsible operator approves activation.

Build the trust, discovery, qualification, workflow and control layer. Partner with licensed, asset-heavy, locally specialised and regulated providers. Buy/integrate commodity verification, mapping, messaging, insurance and compliance services where justified. Do not try to own every truck, warehouse, customs licence or international freight capability.

## 2. Network participants and roles

The network model must distinguish:
- Road carriers and fleet operators.
- Freight forwarders and multimodal operators.
- Ocean shipping lines and authorised agents.
- Air cargo operators and authorised cargo agents.
- Rail/intermodal operators.
- Last-mile, parcel and express providers.
- Warehouses, fulfilment centres, cold-chain and bonded facilities.
- Customs brokers/authorised customs representatives.
- Port, terminal, CFS/ICD and handling providers.
- Packing, loading, survey, inspection and cargo handling providers.
- Insurance brokers/insurers and claims specialists.
- Trade finance, banking and payment partners (separate regulated roles).
- Technology, EDI, telematics, GPS and data partners.
- Local agents, network coordinators and other specialist service providers.

A single legal organisation may perform several roles, but each capability requires its own verification, contract scope, geography and permission. A company profile or generic “logistics partner” badge must never imply all capabilities.

## 3. Provider identity and organisational model

Canonical concepts:
- Provider legal entity: registered business or individual business where permitted.
- Organisation account: KRIM platform organisation identity.
- Organisation members: people and scoped roles within that organisation.
- Provider locations/facilities: verified operating sites and service locations.
- Provider capabilities: structured service and equipment offerings.
- Authorisations/licences: jurisdiction- and activity-specific evidence.
- Insurance policies: covered legal entity, activity, territory, limits and expiry.
- Commercial agreements: terms, scope, commission/referral/SaaS arrangements, service-level commitments and effective dates.
- Capacity offers: time-bounded and quantity-bounded availability.
- Performance records: attributable jobs, evidence, exceptions, disputes and verified feedback.
- Suspension/termination records: reason, decision maker, appeal and effective date.

Keep human identity separate from organisation identity. One person can represent multiple organisations, and one organisation can have multiple branches, depots, brands or operating units. Do not use a contact email or display name as the legal entity's unique identifier.

## 4. Partner lifecycle and trust states

Recommended lifecycle:
1. Discovered — identified as a potential provider; no claim of vetting.
2. Contacted — outreach sent; response status recorded.
3. Interested — provider has expressed interest.
4. Application started — organisation details submitted.
5. Submitted — required information and evidence received.
6. Identity/business review — legal entity and authorised representative checked.
7. Capability review — specific services, assets, territories and operating controls assessed.
8. Compliance review — licences, insurance, tax and jurisdictional obligations checked.
9. Commercial review — pricing model, contract and fee disclosures approved.
10. Conditional pilot — narrow service scope, controlled geography and volume; no blanket activation.
11. Verified — evidence checks passed for explicitly listed capabilities and territories.
12. Contracted — executed agreement is in force for the defined scope.
13. Active — approved service capability is available to be offered under its activation rules.
14. Restricted / suspended — new work prevented or limited; existing customer commitments handled safely.
15. Expired / offboarded — relationship or evidence ended; records retained according to policy.

Store state history, actor, timestamp, reason, evidence reference and review date. Never silently overwrite a failed, expired or suspended status. A partner can be verified for one service and unverified for another.

## 5. Verification and due diligence

### Legal entity and authority
Collect only what is necessary:
- Legal name, trade names and registration number.
- Registration jurisdiction and current status.
- Registered and operating addresses.
- Authorised representative and authority to bind the entity.
- Tax registration/status where legally relevant.
- Beneficial ownership/control checks where required and proportionate.
- Bank account ownership verification only when a legitimate payment relationship requires it; current KRIM freight model does not collect or settle provider freight funds.

Use jurisdiction-appropriate authoritative registries or qualified verification providers. Record source, date, result and reviewer. A document upload alone is not verification.

### Capability and operational evidence
Verify per capability:
- Service description and exclusions.
- Mode, cargo types and handling restrictions.
- Origin, destination, coverage map and operating hours.
- Fleet/equipment type, count, ownership/lease/control and maintenance where relevant.
- Driver/operator qualifications where legally required.
- Warehouse address, facility type, capacity, security and temperature controls where relevant.
- Customs/regulated authorisations, licence number, issuing body, territory, scope and validity.
- Insurance type, insurer, insured entity, territories, activities, limits, deductibles and expiry.
- Subcontracting model and responsibility chain.
- Operating contacts and escalation coverage.
- Evidence of safe procedures, incident handling and claims handling.

Do not infer ownership, licences, capacity or insurance from website content, logos, directory listings or marketing statements. Verify against primary evidence and independent sources proportionate to risk.

### Ongoing monitoring
- Expiry reminders before licence and insurance end dates.
- Recheck material changes in ownership, legal status, bank details, insurance and scope.
- Periodic capability and performance review.
- Sanctions/adverse media screening where legally required and proportionate.
- Incident, claim, safety and customer complaint escalation.
- Re-verification after a serious event or long inactivity.
- Suspension triggers and documented reinstatement process.

## 6. Capability taxonomy and structured data

Use a controlled, versioned taxonomy rather than free-text-only profiles.

Dimensions:
- Transport mode: road, rail, ocean, air, inland waterway, parcel/express, multimodal.
- Service: FTL, LTL, FCL, LCL, air freight, drayage, cross-dock, last mile, reefer, dangerous goods where authorised, oversized/project cargo, bonded storage, fulfilment, customs brokerage, inspection, packing, etc.
- Cargo: general, temperature-controlled, perishable, hazardous, high-value, oversized, fragile, regulated categories.
- Equipment: vehicle/body type, container/equipment type, capacity/weight/volume, temperature range and special handling.
- Geography: country, state/province, city, facility, port/airport/terminal, corridor and geofence.
- Time: service calendar, cut-off, lead time, transit estimate, blackout dates and capacity validity.
- Commercial terms: quote basis, currency, accessorials, minimums, validity and exclusions.
- Evidence: verification source, issue/expiry date, status and reviewer.

Use stable IDs, version taxonomy changes, retain original provider statements and map them to normalised capabilities. Units and currencies must be explicit; avoid ambiguous “tons”, “pallets”, “available now” or unqualified transit times.

## 7. Corridor and service activation

Activation must be specific and server-enforced.

Required activation record:
- Provider legal entity and active contract.
- Exact capability and service level.
- Origin and destination coverage.
- Country/jurisdiction operating pack.
- Current licence/insurance evidence where required.
- Approved pricing and quote validity.
- Confirmed operational capacity or an explicit quote-to-confirm workflow.
- Customs/documentation and dangerous-goods controls where applicable.
- Customer contract and liability allocation.
- Support/escalation and claims process.
- Privacy/security and data-sharing approval.
- Required test shipment or controlled pilot evidence.
- Approval owner, start/end date and review schedule.

States:
Researching → Preparing → Pilot-ready → Active → Paused → Retired.

Market-level status is not sufficient: an active market must not automatically activate every corridor, partner or service. An active partner must not automatically activate all their services. Every quote/booking must re-check the relevant capability and activation controls server-side at transaction time.

## 8. Network discovery, matching and customer choice

Matching should consider:
- Requested service and cargo compatibility.
- Exact route/leg coverage.
- Current capacity and validity.
- Required licences, insurance and facility capability.
- Price and total landed/service cost, including exclusions.
- Estimated transit and schedule confidence.
- Historical on-time, damage, loss and exception performance, with sample size.
- Service reliability and response time.
- Customer requirements and authorised provider preferences.
- Sustainability and emissions data only where methodology and evidence are credible.

Do not rank solely by commission, paid placement or partner subscription. Clearly disclose sponsored placement and separate it from objective qualification/risk indicators. Never describe an unverified provider as “best”, “approved” or “guaranteed”.

Customer choice and provider quote remain transparent. A KRIM listing is not a guarantee that the provider will accept or fulfil a job. Quote acceptance must bind the correct organisation, capability, route leg, price version, validity and terms.

## 9. Capacity and operational handoff

Separate:
- Indicative profile capacity.
- Provider-declared capacity.
- Capacity checked for a requested date.
- Capacity reserved/committed under a provider agreement.
- Capacity consumed, released or expired.

Use time-bound capacity offers with quantity, equipment, route, schedule, unit, timezone, exclusions and confirmation source. Do not advertise stale or unverified capacity as live.

For each shipment leg:
- identify responsible provider and legal entity;
- define custody transfer and evidence;
- capture pickup/delivery windows;
- confirm required documents and instructions;
- track milestone events and exceptions;
- preserve event source and timestamps;
- manage subcontracting transparently;
- define who informs the customer and who handles claims.

A multi-leg shipment needs explicit leg ownership, inter-leg handoff, delay responsibility and evidence. A single partner badge cannot represent the entire end-to-end chain.

## 10. Commercial and legal guardrails

Under KRIM's current India-first operating model while GST and professional review remain unresolved:
- Customers and providers negotiate, contract and transact directly.
- Customers pay providers directly.
- KRIM does not collect, pool, hold, route or settle provider freight payments.
- KRIM does not issue provider freight invoices or promise freight settlement.
- Any KRIM referral, marketing or coordination fee must be a separately described genuine service, documented and approved by a qualified CA/legal professional for the actual arrangement.
- KRIM SaaS, implementation and integration fees are separate from freight value.
- Provider freight value/GMV is not KRIM revenue.
- GST application rejection is not proof of exemption or permission to operate any marketplace structure.
- Do not activate Cashfree/Razorpay freight collection, split settlements, escrow-like handling or partner payouts under this operating model.

For each other country, require local review of intermediary/agency/e-commerce rules, tax, licensing, insurance, consumer/business contract, data protection, sanctions/export controls, customs and payment restrictions before activation.

Provider contracts should define: legal parties, service scope, authority, quote acceptance, pricing/taxes, subcontracting, cargo custody, insurance/liability, claims, service levels, data use, confidentiality, security, audit rights, complaints, dispute resolution, termination, transition and governing law.

## 11. Partner workspace and platform controls

Provider workspace should support:
- Organisation profile and member/role management.
- Legal entity and verification checklist.
- Capability and service catalogue.
- Locations, facilities and operating hours.
- Fleet/equipment and capacity declarations.
- Licence/insurance/document expiry.
- Quote and enquiry inbox.
- Job/leg assignments only after the right workflow and contracts are active.
- Operational milestones, proof and exception management.
- Customer communications with audit history.
- Performance dashboard with fair context/sample size.
- Billing for KRIM's own SaaS/services only, not provider freight settlement under current model.
- Data export, account closure and access revocation.

KRIM internal operations need:
- Reviewer queues with separation of duties.
- Evidence provenance and restricted document access.
- Approval and re-verification history.
- Conflict-of-interest declarations for reviewers.
- Suspensions, appeals and dispute workflow.
- Capability-level and corridor-level activation controls.
- Audit trail for every change to provider status, pricing and availability.

## 12. Data protection and security

- Collect minimum necessary legal, identity, financial and operational data.
- Keep verification evidence private; use short-lived signed access and strict organisation/reviewer policies.
- Separate provider-visible profile data from internal risk/compliance notes.
- Apply tenant isolation to every profile, document, facility, quote, fleet and performance record.
- Require MFA/step-up for high-risk reviewer and organisation-admin actions.
- Log access to sensitive evidence and administrative decisions.
- Define jurisdiction-specific retention, deletion, legal hold and data subject processes.
- Use synthetic records in tests; never use real partner documents in development fixtures.
- Do not place identity documents, bank details or licence scans in public GitHub issues, PRs or static website assets.
- AI may extract fields or flag inconsistencies but cannot approve a provider, determine legal authorisation or activate a corridor without accountable human review.

## 13. Fair performance and network quality

Measure with transparent definitions and denominators:
- Quote response rate and response time.
- Quote acceptance and completion rates.
- On-time pickup/delivery with agreed window definition.
- Cancellation, no-show and capacity failure rates.
- Damage/loss/claims and severity.
- Tracking/event completeness and latency.
- Document accuracy and compliance expiry.
- Customer complaint and dispute outcomes.
- Repeated service coverage and capacity reliability.
- Emissions only when data quality and methodology are stated.

Do not penalise providers for customer-caused, weather, force majeure or infrastructure events without a fair attribution model. Show sample size, timeframe and data source. Give providers a correction and appeal route. Detect fake reviews, collusion, retaliation and paid-ranking conflicts.

## 14. Network economics and incentive alignment

Potential KRIM income streams, only after legal approval and validation:
- Provider SaaS subscription for operational software.
- Warehouse/forwarder operations subscription.
- Enterprise/API/integration fees.
- Clearly disclosed referral/marketing/coordination fees where lawful and tied to genuine services.
- Paid onboarding/implementation and support.
- Premium tools and analytics when value is demonstrated.

Never make provider verification conditional on buying a premium listing. Never sell a trust badge. Never let referral yield override safety, service fit or customer requirements. Keep the core network useful and fair to small providers; disclose fees and commercial conflicts.

## 15. Existing KRIM evidence boundary

Earlier project snapshots documented:
- Partner ecosystem page inventory was reduced to 63 pages for review.
- A previous database snapshot showed one partner capability record and no assignments; this is an older snapshot, not a fresh 1 Dec count.
- Partner verification and organisation-scoping work exists in draft PR #253 and related PR #254; these were not stated as merged/released.
- D N M Logistics received a private staging preview for review; this is not evidence of verification, contract or activation.
- Xpert Logistics partnership/franchise enquiry was submitted; status was Contacted / Awaiting response in the 28 Nov 2026 record.
- Earlier operating baseline recorded zero verified operating partners and zero completed shipments/revenue; recheck live records before using as current dashboard counts.

No provider is marked active by this document. No partner status, contract, capability, pricing, payment or shipment was changed.

## 16. Phased rollout

### Phase 1 — Data and trust foundation
- Map existing partner tables, pages, workflows, RLS, documents and organisation-membership relationships.
- Identify canonical provider identity and capability ownership.
- Reconcile legacy partner user links with organisation memberships.
- Build synthetic test tenants and test cross-organisation isolation.
- Classify evidence requirements by provider type and jurisdiction.

### Phase 2 — Controlled provider onboarding
- Invite a small cohort of providers.
- Collect only necessary data.
- Verify legal entity, representative, service capabilities and evidence.
- Provide clear application status and correction path.
- Keep listings non-transactional until each capability is approved.

### Phase 3 — Corridor pilots
- Choose one narrowly defined origin/destination, service and provider cohort based on actual demand and evidence.
- Obtain legal, insurance, pricing, customs, support and customer-contract approval.
- Run controlled pilot with manual operations oversight.
- Capture full leg, event, document and exception history.

### Phase 4 — Repeatable network operations
- Automate expiry reminders, capacity freshness, quote response and exception queues.
- Add provider scorecards with fair attribution.
- Add more modes/corridors only after pilot evidence.
- Establish partner success, compliance and incident ownership.

### Phase 5 — Global expansion
- Create country-specific provider evidence packs and contract templates.
- Add local-language onboarding and support.
- Integrate registry, sanctions, insurance, telematics and customs providers where appropriate.
- Activate one jurisdiction/corridor at a time with documented gates.

## 17. Mandatory acceptance tests

1. Provider A cannot read or edit Provider B's profile, fleet, locations, documents, quotes or capacity.
2. A user belonging to two organisations cannot silently change organisation context or act without membership.
3. Suspended, expired or unverified providers cannot receive new active assignments for restricted capabilities.
4. A verified road carrier cannot appear as an approved customs broker without separate authorisation.
5. Expired insurance/licence blocks the affected capability when legally or commercially required.
6. A quote is tied to exact provider, capability, route leg, price version and validity.
7. Stale capacity cannot be represented as live confirmed capacity.
8. A partner cannot change the legal entity or bank beneficiary without re-verification and approval.
9. Subcontractors and custody handoffs are recorded and visible according to contract.
10. Reviewer decisions require actor, reason, evidence and timestamp.
11. Customers see the actual service provider and material terms before acceptance.
12. Sponsored ranking is disclosed and does not bypass safety/eligibility filters.
13. Provider performance displays sample size and fair attribution.
14. Essential operational/security notifications cannot be silently disabled.
15. Verification documents are private and access is audited.
16. AI extraction cannot approve or activate a provider.
17. No provider freight money is collected or settled by KRIM under the current model.
18. No market, corridor or service is activated solely because a provider profile exists.
19. Staging preview access cannot grant production partner or admin access.
20. Provider offboarding revokes access and preserves legally required records and active-customer continuity.

## 18. Prioritised work register

| Priority | Work | Evidence required |
|---|---|---|
| Critical | Canonical provider/organisation relationship | Schema and writer/reader/dependency map |
| Critical | Cross-tenant isolation | Synthetic two-provider runtime tests |
| Critical | Verification evidence controls | Storage policy and upload/read/delete tests |
| Critical | Capability-level activation gate | Server-side transaction and API tests |
| Critical | Legal/commercial model | Written CA/legal clearance for actual service and fee |
| High | Partner application and reviewer lifecycle | End-to-end test and audit record |
| High | Licences/insurance expiry and re-verification | Expiry, suspension and renewal tests |
| High | Corridor/capacity model | Route/date/quantity test fixtures |
| High | Quote and multi-leg handoff | Provider-to-customer workflow tests |
| High | Provider contracts and service terms | Jurisdiction-specific legal review |
| Medium | Provider performance and ranking | Fairness, sample-size and disclosure review |
| Medium | Registry/insurance/sanctions integrations | Vendor diligence and data-protection assessment |
| Medium | Partner support and success operations | Runbooks, escalation and response metrics |

## 19. Immediate next actions

1. Audit existing partner schema, RLS policies, Edge Functions, storage buckets and legacy relationships; produce canonical ownership map.
2. Resolve partner organisation scoping PRs #253/#254 through review and tests; do not merge until all critical checks pass.
3. Build a synthetic two-provider security test suite.
4. Map the 63 partner pages to lifecycle stages and remove duplicate or misleading capability claims.
5. Establish one provider evidence checklist per provider type.
6. Continue DNM and Xpert conversations as prospects only; record responses and evidence, never mark verified from outreach alone.
7. Select a single pilot capability/corridor only after demand, provider, legal, pricing and operational evidence exist.

## 20. Change record

This package creates an architecture document only. No provider was verified or onboarded, no contract signed, no listing or corridor activated, no capability or pricing changed, no customer shipment created, no money accepted, and no database/Auth/Storage/production code/deployment changed.
