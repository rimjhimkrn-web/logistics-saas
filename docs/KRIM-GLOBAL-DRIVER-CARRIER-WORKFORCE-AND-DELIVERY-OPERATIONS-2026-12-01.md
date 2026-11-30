# KRIM Global Driver, Carrier Workforce & Delivery Operations
**Package Q — 1 December 2026**

Status: global operating architecture proposal. This document does not certify a driver, vehicle, carrier, licence, route, dispatch, delivery, payment or jurisdiction as operational.

## 1. Executive direction

KRIM's driver ecosystem is the execution layer connecting approved logistics capacity to real-world pickup, transport, custody handoffs and delivery. It must work as a coordinated workforce and fleet operating system—not merely a driver-facing mobile screen.

The ecosystem serves:
- Drivers employed by carriers and logistics providers.
- Independent owner-operators and legally eligible contractors.
- Fleet owners, dispatchers and transport managers.
- Last-mile delivery partners and local delivery teams.
- Freight forwarders and multimodal operators coordinating subcontracted legs.
- Warehouse/yard personnel involved in custody handoffs.
- KRIM network operations staff with strictly scoped oversight.

Global architecture must support different transport modes, vehicle classes, languages, units, time zones, labour models, licence regimes, road rules, insurance requirements, privacy laws and safety standards. A common software workflow must not erase local legal differences. Each driver, vehicle, service and corridor must be independently eligible before assignment.

## 2. Core operating principles

1. Safety before speed, utilisation or revenue.
2. Driver and vehicle eligibility is checked for the specific task, jurisdiction, cargo and date.
3. Carrier/provider remains responsible for employment, engagement, supervision, payroll and statutory obligations unless a separately reviewed contract and lawful operating model say otherwise.
4. KRIM must not imply it employs, insures, licenses or supervises a driver when it does not.
5. Driver location is collected only for a clear operational purpose, with notice, access limits, retention and jurisdictional controls.
6. Dispatch decisions and changes are auditable and explainable.
7. Human escalation remains available for unsafe instructions, harassment, accidents, cargo issues and emergencies.
8. Offline-first capture is essential where network connectivity is unreliable.
9. Proof of delivery must be evidence-based, tamper-evident and privacy-protective.
10. Payments to drivers must follow the actual carrier/employer/contractor relationship and approved legal/payment rails; KRIM must not become a payroll or freight settlement intermediary by accident.

## 3. Workforce and organisation model

Keep the following entities distinct:
- Person identity.
- Driver profile and verified identity evidence.
- Driver engagement relationship (employee, owner-operator, contractor or other locally valid type).
- Carrier/provider organisation.
- Organisation membership and role.
- Fleet owner and vehicle ownership/lease relationship.
- Vehicle and equipment record.
- Driver-to-vehicle assignment for a bounded period.
- Driver qualifications, licences, endorsements and training.
- Insurance and policy coverage.
- Duty/availability schedule.
- Dispatch task and route plan.
- Shipment, leg, stop and custody event.
- Incident, safety report and support case.
- Compensation/payroll records owned by the responsible employer/provider.
- Consent, location-sharing notice and audit history.

A driver may work with more than one organisation only where legally permitted and contractually disclosed. Each organisation must manage its own members, vehicles, schedules and assignments. The system must not assume that a driver's personal account grants access to all carrier data.

## 4. Driver lifecycle and verification

Recommended lifecycle:
1. Discovered / invited.
2. Application started.
3. Identity and contact verification.
4. Engagement relationship declared.
5. Licence and endorsements submitted.
6. Qualification and training review.
7. Background/safety checks only where lawful, proportionate and consented/authorised.
8. Medical/fitness evidence only where legally required and handled as highly sensitive data.
9. Insurance and work eligibility review as applicable.
10. Vehicle/equipment linkage.
11. Carrier and KRIM network review, with roles clearly separated.
12. Conditional pilot or restricted access.
13. Active and eligible for specified work.
14. Suspended/restricted/expired.
15. Offboarded, with records retained or deleted according to law and contract.

Verification must be granular:
- Identity: identity document authenticity and match, with secure restricted access.
- Licence: issuing jurisdiction, class, endorsements, validity, restrictions and verification source.
- Training: cargo, vehicle, dangerous goods, temperature control, customer-site and safety qualifications as relevant.
- Work eligibility: only where required by law and lawful to process.
- Insurance: policy holder, covered activity, vehicle, geography, limits, exclusions and expiry.
- Carrier engagement: current relationship and authority to dispatch.
- Re-verification: expiry reminders, periodic checks and event-triggered review.

