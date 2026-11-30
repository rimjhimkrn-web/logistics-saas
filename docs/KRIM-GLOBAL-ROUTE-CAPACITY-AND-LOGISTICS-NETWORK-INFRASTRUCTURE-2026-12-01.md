# KRIM Global Route, Capacity & Logistics Network Infrastructure
**Package R — 1 December 2026**

Status: global network architecture proposal. This document does not certify any corridor, route, provider, facility, capacity, schedule, rate, permit, customs process or shipment as operational.

## 1. Executive direction

KRIM's network layer connects verified logistics supply with real customer demand across countries, modes, facilities and service providers. It must represent what can actually be fulfilled, by whom, under which conditions, at what time, with what evidence and what commercial terms.

The network is not a static directory or map with pins. It is a versioned operational graph of:
- Countries, customs territories, markets and jurisdictions.
- Ports, airports, rail terminals, road hubs, warehouses, depots and delivery zones.
- Origin/destination nodes and transfer facilities.
- Transport corridors and permitted modes.
- Service providers, legal entities, capabilities and subcontracting relationships.
- Vehicles, equipment, workforce and facility capacity.
- Schedules, cut-offs, transit estimates and operating calendars.
- Customs, security, insurance, permits and cargo restrictions.
- Rates, surcharges, currencies, validity and contractual conditions.
- Shipment legs, handoffs, events, exceptions and actual performance.

Global readiness is an architectural objective. Operational activation is earned corridor by corridor and capability by capability.

## 2. Network design principles

1. Evidence before availability claims.
2. A route is a sequence of feasible legs, not just two locations joined by a line.
3. Capacity is time-bound, provider-owned and perishable.
4. Every leg has a responsible provider and explicit custody handoff.
5. Legal, safety, cargo, customs and insurance constraints are hard eligibility filters.
6. Price, service level, reliability and risk are compared transparently.
7. Distinguish indicative, provider-declared, checked and committed capacity.
8. Never promise an ETA, price or service guarantee unsupported by provider data and contract.
9. Preserve source, timestamp, confidence and freshness for network intelligence.
10. Avoid single-provider or single-data-vendor dependency where feasible.
11. Human operations can intervene with a reason and audit trail.
12. Network growth must not outrun customer support, compliance, insurance or working capital.

## 3. Canonical network graph

Represent the network as a graph with typed nodes and edges.

Node types:
- Country, customs territory and market.
- City, postal zone, industrial area and service zone.
- Port, airport, rail terminal, inland container depot and border crossing.
- Warehouse, fulfilment centre, cross-dock, depot, yard and cold-chain facility.
- Pickup/drop-off point and customer facility.
- Provider organisation and subcontractor.
- Vehicle/equipment pool and operational team.
- Customs broker, inspection facility and specialist service point.

Edge types:
- Road, rail, ocean, inland waterway and air transport legs.
- Drayage, first-mile, middle-mile and last-mile services.
- Warehouse receiving, storage, handling and dispatch.
- Customs brokerage, clearance and inspection dependencies.
- Transfer, transload, consolidation and deconsolidation.
- Provider-to-provider subcontracting and custody handoff.
- Alternative route and contingency path.

Each node and edge needs a stable ID, canonical location, jurisdiction, status, source, verification state, validity period and last-reviewed time. Geospatial coordinates require source and confidence. Do not infer a legal service area solely from a radius or map boundary.

## 4. Route, corridor and leg distinctions

- **Trade lane:** broad commercial movement pattern, such as a country pair or region pair.
- **Corridor:** defined operational path connecting origin and destination regions through specified gateways and service dependencies.
- **Route option:** candidate sequence of legs and transfer points for a particular shipment requirement.
- **Leg:** one accountable movement or service segment with a provider, mode, schedule, capacity and custody responsibility.
- **Stop:** pickup, delivery, terminal, border, warehouse or service point on a leg.
- **Handoff:** explicit transfer of custody/responsibility between authorised parties.

