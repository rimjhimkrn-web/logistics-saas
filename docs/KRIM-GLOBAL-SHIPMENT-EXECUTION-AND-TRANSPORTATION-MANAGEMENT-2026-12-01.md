# KRIM Global Shipment Execution & Transportation Management System (TMS)
**Package T — 1 December 2026**

Status: global operating architecture proposal. This document is not evidence that KRIM currently operates transport services, has verified carriers/drivers, has live tracking, or has completed shipments.

## 1. Purpose

Package S defines how a customer request becomes a provider-accepted booking and shipment. Package T defines how that confirmed shipment is planned, dispatched, moved, handed over, monitored, delivered and closed.

The TMS is the execution system of record for operational work. It coordinates customer, carrier, dispatcher, driver, warehouse, customs specialist, operations control tower and support roles while preserving clear responsibility at every leg and custody handoff.

KRIM is global by design. Every operational workflow must be market-, corridor-, provider-, capability-, cargo- and jurisdiction-gated. A configured country, a page, a route record or an integration does not mean service is live.

## 2. Operating principles

- The provider/carrier remains responsible for the transport service it has contracted to perform.
- KRIM's current India model remains a lead-generation/referral/coordination model: customer and provider contract and pay each other directly. KRIM does not collect, hold, settle or pay out freight funds.
- Do not imply KRIM owns vehicles, employs drivers or acts as carrier unless a separately approved legal and operational model expressly establishes that.
- One shipment can contain multiple ordered legs, stops, providers, facilities and custody transfers.
- Operational events are append-only facts; current status is a projection of validated events, not an editable free-text label.
- Preserve event source, actor, timestamp, location provenance and evidence.
- Use UTC instants plus IANA timezone identifiers for local schedules; handle DST and local cut-offs correctly.
- Track freshness and confidence; never fabricate GPS, ETA, capacity, customs clearance or proof of delivery.
- Safety, legal, insurance and cargo eligibility rules are hard constraints, not ranking preferences.
- AI may recommend or summarise but cannot independently dispatch, override safety controls or change a binding contract.
- Protect driver privacy, customer confidentiality and commercial data.
- Build resilient offline-capable driver workflows with secure synchronisation and conflict handling.

## 3. Canonical execution model

### Shipment
The consignment-level operational record created from a confirmed booking. It links to the originating request, accepted quote, confirmed booking, customer, contracted provider(s), route plan, documents, milestones, exceptions and completion evidence.

### Shipment leg
An ordered transport or service segment with origin, destination, mode, responsible provider, planned/actual windows, equipment, driver/vehicle assignment where applicable, capacity reference and its own lifecycle. A multimodal shipment may have road, rail, ocean, air, inland waterway, terminal, customs, warehouse and last-mile legs.

### Stop / facility visit
A pickup, delivery, terminal, port, warehouse, border, inspection or transfer point with appointment windows, geofence/location, instructions, access constraints and visit events.

### Assignment
A time-bounded responsibility assignment of a leg or task to an eligible carrier, dispatcher, driver, vehicle, equipment unit or facility team. Assignment does not itself prove acceptance, readiness or movement.

### Operational event
An immutable record of a meaningful event: planned, assigned, accepted, arrived, loaded, departed, transferred, delayed, held, delivered, refused, damaged, incident, cancelled or corrected. It contains event type, aggregate/leg, actor, source, occurred-at, recorded-at, timezone, location, evidence, reason and correlation identifiers.

### Custody transfer
An explicit handoff between responsible parties or facilities. It records releasing party, receiving party, time, place, seal/condition/count where relevant, exceptions and acknowledgements.

### Exception / incident
A managed deviation from plan with severity, owner, response target, containment, customer communication, evidence, resolution and post-incident learning.

## 4. Execution lifecycle

### Shipment-level lifecycle
Confirmed → Planning → Ready for execution → In execution → Delivered pending verification → Completed.

Alternative states include On hold, Exception, Disputed, Returned, Cancelled and Closed. Do not mark a shipment complete merely because a final GPS ping or driver button exists; require the configured delivery evidence and exception checks.

### Leg-level lifecycle
Planned → Provider assigned → Assignment accepted → Ready → At origin → Loading → Departed → In transit → At transfer/destination → Unloading → Completed.