Never treat a self-uploaded image, profile badge, AI extraction or an unverified external search result as conclusive verification. Store evidence provenance, reviewer, decision, timestamp, expiry and reason. Keep medical, identity and background data out of ordinary dispatcher screens.

## 5. Vehicle, equipment and fleet readiness

Vehicle records should include:
- Registration jurisdiction and identifier.
- Vehicle class/body type and permitted use.
- Ownership, lease or authorised operating relationship.
- Capacity by weight, volume, pallet/slot count and relevant dimensions.
- Equipment: trailer, reefer, liftgate, restraints, temperature sensors, hazardous-goods equipment and other capabilities.
- Inspection/fitness/roadworthiness evidence and expiry.
- Insurance and policy linkage.
- Emissions/environmental class where relevant.
- Maintenance state and out-of-service periods.
- Driver compatibility and required licence class.
- Permitted geography, restrictions and operating hours.

Do not assign based solely on nominal vehicle capacity. Validate actual usable capacity, equipment condition, legal restrictions, cargo compatibility, route constraints, driver hours and insurance for the assignment window.

Fleet states should distinguish declared, documents pending, verified, available, reserved, assigned, in transit, maintenance, out of service, expired and retired. Stale vehicle data must fail closed for regulated or safety-critical requirements.

## 6. Dispatch and assignment engine

Dispatch input:
- Confirmed provider work order / shipment leg.
- Pickup and delivery stops, time windows and timezone.
- Cargo type, weight, dimensions, handling and legal restrictions.
- Service commitment and customer instructions.
- Eligible carrier/provider and subcontracting chain.
- Driver qualifications, duty availability and working-time limits.
- Vehicle/equipment eligibility and capacity.
- Route, road, border, weather and site constraints where available.
- Insurance, permits and documents.
- Customer/site access requirements.
- Expected custody and handoff points.

Assignment process:
1. Validate that the shipment leg and provider work order are authorised and confirmed.
2. Check corridor/service activation and provider eligibility.
3. Filter drivers and vehicles by legal, safety, capability, availability and time constraints.
4. Calculate feasible schedule, rest periods, route and stop windows.
5. Rank feasible options using transparent operational criteria.
6. Present offer to authorised dispatcher/driver as applicable.
7. Record acceptance or rejection and reason.
8. Revalidate critical eligibility immediately before dispatch.
9. Issue a versioned dispatch instruction and customer/provider notification.
10. Monitor progress and handle exceptions with audit history.

No AI ranking may override licence, hours-of-service, cargo, insurance, vehicle or legal eligibility. A dispatcher must not be able to force an unsafe assignment through a simple override. Any permitted exception requires documented authority, reason and audit.

## 7. Driver app / workspace

Core driver capabilities:
- Secure sign-in, MFA/step-up where appropriate and device/session management.
- Driver identity and qualification status.
- Assigned work and clear next actions.
- Route and stop sequence with navigation handoff.
- Cargo and handling instructions.
- Pickup, loading, departure, arrival and delivery workflows.
- Barcode/QR scanning and permitted sensor input.
- Custody handoff and recipient confirmation.
- Photo/document capture with privacy guidance.
- Delay, refusal, damage, shortage, access failure and safety incident reporting.
- Dispatcher messaging and emergency escalation.
- Availability/duty status and legally appropriate break prompts.
- Offline capture and later secure sync.
- Work history and status of submitted evidence.
- Accessibility, language and unit preferences.

Driver experience requirements:
- Large touch targets and readable outdoor contrast.
- Minimal interaction while vehicle is moving; unsafe interactions must be blocked or deferred.
- No instruction to use a phone while driving.
- Voice/navigation integration only where lawful, safe and supported.
- Low-bandwidth operation and clear sync status.
- Localised road, date, time, address and unit formats.
- Clear distinction between planned route and actual navigation directions.
- No hidden tracking or misleading battery/network indicators.

## 8. Assignment and work status lifecycle

Suggested work lifecycle:
Draft → Eligible → Offered → Accepted → Assigned → En route to pickup → Arrived at pickup → Loading → Picked up → In transit → Arrived at handoff/delivery → Unloading → Delivered / Partially delivered / Failed / Refused → Evidence review → Closed.

