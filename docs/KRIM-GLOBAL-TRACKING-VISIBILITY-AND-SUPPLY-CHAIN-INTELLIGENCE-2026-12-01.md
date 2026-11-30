# KRIM Global Tracking, Visibility & Supply Chain Intelligence
**Package U — 1 December 2026**

Status: global architecture proposal. This document does not assert that KRIM currently has live GPS tracking, carrier integrations, verified event feeds, predictive ETA or operational shipment visibility.

## 1. Purpose

Packages S and T establish the transaction and execution foundations: customer request, provider quote, confirmed booking, shipment, legs, dispatch, movement, handoffs and delivery. Package U defines how trustworthy operational facts become an end-to-end visibility service for customers, providers and authorised KRIM operations teams.

The goal is not merely to display a moving vehicle on a map. KRIM must explain what is expected, what actually happened, who reported it, when and where it happened, how fresh and reliable the information is, what is likely next and what action is needed when the plan is at risk.

Global design is mandatory from Day One. Actual visibility coverage depends on lawful data access, provider participation, corridor activation, integration reliability and customer permissions.

## 2. Non-negotiable principles

1. Evidence before display: never invent a location, milestone, customs release, ETA or delivery.
2. Provenance: every material event and observation has a source, actor/integration, event time, receipt time and validation state.
3. Freshness: distinguish live, near-live, delayed, stale, estimated and manually reported data.
4. Uncertainty: ETA is a prediction with range/confidence and assumptions, not a guaranteed promise.
5. One shipment, many legs: consolidate multimodal legs without erasing provider detail or custody boundaries.
6. Tenant isolation: each customer/provider sees only its authorised shipment and contractual scope.
7. Purpose-limited location: driver and vehicle location is not public data.
8. Provider accountability: carrier-originated data remains attributed to that provider.
9. Graceful degradation: when a feed fails, show the last confirmed update and its age.
10. Auditability: preserve original observations and correction history.
11. Fairness: do not use low-quality tracking coverage to unfairly penalise drivers/providers.
12. Human accountability: safety, liability and contractual changes require authorised human action.

## 3. Visibility audiences

### Customer / shipper
Shipment summary, reference and agreed service; planned route and milestone timeline; confirmed pickup, departures, arrivals, transfers and delivery; ETA window and last-updated time; delay/customs/inspection notices; delivery outcome and authorised POD; clear escalation contact. Do not expose other customers' data, confidential provider pricing, sensitive routes or unnecessary driver details.

### Provider / carrier
Own assigned shipments, legs and tasks; provider-originated/shared milestones; feed health and missing events; exceptions requiring acknowledgement; authorised handoff status. No competitor commercial terms or unrelated provider data.

### KRIM operations / control tower
Role- and purpose-scoped cross-shipment view; corridor/provider/mode/facility exceptions; stale/conflicting feed monitoring; planned-vs-actual variance; ETA risk and customer impact; evidence/provenance drill-down; audited support access.

### Enterprise / supply chain
Multi-shipment portfolio and order references; aggregated lane performance and exception exposure; ERP/TMS integration status; role-controlled reporting/export; customer-owned data boundaries.

## 4. Canonical visibility data model

Keep these concepts distinct rather than collapsing them into one mutable status field.

### Shipment visibility aggregate
A projection of an authorised shipment timeline, current milestone, next expected milestone, route/leg progress, exception state, ETA and freshness. It is derived from source records/events, not the only source of truth.

### Operational event
A business fact such as pickup confirmed, departed, arrived, transferred, customs hold/release, out for delivery or delivered. Required attributes:
- Stable event ID and event type/schema version.
- Shipment, leg, stop and related booking identifiers.
- Event occurred-at and server received-at timestamps.
- Source type, source organisation, integration/device identity and actor.
- Location reference and precision where applicable.
- Evidence/document references.
- Original provider event ID and idempotency key.
- Validation/trust state and correction relationship.
- Correlation/causation IDs.

### Tracking observation
A position or telemetry sample, not necessarily a business milestone:
- Latitude/longitude or approved coarse location.
- Device/vehicle/source identity.
- Observed-at and received-at timestamps.
- Accuracy/precision, speed/heading only where permitted.
- Source, purpose context and retention class.
- Quality flags, confidence and validation state.