A corridor may support multiple route options and providers. A route option is not bookable until every required leg, transfer, provider, facility, permit, schedule, capacity and commercial dependency is eligible and confirmed to the required level.

## 5. Corridor lifecycle and activation

Recommended lifecycle:
Researching → Designed → Sourcing → Evidence collection → Commercial validation → Compliance review → Technical validation → Pilot-ready → Pilot-active → Active → Restricted/Paused → Retired.

Activation gates:
- Jurisdiction and legal permission for KRIM's actual role.
- Verified provider legal identity and contracting authority.
- Provider capability and subcontracting disclosure.
- Driver, vehicle, facility and equipment eligibility as relevant.
- Corridor, border, customs and cargo permissions.
- Insurance and liability allocation.
- Confirmed service scope, rates, surcharges and quote validity.
- Realistic schedule, cut-offs and capacity evidence.
- Customer and provider contract flow.
- Data source, tracking and event reliability.
- Customer support, escalation and incident ownership.
- Privacy, security and document handling.
- Financial, tax, currency and invoicing review.
- Tested operational workflow and pause/rollback procedure.

A configured country, active market row, corridor record, partner listing or green UI badge is never sufficient evidence of activation by itself. Server-side activation controls must be authoritative at quote, booking and dispatch.

## 6. Provider and capacity supply model

Capacity belongs to the provider or responsible facility, not KRIM merely because it is listed.

Capture provider/legal entity, capability, route/corridor, eligible nodes, mode, equipment, cargo compatibility, quantity and unit, time window/timezone, cut-off, capacity state, source and timestamp, hold expiry, price basis, restrictions, and responsible provider confirmation.

Capacity states:
- **Indicative:** general capability or historical estimate; not available to promise.
- **Declared:** provider states capacity for a defined window; not independently checked.
- **Checked:** provider or authorised integration reconfirms availability at a specified time.
- **Held:** provider places a time-limited hold under explicit terms.
- **Committed:** provider accepts a defined order/booking and allocates capacity.
- **Consumed:** capacity is being used.
- **Released / Expired / Cancelled:** no longer reserved.

Never aggregate capacity across providers as if it were one guaranteed pool. Avoid double-counting shared subcontractor capacity. A hold needs an owner, expiry and release behaviour. Committed capacity must link to a confirmed order and provider acknowledgement.

## 7. Multimodal route planning

A route may combine road pickup/drayage, rail trunk movement, ocean or inland waterway, air cargo, terminal/port/airport handling, customs/inspection, warehousing/consolidation/transload and road delivery/last mile.

For every leg define origin/destination and jurisdiction, provider and contracting party, mode/equipment/cargo eligibility, planned departure/arrival and cut-offs, transit estimate and source, capacity state and confirmation time, cost components/currency, required documents/customs dependencies, handoff/custody responsibility, tracking method, and exception owner.

The route planner must identify incompatible schedules, impossible transfer windows, terminal closure calendars, customs dependencies, vehicle restrictions, cargo constraints and missing capacity. It must not optimise cost by silently removing insurance, safety or compliance requirements.

## 8. Matching and route recommendation

Apply hard filters first:
- Market/corridor activation.
- Provider verification and contract eligibility.
- Capability, mode, cargo and equipment compatibility.
- Licence, insurance, permit and customs restrictions.
- Facility availability and operating calendar.
- Capacity and time-window feasibility.
- Customer restrictions and service commitments.

Only eligible options may be ranked. Ranking may consider comparable total cost, transit estimate and confidence, provider reliability, event freshness, lane-adjusted on-time performance, claims/damage/exception history with adequate sample size, defensible emissions estimates, resilience and customer preferences.

Do not rank solely by lowest price, paid placement or KRIM commission. Sponsored results must be labelled and must never bypass eligibility. Explain material trade-offs and uncertainty.

## 9. Pricing and commercial data

Route price components may include base transport, fuel, tolls, terminal handling, port/airport charges, customs brokerage, documentation, storage, demurrage/detention, accessorials, security, insurance and taxes.