Alternative exception states include cancelled, reassigned, delayed, held, returned, damaged, missing cargo, vehicle breakdown, driver unavailable, unsafe conditions and border/customs hold.

Every state transition should record:
- Shipment and leg reference.
- Actor and organisation context.
- Device/server time and canonical UTC timestamp.
- Local timezone and reported location precision.
- Event source and confidence.
- Previous/new state and reason.
- Related documents, scans or evidence.
- Idempotency/event identifier.
- Sync state and audit reference.

Do not overwrite history when a dispatch is changed or reassigned. Preserve original instructions and a versioned record of who changed what, when and why.

## 9. Route, navigation and live location

Route planning may integrate mapping, traffic, toll, road restriction, weather, border and telematics providers. Do not build or claim a global map/traffic data network before licensed data access and operating coverage exist.

Location controls:
- Explain what is collected, why, when and who can see it.
- Collect only during an active work purpose or other clearly disclosed lawful period.
- Distinguish live, delayed, last-known and unavailable location.
- Show precision and source where operationally relevant.
- Avoid continuous tracking outside authorised work periods.
- Restrict precise location to assigned shipment/dispatch roles.
- Audit sensitive access and exports.
- Apply retention schedules and deletion/anonymisation rules.
- Support local legal rights and worker consultation requirements.

Geofences may suggest arrival/departure events but must not alone establish pickup, custody transfer or delivery. GPS spoofing, poor signal and device sharing must be considered. Manual corrections require reason and provenance.

## 10. Pickup, custody and handoff

At pickup:
- Validate authorised pickup location and time window.
- Confirm driver and vehicle assignment.
- Record cargo/package count and visible condition as appropriate.
- Capture loading/collection evidence under customer/provider rules.
- Record exceptions, seal/container identifiers and temperature readings when required.
- Identify the person/organisation transferring custody.

At each handoff:
- Identify releasing and receiving parties.
- Record date/time, location, leg and cargo identifiers.
- Capture quantity/condition and discrepancies.
- Record seal state and required documents.
- Obtain acknowledgement from authorised participants.
- Preserve chain-of-custody continuity.

A driver scan or photo does not automatically prove legal custody transfer. Evidence requirements vary by service, cargo, contract and jurisdiction.

## 11. Proof of delivery and evidence quality

POD methods may include:
- Recipient name and role.
- Signature or approved electronic acknowledgement.
- Delivery timestamp and location evidence.
- Package/consignment scan.
- Photos limited to cargo/drop-off context.
- Exception code and reason.
- Seal or temperature record where relevant.
- Customer-specific evidence requirements.

Controls:
- Verify the recipient's authority where required.
- Avoid capturing faces, identity cards, private interiors or unrelated bystanders.
- Mask or restrict sensitive photo metadata.
- Use secure upload, checksum and tamper-evident audit references.
- Record offline capture time separately from server receipt time.
- Flag late uploads, clock drift, duplicate evidence and conflicting events.
- Allow authorised correction/appeal without deleting original evidence.
- Restrict POD visibility to parties entitled under contract and law.

Do not represent an AI-generated summary, geofence event or driver tap as verified POD.

## 12. Safety, incidents and emergency response

Safety workflows must support:
- Road collision and injury.
- Vehicle breakdown.
- Cargo spill, leakage, temperature excursion or hazardous exposure.
- Theft, attempted theft and security threat.
- Driver harassment, assault or unsafe customer/site behaviour.
- Severe weather, road closure and unsafe route.
- Fatigue, illness or fitness-to-drive concern.
- Cargo damage, loss or seal breach.
- Near miss and hazard report.

For imminent danger, instruct the driver to stop safely and contact local emergency services using the applicable local emergency number; do not delay emergency action to complete an app form.

Incident process:
1. Immediate safety and emergency response.
2. Notify carrier/employer and designated responsible contacts.
3. Protect people and secure cargo/site where safe.
4. Record minimum necessary facts and evidence.
5. Preserve relevant telematics, dispatch and communication records.
6. Notify customer/provider and insurer/authority when required by responsible party.
7. Assign investigation and corrective actions.
8. Close only after accountable review.

KRIM must not present itself as emergency service, insurer, employer or legal authority unless formally authorised. No safety report should be penalised merely for being submitted in good faith.

## 13. Working time, welfare and fair treatment