Leg exceptions include assignment declined, provider unavailable, vehicle/driver ineligible, late pickup, missed appointment, breakdown, accident, cargo discrepancy, seal issue, weather disruption, route closure, customs/inspection hold, damage, loss, theft, failed delivery and refused delivery.

Each state transition has an explicit actor, authority, guard, timestamp and reason. A leg may not depart until the configured readiness gate passes.

## 5. Pre-dispatch planning and readiness

Before dispatch, the system verifies:
- Confirmed booking and accepted scope are still valid.
- Market, corridor, route, provider and capability remain operationally active.
- Cargo, dimensions, weight, handling and restricted-goods declarations match the approved service.
- All required permits, licences, insurance and facility permissions are valid for the route/date.
- Driver qualifications, licence, working-time/rest constraints and eligibility are current where applicable.
- Vehicle registration, fitness, roadworthiness, insurance, permits, equipment and capacity are valid.
- Vehicle/equipment type and dimensions suit cargo and route restrictions.
- Pickup/delivery appointments, facility access and loading equipment are confirmed.
- Capacity is committed by the responsible provider and not double-counted.
- Required documents, instructions, emergency contacts and customer notices are available.
- Weather, road, border, port and operational restrictions are checked from approved sources where required.
- Customer/provider terms, price and amendment status remain aligned.

Missing or expired critical evidence blocks dispatch. A human may resolve a documented exception only where policy and law permit; no UI override should bypass server-side controls.

## 6. Dispatch and assignment management

Dispatch workflow:
1. Create a dispatch task from a planned shipment leg.
2. Filter candidate providers, drivers, vehicles and equipment using hard eligibility rules.
3. Check current availability, working hours, location freshness, route fit and capacity.
4. Rank eligible options using explainable operational criteria.
5. Send an assignment offer with leg scope, dates, cargo/handling instructions and response deadline.
6. Record accept, decline, expiry or counter-proposal.
7. Revalidate eligibility and capacity at acceptance.
8. Confirm assignment and notify authorised parties.
9. Produce a versioned dispatch plan and driver task pack.
10. Monitor readiness and escalate missed acknowledgements.

No assignment may be silently substituted after acceptance. A reassignment must record reason, preserve history and notify affected parties. Paid ranking cannot override safety, qualification, insurance, capability or contractual eligibility.

### Dispatch controls
- Role and organisation scoped dispatch queues.
- Assignment and reassignment permissions.
- Approval thresholds for high-risk/high-value or special cargo.
- Conflict checks for overlapping vehicle/driver assignments.
- Capacity reservation with expiry and release.
- Shift and working-time checks based on applicable jurisdiction.
- Manual dispatch audit trail and reason codes.
- No dispatch to an unverified or suspended provider/driver/vehicle.

## 7. Driver and carrier operating workspace

Driver experience must be mobile-first, accessible and practical in poor-connectivity environments:
- Secure sign-in and device/session controls.
- Assigned jobs, route and stop sequence.
- Pickup/delivery instructions and authorised contacts.
- Cargo, handling and safety information.
- Document access limited to the current assignment.
- Check-in, arrival, departure and milestone capture.
- Barcode/QR or reference scanning where appropriate.
- Photo, signature, seal, count and condition evidence where required.
- Incident and delay reporting with emergency escalation.
- Offline event queue with encrypted local storage and sync status.
- Clear distinction between pending local action and server-accepted event.
- Language and accessibility support.
- Minimal collection of personal data and location.
- No public display of driver phone numbers or precise live location.

Drivers must not be penalised solely for a connectivity failure or an inaccurate automated ETA. Provide correction and dispute routes.

Carrier/dispatcher workspace includes job acceptance, assignment, fleet/driver availability, document validity, milestone oversight, exceptions, handoff acknowledgement and performance feedback. The provider remains accountable for its own employees and subcontractors under applicable agreements and law.

## 8. Pickup, loading and origin custody