Every rate record needs provider and service/corridor scope; origin/destination and equipment/cargo conditions; rate basis and unit; currency/tax treatment; surcharges, exclusions and assumptions; validity and quote expiry; minimums/volume tiers/free time where relevant; contract/rate-card reference and version; source, approval and audit history.

Do not combine currencies without a timestamped FX source and explicit conversion basis. Preserve the original provider quote. Distinguish indicative estimates from provider-confirmed quotations. A route estimate is not a guaranteed price.

Under KRIM's current model, customers contract and pay providers directly. KRIM does not collect or settle provider freight funds. Any KRIM referral, marketing, SaaS or coordination fee is a separate service and requires review of the actual legal, tax and contractual arrangement. Freight GMV is not KRIM revenue.

## 10. Schedules, cut-offs and time reliability

Maintain calendars for provider operating hours and holidays; port, airport, terminal and warehouse hours; vessel, flight, rail and scheduled line departures; booking/documentation/cargo/customs cut-offs; border hours; driver working-time constraints; customer pickup/delivery windows; seasonal capacity and disruption periods.

Store canonical instants in UTC while retaining IANA timezone and local schedule context. Handle daylight-saving and local calendar rules. Separate scheduled, estimated, provider-confirmed and actual times. Record every ETA revision with source, timestamp and reason; never silently overwrite prior estimates.

## 11. Disruption, resilience and contingency

Monitor weather and natural hazards; port/airport/terminal congestion or closure; strikes and labour disruption; road closures and accidents; carrier cancellations and equipment shortage; customs holds and regulatory changes; security, conflict and sanctions; cyber incidents and data-provider outages.

For each active corridor define critical dependencies, single points of failure, alternate route/provider/facility options, trigger thresholds and source reliability, pause authority, customer/provider notification responsibility, rebooking/rerouting and additional-cost approval, cargo safety and custody continuity, recovery and post-incident review.

A route alternative is not automatically usable: it must pass the same legal, provider, cargo, capacity, pricing and customer approval checks. AI may suggest alternatives but cannot unilaterally amend contracts or reroute cargo.

## 12. Network control tower

The control tower should show role-scoped corridor activation, provider capability/verification, capacity declarations/holds/commitments/expiry, departures/arrivals/cut-offs, shipment legs and handoffs, tracking freshness, facility constraints, disruptions, affected shipments, provider concentration, service performance and evidence quality.

Views must distinguish live evidence from stale, inferred or manually entered data. Every alert needs a source, severity, owner, action and acknowledgement. Control tower access is not permission to view every customer's confidential shipment or price; enforce tenant, contract and role scopes.

## 13. Network data and integration architecture

Potential sources include mapping/geocoding/routing/traffic; port, airport, rail and terminal schedules; carrier booking/tracking/capacity APIs; licensed AIS/flight/rail/road telemetry; weather/hazard feeds; authoritative customs/trade/sanctions data; facility/WMS/yard systems; telematics/GPS/ELD/tachograph/IoT; FX and emissions datasets.

Integration requirements:
- Source registry and contractual data-use rights.
- API credentials held server-side.
- Versioned schemas and normalised identifiers.
- Idempotency, replay and duplicate-event protection.
- Rate limits, backoff and provider outage handling.
- Data freshness, quality and provenance.
- Contract expiry and provider substitution plan.
- Monitoring, cost ceilings and graceful degradation.
- No scraping or redistribution contrary to terms or law.

Start with a small number of validated integrations supporting a real pilot. Do not buy expensive global data subscriptions before a defined use case and measurable value exist.

## 14. Network performance and trust

Measure by corridor, provider, mode, season and service: quote response/confirmation; declared-to-checked capacity conversion; hold expiry/cancellation; on-time pickup/departure/arrival/delivery; transit variance and ETA accuracy; handoff dwell/missed connection; tracking completeness/freshness; damage/loss/claims/safety; customs/document exceptions; cost variance/accessorial disputes; provider concentration and contingency coverage; customer satisfaction/repeat demand; emissions intensity only with defensible methodology.