Working-time, rest, tachograph, hours-of-service, wage, minimum-pay, break, contractor classification and worker consultation rules differ by jurisdiction and transport type. Encode jurisdiction-specific policies only after qualified local legal review and authoritative source verification.

The platform should:
- Track duty/activity only where lawful and necessary.
- Support mandated rest and driving limits.
- Avoid incentivising unsafe speed or skipped breaks.
- Make work instructions and compensation terms transparent through the responsible provider.
- Provide a safe way to decline or report unsafe work.
- Support accessibility and reasonable accommodation where required.
- Prevent discriminatory dispatch ranking.
- Avoid opaque worker scoring and automated punitive decisions.
- Give drivers access to relevant work history and correction channels.

KRIM must not determine employee/contractor classification solely from a software setting or label.

## 14. Compensation, payroll and settlement boundaries

Driver compensation may be hourly, salaried, per-trip, per-stop, per-distance, contractual or another lawful model. The responsible employer/carrier/provider must own payroll, statutory deductions, payslips, benefits, tax reporting and worker obligations unless a separately reviewed arrangement lawfully assigns a task to KRIM.

Under KRIM's current model:
- KRIM does not collect or hold provider freight payments.
- KRIM does not settle carrier freight funds.
- KRIM does not pay drivers from freight collections.
- Driver wages or contractor fees remain between the responsible provider and worker.
- KRIM may provide software records or integrations but must not represent them as payroll services without proper legal, tax, banking and provider approval.
- Any KRIM software/referral/coordination fee is separate, transparently contracted and accounted for.

Do not enable wallets, cash advances, driver payout rails, fuel advances, escrow or split settlements as a shortcut. Require a separate approved business model, jurisdictional review, provider contracts, regulated payment partner and reconciliation controls before implementation.

## 15. Driver communications and notifications

Essential notifications include new/changed assignment, cancellation, pickup/delivery instruction, schedule changes, safety alert, credential expiry, vehicle issue, customer/site access change and incident response.

Requirements:
- Durable in-app event/history.
- Delivery outbox and idempotency.
- Per-channel attempts, retry and failure status.
- Clear sender and authority.
- Localised templates and time zone.
- Acknowledgement for safety-critical instructions where operationally required.
- Escalation if an urgent message is not acknowledged.
- No reliance on push/email as the only record.
- Marketing separate from operational/safety notices.
- No sensitive document or personal data in lock-screen payloads.

A driver must be able to see the current valid dispatch instruction and identify superseded versions. Messaging must not encourage phone use while driving.

## 16. Carrier and dispatcher workspace

Carrier operations workspace:
- Driver roster and qualification/expiry status.
- Fleet and equipment readiness.
- Availability and duty planning.
- Dispatch board and unassigned work.
- Assignment acceptance and reassignment.
- Route/stop monitoring.
- Exceptions and incidents.
- Pickup/POD evidence review.
- Maintenance and out-of-service flags.
- Compliance and audit records.
- Driver communication history.
- Provider-owned compensation records/integration status where lawful.
- Performance and service quality reporting.

Dispatcher permissions must be scoped to their organisation, permitted facilities, services and shipment legs. Bulk exports and sensitive evidence access require additional permission and audit.

## 17. Performance, fairness and quality

Measure:
- Assignment offer/acceptance and response times.
- On-time pickup and delivery by valid service commitment.
- Event freshness and tracking coverage.
- Failed delivery, refusal and reattempt rate.
- Cargo damage, loss and incident rates.
- POD completeness and evidence dispute rate.
- Vehicle utilisation with legal/maintenance constraints.
- Driver availability and schedule stability.
- Customer/site feedback and complaint resolution.
- Safety training and qualification currency.

Do not score drivers solely on speed, raw GPS traces, customer star ratings or automated inference. Adjust for route, traffic, weather, cargo, customer delay, site access and other factors outside driver control. Give drivers visibility into consequential performance data and a correction/appeal path. Paid placement must never affect dispatch safety eligibility.

## 18. Security, privacy and device controls

- Tenant-scoped RLS and server-side authorisation for all driver, fleet, shipment and evidence records.
- MFA/step-up for privileged dispatcher and fleet actions.
- Secure device registration and revocation.
- Short-lived access tokens and protected offline queues.
- Encrypt sensitive evidence in transit and at rest.
- Private storage, signed short-lived access and malware scanning.
- Separate medical, identity, background and incident evidence.
- Audit all access, exports, status overrides and support access.
- Prevent one carrier from enumerating another carrier's drivers, vehicles or shipments.
- Remote logout/revocation for lost devices.
- Detect unusual account/device sharing without automatic punitive action.
- Location access must be purpose-limited and auditable.
- Data retention and cross-border transfer must follow applicable law.