At pickup:
- Verify shipment and stop reference.
- Confirm site access, appointment and authorised parties.
- Record arrival and geolocation source/accuracy if captured.
- Verify cargo count, packaging, condition, labels and declared handling.
- Record discrepancies, refusal or damage before loading.
- Capture loading completion, equipment/seal details where relevant.
- Obtain required handover evidence from authorised parties.
- Record departure only after required checks and acknowledgement.
- Notify the customer of pickup using configured service channels.

Evidence should identify who recorded it, when, where, against which shipment/leg and whether it is pending verification. Do not treat a photo alone as proof of legal custody or contents.

## 9. In-transit execution and tracking

Tracking sources may include:
- Driver-entered milestones.
- Carrier TMS/telematics APIs.
- Vehicle GPS/IoT devices.
- Approved mobile app location updates.
- Facility/terminal scans.
- Carrier or licensed third-party tracking feeds.
- Manual operations updates with reason and provenance.

Each observation records source, timestamp, received time, location precision, integration identity, confidence and freshness. Distinguish planned position, last known position, live/near-live position and manually reported status.

### Tracking and ETA rules
- Show last update time and source.
- Display stale-data warnings.
- ETA is an estimate with confidence/range where possible, not a promise.
- Recalculate ETA only from authorised data and version each revision.
- Keep prior ETA history for customer support and performance analysis.
- Do not interpolate or fabricate a location when tracking is unavailable.
- Apply rate limits, device authentication and anomaly detection.
- Detect impossible jumps, duplicate events, spoofing indicators and conflicting feeds.
- Keep precise driver location access purpose-limited and role-scoped.
- Retain raw data only as long as justified by legal, contractual and operational needs.

## 10. Stops, facilities and appointments

Each stop has:
- Facility identity and verified location.
- Stop type and sequence.
- Planned time window, timezone and appointment reference.
- Contact and access instructions.
- Loading/unloading/equipment requirements.
- Safety/security requirements.
- Geofence definition and precision policy if used.
- Arrival, check-in, service start, service completion and departure events.
- Waiting time and reason codes.
- Exception and evidence links.

Geofence arrival must not automatically prove service completion, cargo transfer or custody. Facility staff acknowledgement or other configured evidence may be required.

## 11. Multimodal legs and custody handoffs

At each inter-provider or facility handoff:
1. Identify releasing and receiving organisations and authorised representatives.
2. Confirm shipment/leg and item/handling-unit identity.
3. Record location and handoff time.
4. Verify count, package condition, seal and temperature/handling evidence where applicable.
5. Record discrepancies and photos/documents.
6. Obtain receiving acknowledgement.
7. Transfer operational responsibility only after the configured acknowledgement rule succeeds.
8. Notify relevant parties and update the control tower.

If the receiving party refuses or reports a discrepancy, keep custody state explicit and create an exception. Never infer successful handoff from departure of the previous vehicle.

## 12. Customs, border, inspection and regulatory holds

The TMS coordinates milestones and documents but does not pretend to make customs decisions:
- Record declaration and broker responsibility.
- Track filing, submission, query, examination, release and hold events.
- Link authorised broker, carrier and customer roles.
- Track document versions, validity and submission receipts.
- Distinguish customs status supplied by an official/authorised integration from a manual update.
- Record duties/taxes as third-party amounts with source and responsible payer.
- Escalate missing or conflicting documents.
- Keep cargo on hold until authorised release evidence is received.

Only licensed/authorised parties perform regulated customs and brokerage services. AI may identify missing fields or summarise notices but cannot approve a declaration or claim release without evidence.

## 13. Delivery, proof of delivery and completion

Delivery workflow:
- Verify correct destination, appointment and authorised recipient.
- Record arrival and delivery attempt.
- Confirm package/item count and visible condition.
- Capture recipient name/role and signature where lawful and required.
- Capture photo, scan, OTP or other approved proof as contract and law permit.
- Record partial, refused, damaged, inaccessible or failed delivery separately.
- Protect recipient personal data and redact sensitive details in customer-facing views.
- Route evidence to verification where policy requires.
- Mark leg delivered only after the configured evidence gate.
- Mark shipment completed only after all legs, required documents, exceptions and reconciliation conditions are satisfied.

Proof of delivery (POD) is evidence with provenance, not an unconditional guarantee that cargo contents were correct or that all claims are waived. Retention, admissibility and signature requirements vary by jurisdiction and contract.