Use adequate sample sizes and disclose data gaps. Do not publish rankings based on tiny samples or unverified claims. Provide providers a correction/appeal route. Keep commercial ranking separate from safety eligibility.

## 15. Network economics and expansion discipline

Evaluate each corridor using qualified recurring demand, verified contract-ready supply, quote/booking conversion, provider response and capacity reliability, support/exception workload, integration/data/compliance costs, insurance/liability/working-capital exposure, KRIM's lawful revenue model and contribution margin, route/provider resilience, and time to first completed evidenced shipment.

Do not open a corridor solely because a prospect asks or a provider claims broad coverage. Prefer a narrow pilot with named origin/destination, defined cargo/mode/service window/provider/capacity/contract/support owner and stop criteria. Expand only when actual outcomes justify it.

## 16. Existing KRIM network evidence boundary

Prior read-only architecture audits reported:
- Production krim_network_corridors had 7 rows in the 1 December 2026 snapshot.
- Production had 6 configured market rows; all six showed active status, while separate krim_market_activation_controls showed operational_status=blocked for all six.
- Staging had 0 krim_markets rows and 0 krim_network_corridors rows in that snapshot.
- An earlier snapshot showed 1 partner capability record, not proof of current provider or route readiness.
- Corridor records and capability tables do not prove current provider verification, actual capacity, legal clearance, commercial terms or successful shipments.
- Production/staging migration histories were materially divergent in the earlier audit; do not copy data or push migrations blindly.

These are dated observations, not live guarantees. Recheck before implementation. Operational market activation controls are authoritative; do not bypass blocked controls.

No corridor was activated, capacity reserved, rate published, provider contracted, integration purchased or shipment created by this document.

## 17. Implementation architecture

Recommended logical modules:
1. Network reference data — countries, nodes, facilities, zones and calendars.
2. Corridor registry — versioned route graph and activation state.
3. Provider capability registry — verified service scope and subcontracting.
4. Capacity service — declarations, checks, holds, commitments and release.
5. Route planning — feasible multimodal leg sequences.
6. Quote/pricing service — rate cards, accessorials, FX provenance and validity.
7. Matching service — hard eligibility filters and explainable ranking.
8. Schedule service — cut-offs, calendars, transit and time windows.
9. Network events — tracking, handoffs, disruptions and freshness.
10. Control tower — alerts, exceptions, monitoring and human intervention.
11. Analytics — performance, resilience, cost and emissions with provenance.
12. Integration gateway — external provider adapters, webhooks and replay.

Begin as modular capabilities within the current architecture. Do not split into microservices until scaling, isolation, ownership or release requirements demonstrate the need. Keep canonical records in the current database until an evidence-based migration plan exists.

## 18. Phased implementation

### Phase 1 — Evidence and network inventory
- Reconcile countries, locations, markets, corridors and provider capabilities.
- Identify duplicate, stale, unowned and unverified records.
- Map provider, shipment-leg, quote, schedule and capacity relationships.
- Confirm market activation controls and API enforcement.
- Produce an evidence-backed corridor register with no false active labels.

### Phase 2 — Canonical network model
- Define nodes, facilities, corridors, route options, legs, stops and handoffs.
- Define capacity units and state machine.
- Add source, validity, freshness and approval provenance.
- Review schema/RLS and migration differences before proposing changes.

### Phase 3 — First pilot corridor
- Select one narrowly scoped corridor based on real demand and provider evidence.
- Verify legal, provider, cargo, insurance, facility and customs dependencies.
- Confirm price, schedule, capacity and customer/provider contract flow.
- Test one synthetic end-to-end movement before any real pilot.
- Establish support, exception and stop criteria.

### Phase 4 — Matching and control tower
- Implement hard eligibility filters.
- Add capacity check/hold/confirmation lifecycle.
- Add route alternatives and schedule feasibility.
- Monitor shipment legs, handoffs, stale events and disruptions.