## 19. Global localisation and interoperability

Support:
- Country-specific licence and vehicle taxonomies.
- Local road rules, driving-side conventions and units.
- Multiple languages and scripts.
- Local address formats, postal codes and geocoding confidence.
- UTC event storage plus IANA timezone context.
- Metric and US customary units with explicit conversion provenance.
- Offline and intermittent-network operation.
- Local emergency and escalation contacts maintained from authoritative sources.
- Carrier telematics, ELD/tachograph, GPS, barcode, RFID, mobile device and warehouse systems through versioned integrations.
- Open APIs, webhooks and event schemas with idempotency and replay controls.

Do not assume one country's driver licence, safety qualification, insurance or hours-of-service rule is valid in another.

## 20. AI and automation boundaries

Permitted assistive uses after validation:
- Document extraction with human verification.
- Suggested dispatch candidates after hard eligibility filters.
- ETA and exception-risk estimates with confidence and source.
- Route anomaly detection.
- POD completeness checks.
- Translation and message summarisation.
- Maintenance and credential-expiry reminders.

Human approval or responsible-party decision is required for:
- Driver/vehicle verification and suspension.
- Safety-critical dispatch overrides.
- Employment/contractor classification.
- Customs/legal declarations.
- Accident and insurance determinations.
- Compensation, payroll, deductions or payouts.
- Claims acceptance and liability.
- Disciplinary or consequential worker scoring.

AI must not fabricate a location, signature, POD, licence status or completed milestone.

## 21. Existing KRIM driver ecosystem evidence boundary

Prior project context establishes that:
- The next ecosystem after Partner and Customer is Driver.
- A driver page inventory and staging review workflow were previously discussed, but a current deduplicated total and complete route list have not been independently revalidated in this package.
- The user specifically wants the unwanted “KRIM DRIVE · DRIVER OPERATIONS / Public review preview / Read only” strip removed from the driver preview experience.
- Driver pages should use the KRIM homepage identity, official logo/header and working hamburger navigation, not a separate old brand treatment.
- Staging review access must not weaken production authentication or tenant security.
- Existing Supabase audit identified private driver evidence/verification storage in production and a driver evidence bucket in staging; this does not prove object-level isolation or end-to-end verification.
- The project contains multiple partner/customer/driver and shipment-related structures, but presence of pages or tables does not prove a functional driver workflow.

No driver, vehicle, licence, dispatch, shipment, GPS, POD, incident, payroll or payment record was created or changed by this document.

## 22. Phased implementation

### Phase 1 — Driver ecosystem inventory and security audit
- Identify all driver HTML routes and deduplicate by user task, not filename alone.
- Map route, page purpose, shared component, auth requirement and staging entry point.
- Trace driver tables, organisation relationships, RLS policies, storage buckets, Edge Functions and event producers/consumers.
- Identify legacy driver identity and provider relationships.
- Remove obsolete preview branding only through a tested isolated UI change; preserve KRIM homepage identity.
- Confirm staging-only review access and production separation.

### Phase 2 — Driver identity and eligibility
- Synthetic driver, carrier and dispatcher accounts.
- Driver-to-organisation membership and engagement relationship.
- Licence, qualification, insurance and expiry workflows.
- Vehicle/equipment registry and verification.
- Cross-tenant and sensitive-evidence isolation tests.

### Phase 3 — Dispatch and execution
- Confirmed provider work order and leg model.
- Eligibility and availability filters.
- Dispatch offer, acceptance, versioning and cancellation.
- Driver workspace and safe interaction patterns.
- Offline event capture and idempotent sync.

### Phase 4 — Custody, tracking and POD
- Pickup and handoff evidence.
- Leg-level milestones and location provenance.
- Delivery evidence capture and review.
- Exception, refusal, return and reattempt workflows.
- Customer and carrier notifications.

### Phase 5 — Safety and carrier operations
- Incident and emergency escalation.
- Driver welfare and local work-time rules.
- Dispatcher board and fleet maintenance.
- Fair performance and dispute correction.
- Support and audit controls.