## 14. Exceptions, incidents and disruption management

Every exception includes:
- Unique ID, shipment/leg/stop and affected parties.
- Category, severity and operational/customer impact.
- First observed time, source and evidence.
- Responsible owner and response deadline.
- Immediate containment and safety steps.
- Customer/provider communication history.
- Alternative route/provider options where permitted.
- Cost/contract implications for authorised review.
- Resolution, root cause and corrective/preventive action.

Incident examples: accident, injury, breakdown, theft, cargo damage, loss, temperature excursion, seal breach, route closure, severe weather, border hold, missed pickup, missed delivery, capacity withdrawal, cyber/device compromise and data exposure.

Safety incidents trigger emergency response and required reporting; do not wait for an AI recommendation or ordinary support queue. Alternative routes/providers must pass the same market, corridor, provider, cargo, capacity and contract gates. Any material change requires appropriate party approval.

## 15. Customer visibility and communications

Customer timeline should show meaningful, truthful milestones:
- Booking confirmed.
- Planned pickup/delivery windows.
- Provider/leg responsibility where contract permits disclosure.
- Pickup and handoff.
- In-transit updates with freshness.
- Delay/hold and revised ETA with explanation.
- Out for delivery.
- Delivery outcome and POD availability.
- Exception, amendment and resolution history.

Do not expose private carrier pricing, another customer's data, driver personal details, security-sensitive routes or confidential documents. Essential service, safety, security, disruption and delivery notifications cannot be disabled. Marketing communications require separate consent.

Each notification should have a durable event/outbox record, recipient, locale, channel, delivery state, retry history and provider reference. A failed email must not erase the in-app shipment event.

## 16. Control tower and operational command

Control tower capabilities:
- Cross-shipment and corridor exception queues for authorised operators.
- Planned vs actual milestone view.
- Late pickup/delivery and dwell alerts.
- Stale or conflicting tracking feed detection.
- Capacity/assignment failure and provider response alerts.
- Customs/inspection holds and document gaps.
- Risk, safety and incident escalation.
- Customer-impact prioritisation.
- Provider/facility workload and service performance.
- Audit and evidence drill-down.

Views must be scoped by organisation, role, assignment and purpose. Global operations visibility does not grant unrestricted access to every customer's documents, driver locations or commercial terms.

### Alert governance
Alerts require severity, threshold, source freshness, suppression/deduplication, escalation owner and closure reason. Avoid alert storms. Operators can acknowledge or assign an alert but cannot erase underlying events.

## 17. Documents, data and evidence governance

Document/evidence types may include consignment note, bill of lading, airway bill, delivery order, packing list, invoice supplied by provider, permits, inspection record, seal record, temperature log, incident report and POD.

For each item capture issuer, owner, jurisdiction, version, issue/expiry, verification state, related shipment/leg/stop, access class and retention policy.

Security controls:
- Private storage by default.
- Malware scanning and file type/size validation.
- Short-lived authorised access.
- Tenant and assignment checks on every read/write.
- Immutable audit for upload, view, download, share and replacement.
- Retention and deletion/legal-hold policy.
- Encryption in transit and at rest.
- No public object URLs for sensitive evidence.

## 18. Notifications, offline operation and sync

Driver devices may lose connectivity. The client should:
- Store only minimum required job data in encrypted local storage.
- Queue authenticated event submissions with unique IDs.
- Show queued, syncing, accepted, rejected and conflict states.
- Preserve original event time and server receipt time.
- Deduplicate retries.
- Reject stale or unauthorised commands safely.
- Surface sync conflicts to driver and operations.
- Avoid overwriting newer server state with stale offline state.
- Support remote session/device revocation and local data expiry.

A locally captured milestone is not a server-confirmed shipment event until accepted. The UI must not mislead drivers or customers.

## 19. Security, privacy and workforce safeguards