### Phase 5 — Integrations and network scale
- Add only high-value licensed data/API integrations.
- Validate data rights, quality, cost and provider resilience.
- Add modes, facilities and corridors through repeatable gates.
- Benchmark actual service and unit economics before expansion.

## 19. Mandatory acceptance tests

1. A corridor marked researching/designed/paused/blocked cannot be booked or dispatched.
2. An active market row cannot bypass a blocked operational activation control.
3. An unverified provider or expired capability cannot satisfy route eligibility.
4. Every route option resolves to eligible ordered legs with responsible providers.
5. Every leg has valid origin/destination, mode, time window and service scope.
6. Transfer time and facility opening calendars are feasible.
7. Customs, permit, cargo, insurance and jurisdiction constraints are hard filters.
8. Capacity is not treated as committed when merely indicative or declared.
9. Capacity holds expire and release correctly; concurrent requests cannot oversell it.
10. Shared subcontractor capacity cannot be double-counted across provider listings.
11. Provider confirmation and order identity are required before committed capacity.
12. Rate comparison includes surcharges, exclusions, currency and validity.
13. Expired rate cards or quotes cannot be silently reused.
14. FX conversions retain source, timestamp and original currency.
15. ETA changes preserve prior estimate, source and reason.
16. Scheduled, estimated, confirmed and actual events remain distinct.
17. Time zones and daylight-saving transitions are handled correctly.
18. Stale external data is identified and cannot silently create certainty.
19. GPS/geofence data alone cannot prove custody or delivery.
20. Every handoff identifies releasing/receiving parties and evidence requirements.
21. Disruption alternatives pass the same activation and eligibility checks.
22. AI cannot override safety, legal, cargo, insurance or provider constraints.
23. Ranking is explainable and paid placement cannot bypass eligibility.
24. Provider performance is sample-size-aware and has a correction process.
25. Control tower views enforce customer/provider tenant and commercial confidentiality.
26. Corridor activation, capacity changes and manual overrides are audited.
27. No KRIM freight collection or settlement is enabled by network capacity workflows.
28. Staging data and preview permissions cannot activate production corridors or expose production shipments.

## 20. Prioritised implementation register

| Priority | Work | Required evidence |
|---|---|---|
| Critical | Market/corridor activation enforcement | API negative tests for blocked markets/corridors |
| Critical | Provider/capability eligibility | Verification and expiry evidence |
| Critical | Capacity lifecycle | Concurrency, hold expiry, release and oversell tests |
| Critical | Route-leg feasibility | Multimodal schedule and handoff tests |
| Critical | Tenant and commercial confidentiality | Cross-provider/customer control tower isolation |
| High | Canonical node/facility/corridor inventory | Reconciled source-of-truth register |
| High | Pricing and quote provenance | Rate validity, surcharges, FX and version tests |
| High | Disruption handling | Pause, notify, reroute approval and recovery drills |
| High | Network event freshness | Stale-feed and source-provenance tests |
| Medium | Licensed route/traffic/telematics integrations | Sandbox, data rights and cost evidence |
| Medium | Performance and emissions intelligence | Validated samples and disclosed methodology |
| Medium | Corridor economics | Pilot contribution-margin and service-quality report |

## 21. Immediate next actions

1. Re-read production and staging market activation controls, corridor records, provider capability and capacity schemas without writing.
2. Create a route/corridor evidence inventory with status, owner, source and last-verified date.
3. Map corridor records to provider, capability, shipment leg, quote and activation dependencies.
4. Verify API enforcement for blocked markets/corridors using safe synthetic negative tests.
5. Inspect capacity schema and concurrency controls before proposing implementation.
6. Select a pilot corridor only after customer demand, provider evidence, legal clearance, capacity, rates and support ownership are documented.
7. Keep every market operationally blocked until its evidence and approvals pass; do not use the six configured markets as a launch claim.

## 22. Change record

This package creates a documentation proposal only. No corridor, market, provider, capacity, rate, route, schedule, integration, shipment, database schema/data, Auth, Storage, payment, production code or deployment was changed.