### Phase 6 — Global rollout
- Jurisdiction-by-jurisdiction legal and operational packs.
- Approved map/telematics and carrier integrations.
- Language, local units and offline validation.
- Pilot with verified provider, drivers, vehicles and insurance.
- Scale only after safety, service and unit economics evidence.

## 23. Mandatory acceptance tests

1. Driver A cannot access another carrier's drivers, vehicles, assignments, documents or shipments.
2. A driver with multiple organisation memberships must explicitly select an authorised active context.
3. Expired, unverified or incompatible licence/endorsement blocks the relevant assignment.
4. Vehicle capacity, equipment, insurance and inspection must fit the cargo, route and assignment date.
5. A driver cannot be assigned outside lawful availability/working-time rules configured for that jurisdiction.
6. Blocked market/corridor or unverified provider cannot create an executable dispatch.
7. Dispatch cannot be issued before provider work order and shipment leg are authorised/confirmed.
8. Assignment changes preserve version history and notify affected parties.
9. Duplicate mobile retries do not create duplicate pickup, handoff, POD or incident events.
10. Offline events preserve capture time, server receipt time, source and sync status.
11. Geofence arrival alone cannot prove custody transfer or delivery.
12. POD requires configured evidence and authorised recipient rules for the service.
13. Driver photos and documents are private and cross-tenant access is denied.
14. Medical/identity/background evidence is restricted from ordinary dispatcher roles.
15. Precise location is unavailable outside the authorised purpose/window.
16. Location access, export and support access are audited.
17. A driver can report unsafe conditions without being forced to accept the assignment.
18. Emergency workflow never delays contacting local emergency services.
19. Driver cannot be prompted to interact with the app while driving.
20. Safety alerts and current dispatch instructions are durable in-app records.
21. Failed push/SMS delivery does not erase the instruction/history.
22. Reassignment revokes the former driver's access to future sensitive shipment details.
23. Driver performance metrics expose context and correction/appeal process.
24. AI cannot fabricate POD, override legal eligibility or make disciplinary/payroll decisions.
25. KRIM does not collect or settle provider freight funds or pay drivers from freight collections under the current model.
26. Driver wages/contractor compensation are not represented as KRIM revenue or payroll unless a separately approved model exists.
27. Staging preview access cannot grant production driver, carrier or admin access.
28. Localisation does not alter canonical UTC event time, source units or legal record.

## 24. Prioritised implementation register

| Priority | Work | Required evidence |
|---|---|---|
| Critical | Driver/carrier tenant isolation | Synthetic multi-carrier RLS/API tests |
| Critical | Driver and vehicle eligibility | Negative tests for expiry, class, capacity, insurance and restrictions |
| Critical | Dispatch authority and versioning | Work-order, acceptance, reassignment and audit tests |
| Critical | Private driver evidence | Storage object isolation and signed-access tests |
| Critical | Offline event integrity | Duplicate, replay, clock drift and sync tests |
| Critical | POD provenance | Recipient, evidence, source and correction tests |
| High | Driver route/page inventory | Deduplicated route-to-task register |
| High | Location privacy | Purpose, time-window, access and retention tests |
| High | Safety incident response | Scenario drills and escalation ownership |
| High | Carrier operations workspace | Dispatcher role and workflow E2E tests |
| Medium | Telematics integrations | Contract, sandbox, source quality and failure tests |
| Medium | Fair performance analytics | Explainability, context and appeal tests |
| Medium | Payroll integrations | Legal/provider approval and reconciliation evidence |

## 25. Immediate next actions

1. Produce the exact deduplicated driver page inventory and staging links; do not invent a total before scanning the repository.
2. Trace driver identity, organisation membership, vehicle, assignment, shipment-leg, document and incident schema.
3. Audit driver evidence storage RLS and object paths across production and staging without modifying policies.
4. Build a synthetic end-to-end test: carrier creates work order → eligible driver/vehicle selected → driver accepts → pickup → custody handoff → delivery → POD → customer notification → closure.
5. Test two carriers and multiple drivers for cross-tenant isolation.
6. Remove the obsolete driver preview strip and align header/navigation with the KRIM homepage in a separate UI PR after route inventory.
7. Do not invite real drivers or activate routes until provider, driver, vehicle, insurance, labour, legal and safety checks are independently complete.

## 26. Change record

This package creates a documentation proposal only. No driver, vehicle, licence, assignment, shipment, GPS, POD, incident, payroll or payment record; database schema/data; Auth; Storage; provider status; market activation; production code; or deployment was changed.