- Strong organisation and resource-level authorisation.
- MFA for privileged operations, sensitive evidence and administrative actions.
- Least-privilege driver, dispatcher, facility and support roles.
- Device/session registration, revocation and audit.
- Encryption and secure key management.
- Location minimisation, purpose limitation and clear notice.
- No continuous driver tracking outside legitimate operational purpose and applicable legal/contractual limits.
- Role-limited customer and subcontractor visibility.
- No cross-tenant evidence or location leakage.
- Incident response for lost devices, compromised accounts and data breaches.
- Applicable working time, rest, occupational safety, employment and contractor obligations reviewed per jurisdiction.
- Accessible interfaces, language support and safe reporting channels.
- Performance metrics must account for route, traffic, facility dwell, customer changes, weather and data quality; no unfair automated penalties.

## 20. AI and automation policy

AI may assist with drafting dispatch plans from approved constraints, summarising shipment timelines, predicting ETA with confidence and provenance, detecting likely delay/dwell/duplicate scans, suggesting eligible alternatives, extracting document metadata for human verification, drafting communications and forecasting demand from lawful data.

AI may not dispatch or reassign a driver without authorised workflow approval, override eligibility, instruct unsafe driving, falsify GPS/milestones/custody/customs release/POD, decide liability/discipline autonomously, expose private driver location, alter a binding route/price/contract without consent or close serious safety incidents without accountable human review.

Record model/version, data sources, confidence, decision explanation and human approval for material AI-assisted actions.

## 21. Metrics and service performance

Measure by corridor, mode, provider, facility and customer cohort with adequate sample sizes:
- On-time pickup and delivery against agreed windows.
- Pickup/delivery success and first-attempt success.
- Transit time and variability.
- ETA accuracy and confidence calibration.
- Dwell and facility turnaround.
- Handoff acknowledgement and discrepancy rates.
- Damage, loss, claims and incident rates.
- Exception frequency, time to acknowledge and time to resolve.
- Tracking coverage, freshness and event completeness.
- Assignment acceptance and cancellation.
- POD completeness and verification time.
- Customer communication timeliness.
- Cost and service performance where data is contractually available.

Show sample size, period, definitions and data freshness. Give providers a correction/dispute path. Do not publish comparative rankings based on tiny or biased samples.

## 22. Integration architecture

Integrations may include carrier TMS, telematics/GPS, mobile devices, warehouse systems, terminal/port systems, customs/broker systems, mapping/routing, weather, traffic, IoT sensors and customer ERP/TMS.

Each integration requires provider identity, contract/data rights/purpose, sandbox and production credential separation, signed/authenticated webhooks, replay protection, schema versioning, idempotency, rate limits, cost controls, provenance/freshness, retry/dead-letter recovery, graceful degradation, retention/deletion controls and security review.

Do not purchase or enable paid feeds until a pilot proves business value, coverage and total cost. Never scrape or reuse restricted provider data without permission.

## 23. Existing KRIM evidence and implementation caution

Earlier read-only Package J schema inventory identified `krim_shipments`, `krim_shipment_legs`, `krim_shipment_parties`, `krim_operational_execution_events`, `krim_documents`, `krim_document_records` and notification outbox/delivery/preference/event tables. Earlier Packages O and Q defined provider, driver, vehicle, capability, custody, assignment and evidence requirements. These documents do not prove current implementation completeness.

Before code or schema changes, inspect exact columns, constraints, indexes, triggers, grants, RLS policies, SECURITY DEFINER functions, Edge Functions, storage policies, API callers, mobile flows and audit behaviour in both production and staging. The earlier audit found divergent migration histories and staging reference-data gaps. Do not blindly copy production data, push migrations or rewrite history.

Prior snapshots showed a small and unverified operating network and blocked operational market controls. Recheck live state before making claims. Never create real assignments, driver profiles, route activation or shipments as part of documentation work.

## 24. Implementation roadmap

### Phase 1 — Execution journey audit
Trace current shipment, leg, assignment, event, tracking, POD and notification flows. Map driver/dispatcher/carrier/operations pages to endpoints and tables. Inspect role boundaries, RLS, storage, event provenance and integration secrets. Identify duplicated status models and legacy pages.

### Phase 2 — Canonical event and custody model
Define event catalogue, state transition matrix and actor authority. Define stop/leg/assignment/custody ownership. Define offline sync, idempotency and event correction strategy. Define retention, location privacy and evidence policy.