### ETA prediction
Target shipment/leg/stop; predicted time and range; generated-at; model/version; input event/observation references and freshness; confidence/calibration band; assumptions; superseded prediction link; manual adjustment actor/reason.

### Milestone plan
Versioned expected sequence with target windows, timezone, contractual-vs-indicative classification, dependencies and revision reason. Preserve original commitment and later revisions.

### Visibility subscription
User/org/approved endpoint, scope, event types, channel, locale, purpose, consent/contract basis, status and preferences. Essential service/security notifications remain mandatory; marketing preferences remain separate.

### Exception signal
Derived/reported risk such as missed window, stale feed, ETA deterioration, route deviation, missing handoff, customs hold or integration failure. It references source facts and supports acknowledgement/resolution without deleting facts.

## 5. Event taxonomy and projection

Versioned event catalogue:
- Booking confirmed and shipment created.
- Planned pickup/delivery windows.
- Assignment offered, accepted, declined or changed.
- Driver/vehicle ready.
- Arrival at pickup, loading started/completed, pickup confirmed, departed.
- In transit, waypoint, terminal arrival/departure.
- Transfer arrival, custody released/accepted.
- Customs submitted, query, examination, hold, release (authorised source only).
- Delay, route disruption, weather/traffic impact.
- Destination arrival, unloading, delivery attempt.
- Delivered, partially delivered, refused, damaged, failed delivery.
- POD submitted, verified, rejected or disputed.
- Cancelled, returned, closed.
- Tracking source stale, unavailable, recovered or conflicting.

Separate source facts from derived assessments. A carrier-reported departure is a sourced fact; in-transit is a projection; ETA-at-risk is a derived signal. A derived signal must never masquerade as a provider-confirmed milestone.

### Ordering and correction
- Event time and ingestion time are distinct.
- Valid out-of-order events remain in history; projections recompute deterministically.
- Duplicate deliveries are idempotent.
- Conflicts create reconciliation tasks; no silent overwrite.
- Corrections append a superseding event with reason/actor and preserve the original.
- Late events update history/analytics without misleading duplicate customer alerts.
- Invalid, unauthenticated or replayed messages are quarantined and audited.

## 6. Data source trust and authority

Potential sources include authorised government/border systems; contracted carrier TMS/telematics; authenticated KRIM driver app; verified facility/terminal scans; approved IoT devices; authorised partner APIs/EDI; operations-entered updates with reason/actor; and customer-entered information clearly attributed as such.

There is no universal source ranking: authority depends on event type and contract. Customs release requires authorised customs/broker evidence; a custody handoff requires receiving-party acknowledgement or configured proof.

Each source needs onboarding, data rights, identity/authentication, schema mapping, quality tests, monitoring, revocation and an accountable contact.

## 7. Ingestion and processing architecture

1. Receive API/webhook, EDI, device or authenticated app event.
2. Authenticate source; verify signature, timestamp, replay window and tenant/provider mapping.
3. Apply rate limits, payload limits and schema validation.
4. Store raw message in restricted ingress archive with retention controls.
5. Deduplicate by source plus external event ID/idempotency key.
6. Normalise into canonical event/observation with mapping version.
7. Validate shipment/leg relationship, actor authority, chronology and source entitlement.
8. Quarantine invalid/conflicting messages with recovery queue.
9. Append accepted event/observation to canonical history.
10. Update projections, milestone status, freshness and derived signals.
11. Publish internal domain events through durable outbox.
12. Trigger notifications, APIs, control tower and analytics asynchronously.
13. Record processing outcome, latency, retries and dead-letter status.

Reliability requirements:
- At-least-once delivery with idempotent processing; do not claim end-to-end exactly-once transport.
- Transactional outbox for state change plus publication.
- Bounded exponential retry with jitter.
- Dead-letter queue with ownership, replay tooling and audit.
- Backpressure/circuit breakers for failing providers.
- Per-source quotas and cost controls.
- Versioned schema adapters and compatibility rules.
- Clock-skew tolerance and explicit time validation.
- Separate staging/sandbox and production credentials.
- A source cannot submit events for an unrelated provider/tenant.

## 8. Location privacy and map presentation

### Display classes
- Precise live: only where necessary, authorised, role-scoped, with freshness and purpose.
- Coarse live: approximate region/city/route segment where adequate.
- Last known: last authenticated observation with update age.
- Facility milestone: verified arrival/departure scan, not continuous tracking.
- Manual report: explicitly labelled.
- Unavailable: no current evidence; retain last confirmed milestone and explain.

Default customer experience should be meaningful milestones and coarse location. Exact driver/vehicle coordinates are not the default.

### Privacy controls
- Define lawful basis/contractual authority, purpose and notice by jurisdiction.
- Collect only during an authorised active task where lawful.
- Stop collection when task/purpose ends.
- Do not track personal devices outside defined operational windows.
- Never expose driver phone, home location, unrelated route history or device identifiers.
- Restrict precise coordinates to dispatch/control roles with need-to-know.
- Audit precise-location access and bulk exports.
- Short retention for raw high-frequency coordinates; retain only justified derived milestones longer.
- Provide required access/correction and incident processes.
- Do not assume KRIM is the driver's employer.

### Map rules
Maps are visual aids, not proof of movement or custody. Show source, last update and precision. Do not animate a continuous path from sparse samples. Avoid sensitive facilities/routes and unrelated cargo. If map tiles/routing fail, timeline remains usable.

## 9. ETA and predictive arrival intelligence

### Distinct ETA layers
1. Contractual delivery window: agreed commitment and source.
2. Operational plan: current dispatch schedule.
3. Provider estimate: carrier-supplied prediction.
4. KRIM calculated estimate: model-derived with provenance.
5. Actual arrival: accepted event/evidence.

Never blend these into one unexplained date/time.

### Inputs
Planned route/mode; accepted leg schedule and stop windows; authenticated position observations with freshness/precision; comparable lane/mode transit distributions; licensed traffic/weather feeds with timestamps; facility/terminal dwell and cut-offs; authorised customs/border status; known disruptions/capacity; timezone, holidays, DST and local calendars.

### Output
ETA point estimate and credible range; confidence category/calibration; calculated time; data age/missing inputs; main influencing factors; provider-vs-model source; revision history.

### Guardrails
- Do not generate false precision from weak data.
- Suppress or widen predictions when input quality is poor.
- GPS alone cannot infer customs release or border crossing.
- Prediction is never a guaranteed arrival.
- Customer copy should be plain, e.g. “Estimated arrival: 14:00–17:00; last updated 35 minutes ago.”
- Measure calibration by lane, mode, source and forecast horizon.
- Monitor drift and seasonality.
- Human corrections require a reason and preserve original prediction.
- AI cannot change a contractual commitment without required approval.

## 10. Milestone timeline and customer experience

Each event should show description in selected locale; actual/planned/estimated classification; occurred-at in relevant local timezone with UTC audit record; audience-appropriate source label; approved location precision; freshness/verification; authorised documents; delay explanation and next expected action.

Show customer-relevant events, not internal noise. Distinguish “not yet reported” from “did not happen.” Provide searchable shipment reference and accessible non-map timeline, screen-reader labels, responsive layout and sufficient contrast.

## 11. Alerting and proactive exceptions

Signals: pickup/delivery window at risk; ETA deterioration; missing expected event; stale/lost GPS feed; conflicting provider/driver reports; missed appointment/excess dwell; missing custody acceptance; customs/inspection hold; route deviation/geofence anomaly; validated temperature/seal/condition breach; integration authentication failure/outage.

Every signal includes severity, source facts, confidence, impacted parties, owner, acknowledgement deadline, response playbook, deduplication/suppression key and resolution evidence.

Avoid alert fatigue with corridor/mode-specific thresholds, grouped repeated alerts, customer-impact escalation and safety severity. Acknowledgement never deletes source events. Allow audited false-positive feedback and threshold tuning.

## 12. Multimodal end-to-end visibility

A shipment may traverse multiple providers and modes. The consolidated timeline must preserve leg/source/provider provenance, show handoffs separately, avoid implying one GPS feed covers the whole route, indicate visibility gaps, distinguish planned from confirmed execution, reconcile timezones and show when the next provider has not accepted custody.

Cross-provider aggregation does not grant disclosure of confidential subcontractor pricing or unrelated records.

## 13. Notifications