### Phase 3 — Synthetic staging execution
Create synthetic customer/provider/driver/vehicle/facility data in isolated staging only. Test one simple road leg with simulated events before multimodal complexity. Test driver offline/online operation and conflict recovery. Test private POD upload and cross-tenant access denial. Keep production routes and markets blocked until approved.

### Phase 4 — Narrow controlled pilot
Select one legally cleared corridor and service with verified provider, driver, vehicle, capacity, insurance, contract and support. Obtain provider/customer consent and clear responsibility matrix. Start with human dispatch oversight and low volume. Define safety escalation, incident, claims and stop criteria. Compare planned/actual milestones and reconcile every shipment.

### Phase 5 — Scale and integrations
Add modes, facilities and corridors only after repeatable performance. Integrate carrier systems and licensed tracking feeds where justified. Introduce predictive analytics only after sufficient clean, lawful data. Add enterprise control tower, network planning and automation progressively.

## 25. Mandatory acceptance tests

1. Only a confirmed booking can enter dispatch planning.
2. Operationally blocked market/corridor prevents dispatch.
3. Provider, driver, vehicle and capability eligibility are rechecked at dispatch and departure.
4. Expired licence, insurance, permit or qualification blocks the relevant assignment.
5. Driver/vehicle overlapping assignments are detected and prevented.
6. Capacity cannot be double-booked across provider and subcontractor records.
7. Assignment offers, acceptance, decline, expiry and reassignment are fully audited.
8. Only authorised dispatchers can assign or reassign.
9. Driver sees only current authorised tasks and minimum required data.
10. Customer cannot access private driver personal data or another tenant's shipment.
11. Pickup event records source, actor, timestamp and required evidence.
12. Cargo discrepancy blocks progression or creates the configured exception.
13. Departure cannot occur before required loading/readiness checks.
14. Tracking identifies source, freshness, precision and last update.
15. Stale GPS is never presented as live location.
16. Duplicate, delayed and out-of-order events are handled deterministically.
17. Impossible location jumps and suspicious feed conflicts are flagged.
18. Offline events sync idempotently and retain original/received timestamps.
19. Stale offline state cannot overwrite newer server state.
20. Handoff requires releasing and receiving party evidence under policy.
21. Customs/inspection hold cannot be cleared without authorised evidence.
22. Alternative routing rechecks the same eligibility and contract gates.
23. Incident reporting provides immediate safety escalation and audit history.
24. Delivery evidence is access-controlled and linked to the correct leg/stop.
25. POD verification rules are enforced before configured completion.
26. Partial, refused, damaged and failed delivery are distinct outcomes.
27. Shipment completion requires all configured legs and outstanding critical exceptions resolved.
28. Essential operational notifications are durable and cannot be disabled.
29. Notification failure does not erase the operational event and can be retried.
30. Driver location is collected and exposed only for an authorised purpose and period.
31. AI cannot override safety or make unauthorised dispatch decisions.
32. Support/admin access to location and evidence is purpose-limited and audited.
33. Carrier/telematics webhooks are authenticated, signed, deduplicated and replay-protected.
34. Integration outage produces stale/degraded status, not fabricated updates.
35. Performance metrics show definitions, sample size and freshness.
36. Providers can dispute incorrect performance evidence through an auditable process.
37. Staging synthetic events cannot modify production shipments or notify real customers.
38. Every state transition and correction preserves event history and actor attribution.

## 26. Immediate next actions

1. Audit current shipment execution and driver/dispatcher journeys in the repository.
2. Map shipment, leg, event, assignment, custody, tracking, POD and notification schemas.
3. Verify RLS and private storage isolation with synthetic multi-tenant identities.
4. Implement event/state contracts before adding new status buttons or dashboard counts.
5. Build a simulated single-leg pickup-to-delivery journey in staging.
6. Test offline driver sync, handoff, POD, notification retry and exception recovery.
7. Revalidate market/provider/driver/vehicle/route activation before any real pilot.
8. Keep production untouched until reviewed, tested and explicitly approved.

## 27. Change record

Documentation-only architecture proposal. No application code, database schema/data, Auth, Storage, payment, provider, driver, vehicle, route, assignment, tracking integration, shipment, customer notification or deployment was changed.