Each meaningful event creates durable notification intent with validated recipient/scope, event/severity, channel/locale, mandatory-service vs optional-marketing class, template version, delivery state/attempts/provider response/retry, deduplication key and suppression reason.

Essential booking, shipment, delay, safety, security, customs and delivery notices cannot be disabled where necessary to perform the service. Marketing has separate consent/unsubscribe. Do not notify on every GPS sample. A failed email/SMS/push must not erase in-app event history. Never send sensitive location or documents to unverified recipients.

## 14. APIs, webhooks, EDI and enterprise integrations

Versioned interfaces: shipment visibility query; timeline/event history; milestone plan/ETA; approved observations; exception/alert state; authorised POD/document access; subscription management; webhook delivery/acknowledgement; enterprise portfolio summary.

Controls: OAuth/client credentials or signed authentication; org-scoped resource permissions; least privilege; cursor pagination and bounded time ranges; idempotency/replay defence; signed outbound webhooks and secret rotation; retries/delivery logs/dead-letter recovery; schema versioning/deprecation; PII minimisation and field filtering; quotas/rate limits/cost metering; synthetic isolated sandbox data. No unauthorised scraping of carrier/customer portals.

## 15. Analytics and supply chain intelligence

Operational metrics: milestone completeness by shipment/leg/source; ingestion latency and success; tracking coverage/freshness; feed availability/error rate; ETA error/calibration; on-time pickup/delivery; schedule adherence; dwell/handoff/border delay; exception detection lead time/resolution; POD availability/verification; notification timeliness.

Network/enterprise insights: lane reliability and transit variability; provider visibility coverage/data quality; facility dwell; mode/corridor disruption; portfolio exposure where contractually authorised; emissions estimates only with transparent methodology/scope/data quality; cost/performance only from permitted data.

Every metric defines numerator, denominator, included events, window, exclusions, sample size and freshness. No ranking from sparse or biased samples. Provide correction/dispute routes.

Do not sell identifiable shipment, customer, driver or provider tracking data. Aggregate analytics require contractual rights, privacy review, re-identification risk assessment, minimum cohort thresholds and transparent terms. Model training on customer/provider data requires documented lawful basis and permissions.

## 16. Security and governance

- RLS/resource authorisation for every shipment, leg, observation, event, attachment and subscription.
- Server-side provider identity and integration scopes; never trust browser-supplied tenant/provider IDs.
- Private storage for raw payloads and POD.
- Encryption, secret rotation and vaulting.
- Audit precise-location access, event corrections, manual ETA edits and exports.
- Retention by data type and jurisdiction.
- Access reviews and prompt credential revocation.
- Signed webhooks and replay defence.
- Pseudonymisation for analytics where possible.
- Incident response for location exposure, credential compromise and data poisoning.
- Human approval for sensitive bulk export/support access.
- No public share link for precise location or confidential documents.

## 17. Existing KRIM architecture and evidence cautions

Earlier read-only Package J inventory identified shipment, leg, operational execution event, booking, quote, document and notification outbox/delivery tables. Package T defines event provenance, tracking observations, ETA history, control tower and offline execution requirements. These inventories do not establish that needed columns, indexes, policies, triggers, ingestion workers or UI are complete.

Before implementation, inspect production and staging exact schemas, constraints, indexes, triggers, RLS/grants, SECURITY DEFINER functions, Edge Function callers, storage policies, event/outbox retry semantics, provider credentials/webhook verification/logs, customer/partner/driver API wiring, map dependencies/data rights, observability and backup/restore evidence.

Earlier audits found divergent migration histories, staging reference-data gaps, security findings and blocked operational market controls. Revalidate current state; a market row marked active does not mean operational activation. Do not run destructive migrations, copy production data blindly or expose precise location during audit.

## 18. Implementation plan

### Phase 1 — Capability audit
Inventory event producers, shipment/leg status fields, tracking APIs, provider feeds, notification outbox, maps, ETA logic, customer timelines and control tower pages. Map each capability to source, table, policy, endpoint, owner and test evidence.

### Phase 2 — Canonical event/provenance contract
Agree taxonomy, source trust, schema versioning, corrections, idempotency, ordering, timezone and retention. Establish canonical history and derived projections.

### Phase 3 — Synthetic event pipeline
In isolated staging, replay synthetic carrier/driver/facility events. Test authentication, duplicates, out-of-order events, stale feeds, webhook replay, dead-letter recovery and projection rebuild. Do not send real notifications.

### Phase 4 — Customer visibility pilot
Start with a synthetic shipment. A real shipment requires legal, corridor, provider, data-rights, privacy and support approval. Begin with milestone timeline and explicit freshness; add maps/ETA only when source quality supports them.

### Phase 5 — ETA and exception intelligence
Collect sufficient representative lawful history. Establish baseline forecasts, calibration, drift monitoring and human review. Add alerts using measured thresholds and playbooks.

### Phase 6 — Enterprise/global scale
Add multimodal feeds, EDI/API subscriptions, portfolio analytics and corridor benchmarking only after source rights, reliability, cost and security are proven. Activate countries/corridors independently.

## 19. Mandatory acceptance tests

1. Customer sees only shipments of its authorised organisation.
2. Provider sees only its assigned/contracted legs and permitted fields.
3. KRIM operations access is role/purpose-scoped and audited.
4. Unauthenticated/unauthorised source cannot submit tracking events.
5. Webhook signature failure, replay and expired timestamp are rejected/quarantined.
6. Duplicate source event is idempotent.
7. Valid out-of-order event is retained and projection recomputed deterministically.
8. Conflicting events create review task, not silent overwrite.
9. Correction preserves original and correction actor/reason.
10. Event occurred-at and received-at remain distinct.
11. Timezone and DST conversion is correct.
12. Timeline distinguishes actual, planned, estimated and manual updates.
13. Stale data is labelled with update age.
14. Tracking outage never displays old coordinates as live.
15. Map failure does not disable timeline.
16. Precise driver coordinates are not exposed to ordinary customer roles by default.
17. Driver location collection stops when authorised task/purpose ends.
18. Precise-location access and bulk export are audited.
19. ETA shows source, generated time, range/confidence and input freshness.
20. Weak input quality suppresses/widens ETA rather than inventing precision.
21. Customs release requires authorised evidence; GPS alone cannot create it.
22. Provider estimate and KRIM model estimate are distinguishable.
23. ETA revisions preserve history and do not silently alter contractual windows.
24. Material ETA deterioration creates deduplicated exception signal.
25. Alert acknowledgement does not delete source facts.
26. Multimodal timeline preserves leg/provider provenance.
27. Handoff is incomplete until required receiving acknowledgement.
28. Essential service notifications create durable in-app history.
29. Marketing consent does not control essential service/security alerts.
30. Notification retries do not create duplicate customer messages.
31. Notification failure does not erase underlying shipment event.
32. Webhook delivery is signed, retried and recoverable from dead-letter state.
33. API pagination, scopes, rate limits and field filtering are enforced.
34. Synthetic staging data cannot access production or notify real users.
35. Analytics disclose definitions, sample size, period and freshness.
36. Provider performance views include correction/dispute workflow.
37. Aggregated analytics meet privacy and re-identification safeguards.
38. Integration outage produces explicit degraded status and operator alert.
39. Rebuilding projection from canonical events produces same result.
40. Raw high-frequency location follows configured retention/deletion.
41. Manual updates identify actor, reason and source.
42. AI cannot change binding commitment or expose restricted data without approval.
43. Corridor/market visibility claims are backed by current operational evidence.
44. Access revocation applies to API, UI, signed URLs and active sessions within defined policy.

## 20. Immediate next actions

1. Audit current event, tracking, ETA, notification and visibility implementation in repository and Supabase.
2. Map every source, table, endpoint, policy, UI and owner.
3. Build canonical event/provenance contract before adding status controls.
4. Create isolated synthetic feed adapters and replay tests.
5. Test customer/provider cross-tenant isolation and precise-location privacy.
6. Build reliable milestone timeline with freshness labels before map animation.
7. Validate notification outbox, retries and mandatory service-message rules.
8. Add ETA only after source quality and calibration are measured.
9. Keep market/corridor activation blocked until legal, provider, capacity and operational gates pass.

## 21. Change record

Documentation-only proposal. No application code, database schema/data, Auth, Storage, secrets, provider connection, tracking feed, map service, notification, ETA model, market activation, shipment, deployment or production setting was changed.
