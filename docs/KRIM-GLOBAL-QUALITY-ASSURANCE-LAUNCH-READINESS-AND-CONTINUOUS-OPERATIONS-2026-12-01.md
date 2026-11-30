# KRIM Global Quality Assurance, Launch Readiness & Continuous Operations
**Package X — 1 December 2026**

Status: final roadmap architecture and execution control document. This closes the 24-package blueprint, not the production launch. It does not certify KRIM, approve a market, merge outstanding PRs, change application code, alter infrastructure, activate providers, move funds or deploy software.

## 1. Mission and release philosophy

KRIM is intended to become a global logistics operating system, marketplace and partner network. Quality must protect customers, providers, drivers, employees and enterprise users across countries, languages, currencies, modes and legal regimes.

Global architecture can be prepared from Day One; actual service availability is enabled only market by market and route by route after independent legal, provider, commercial, security and operational approval.

Permanent principles:
- Safety, legality, trust and lasting user value outrank speed or growth targets.
- Fail closed for identity, permissions, market activation, provider eligibility, capacity, payments, customs and safety controls.
- Never represent planned, estimated, stale, declared or unverified status as confirmed.
- Protect personal, financial, shipment, location and commercial data.
- Keep human accountability for high-impact decisions.
- Expand only when support, capacity, compliance and unit economics can sustain service.
- No fake reviews, misleading availability, undisclosed paid ranking, dark patterns or guaranteed profit/delivery claims.

## 2. Six independent readiness gates

Every release must pass each applicable gate independently:
1. Product quality: workflows, usability, accessibility, localisation and user value.
2. Engineering quality: code review, build, tests, compatibility, performance and maintainability.
3. Security/privacy: identity, tenant isolation, data protection, vulnerability response, secrets and audit.
4. Operational quality: support, provider capacity, incident response, monitoring, restore and continuity.
5. Commercial/legal readiness: entity, contracts, tax, insurance, provider permissions, pricing, customer terms and lawful payment model.
6. Market/corridor readiness: country and route evidence, providers, facilities, customs, capacity, language, currency and support.

Record each as Not assessed, Blocked, In progress, Passed with conditions or Passed. Critical safety, legal, security or funds-flow blockers cannot be waived by a commercial target.

## 3. Readiness hierarchy and activation

Maintain separate readiness objects for:
- Platform release and product capability/module.
- Legal entity, jurisdiction and country market.
- Corridor/trade lane.
- Provider legal entity, capability and facility.
- Vehicle/driver eligibility.
- Quote, booking and individual transaction.
- Enterprise integration.

A platform release may be safe while a market remains blocked. A provider may be verified for one capability but not another.

Activation lifecycle: Researching → Preparing → Evidence collection → Review → Pilot-ready → Pilot-active → Active → Restricted/Paused → Retired.

Activation is a server-side decision backed by dated evidence, not a frontend badge or client-controlled flag. Recheck eligibility at quote, booking, dispatch, custody handoff and financial action. Emergency pause must be available and audited.

## 4. Current baseline: proven vs unproven

Point-in-time repository and platform audit snapshot; recheck before acting.

### Repository and delivery
- Repository: `rimjhimkrn-web/logistics-saas`, public, default branch `main`.
- Prior repository tree snapshot: 2,395 entries, approximately 2,186 files and 209 directories.
- Prior static/source validation scanned approximately 2,011 files, including more than 1,000 HTML pages. Static checks do not prove user journeys, business correctness, tenant isolation or production health.
- Prior audit identified Pages deployment and smoke-validation workflows. A source-validation pass is not proof of successful staging or production deployment.
- The `main` reference inspected for this package was `1f9d4eb6da8d5b025f6758730b8cc7bfae0d9144`. Workflow-run lookup for that commit returned no runs in the connector's PR-triggered result scope. This does not prove that no workflow exists or no manual deployment occurred.
- Branch protection remains unverified: earlier API access returned 403 and the rulesets query returned empty. Required reviews/checks must be directly confirmed by an authorised repository administrator.

### Architecture proposals and open work
- Package documentation PRs #255–#272 were open drafts, not merged into `main`, not deployed and not operational policy until reviewed and approved.
- PRs #253–#254 and earlier feature/security PRs also require independent review and test evidence. Do not merge a stack of drafts just to mark the roadmap complete.
- Documentation is a blueprint, not implementation proof.

### Platform and infrastructure
- Prior Supabase metadata reported production and staging database projects active/healthy. This does not establish application availability, end-user performance, backup recoverability or SLA.
- Production/staging migration histories were divergent. No blind schema push, migration ledger rewrite or production data copy.
- Prior Security Advisor findings included RLS-enabled tables without policies, authenticated-executable SECURITY DEFINER functions and leaked-password protection disabled. Classify and remediate findings individually; do not mass-edit.
- Cross-tenant runtime tests, full RLS/storage isolation tests and privileged-function review remain unproven.
- Cloudflare staging/production deployment status, DNS/custom-domain readiness, rollback evidence and production release health require direct verification.
- Backup retention, PITR configuration, storage-object backup coverage and restore-drill evidence were not established in prior audits.

### Commercial and operating readiness
- Prior market audit found six configured production markets, but corresponding activation controls showed operational status blocked for all six at that snapshot. Server-side activation control is authoritative; recheck current state.
- Staging reference data was incomplete compared with production; do not copy production data wholesale.
- Provider, driver, warehouse, customs, route and capacity records are not proof of verified real-world capability.
- DNM Logistics preview remains review-only; Xpert Logistics enquiry was Contacted/Awaiting response in the prior record. Neither is to be described as contracted, verified or active without new evidence.
- No completed shipment, recurring revenue, paid customer cohort or positive contribution margin was established in the prior baseline.
- Current India model remains direct provider contracting/payment. KRIM freight collection, custody, split settlement and partner payout remain disabled pending separate legal/provider approval.

**Conclusion:** KRIM has substantial source code, data structures, workflow pages and architecture proposals. It is not yet demonstrated as a globally launch-ready end-to-end logistics operation. Remaining work is safe implementation, integration, testing, legal review and controlled pilots.

## 5. Test strategy and evidence pyramid

Use layered tests with synthetic fixtures unless real data is expressly authorised.

### A. Static and repository checks
HTML parsing, broken links, duplicate IDs, malformed markup, missing assets, JS/TS syntax, lint, type checks, dependency integrity, secret scanning, licence review, code analysis, config validation, environment-secret checks, accessibility lint and asset optimisation.

### B. Unit/component tests
Money/currency/FX/rounding; time zones/DST; shipment/leg/custody transitions; quote validity and price versions; role decisions; mandatory notification rules; idempotency/retry/deduplication/outbox; form validation; localisation and accessibility.

### C. API/integration tests
Authentication and organisation membership; cross-tenant denial; booking conversion and duplicate requests; provider/market rechecks; document upload/access/expiry; notification retries/dead letters; webhook signatures/replay/order/idempotency; synthetic payment/ledger events; timeout, rate-limit and graceful degradation.

### D. End-to-end user journeys
Use browser/mobile-width scenarios and separate synthetic identities for customer, partner admin/operator, driver, warehouse operator, customs specialist, finance user, support agent and platform admin.

Required journeys:
1. Customer enquiry → request validation → provider discovery → quote → acceptance → provider confirmation.
2. Confirmed booking → exactly-once shipment conversion → customer timeline.
3. Partner onboarding → evidence → review → capability-specific approval → controlled listing.
4. Driver onboarding → licence/vehicle evidence → dispatch eligibility → assignment → pickup → custody → POD.
5. Warehouse receiving → inventory movement → pick/pack → dispatch → custody transfer.
6. Customs document submission → human review → hold/release evidence; no invented clearance.
7. Tracking ingestion → freshness/confidence → ETA revision → exception alert.
8. Notification history, essential alerts, retry and marketing preferences.
9. Customer/provider organisation separation, including guessed IDs and direct API calls.
10. Enterprise member/role lifecycle and access revocation.
11. KRIM SaaS quote/contract/invoice/receipt using approved sandbox only.
12. Finance maker-checker, immutable journal and reconciliation using synthetic data.
13. Support escalation and audit trail.
14. Cancellation, partial fulfilment, refusal, damage, dispute and recovery.
15. Mobile offline capture, reconnect, duplicate submission and conflict handling.

### E. Non-functional/resilience tests
Performance, concurrency and load; DB connection saturation; queue backlog; CDN/cache invalidation; network loss and out-of-order events; provider outage/rate limits; backup restore; penetration testing; accessibility; localisation/RTL/time zones; privacy requests; and cost/load tests for maps, AI, messaging, storage and observability.

Every result records build/commit, environment, timestamp, actor/fixture, expected/actual result, evidence, severity and reviewer. A green badge without traceable evidence is not a release gate.

## 6. Global release pipeline

Environments: local/developer → integration → test/QA → staging/release candidate → production.

Keep credentials, user records, storage objects, webhooks, email/SMS endpoints, payment accounts and analytics properties separate. Production data must not be copied to staging without lawful purpose, minimisation, sanitisation and approval.

Pull request process:
1. Isolated feature branch and scoped acceptance criteria.
2. Data-impact and threat assessment.
3. Formatting, lint, type, unit, static, dependency and secret checks.
4. Relevant API/integration and E2E tests.
5. Independent code review and required status checks.
6. Separate review of migrations, RLS, grants, triggers, functions, storage policies and rollback.
7. Immutable build artifact tied to commit SHA.
8. Staging deployment with recorded deployment ID.
9. Smoke, critical journey and security regression tests.
10. Explicit release approval and change window.
11. Promote the same tested artifact to production; do not rebuild a different artifact.
12. Post-deploy health checks and monitoring; rollback/disable affected capability if guardrails fail.

Never merge or deploy a draft PR merely because it belongs to this roadmap. Database migrations need compatibility review, migration rehearsal, backup/restore evidence and production-specific approval. Avoid destructive changes and migration-history rewriting.

Release classes: documentation-only; frontend-only; backend/API; database; security-sensitive; financial; market/corridor activation. Each class has its own change-impact, evidence and approval requirements. Financial releases additionally require legal approval, sandbox proof, maker-checker and reconciliation. Market activation requires a separate evidence pack.

## 7. Production launch gates

A release is NO-GO if any critical item is unknown, failed or unowned.

### Engineering
- Source branch and release commit identified.
- Required reviews and checks enforced.
- Reproducible build and traceable artifact.
- No unresolved critical/high vulnerability without formally accepted mitigation.
- Critical journeys pass on supported devices/browsers.
- Rollback and feature-disable controls tested.
- No unreviewed schema or permission changes.

### Security/privacy
- Authentication, MFA and recovery settings verified.
- RLS and object-storage isolation tested with adversarial cross-tenant identities.
- Privileged functions and service-role secrets reviewed.
- No secrets in frontend, repository or logs.
- Audit logging, access reviews and incident contacts ready.
- Privacy notice, data map, retention and rights reviewed for target market.
- Essential service/security notices cannot be disabled; marketing consent separate.
- Security incident and breach escalation tested.

### Reliability
- Production health endpoints and real-user monitoring verified.
- Logs, metrics, traces and alert routing operational.
- Backup schedule, retention, encryption and restore drill evidenced.
- RPO/RTO approved and tested for critical systems.
- Queue/retry/dead-letter monitoring active.
- Support escalation and on-call ownership staffed.
- Dependency/provider failure and degraded-mode plan tested.
- Cost alerts and resource limits configured.

### Commercial/legal/financial
- Contracting entity and service role confirmed.
- Local permissions, tax and consumer obligations reviewed.
- Partner contracts, service scope, insurance and liability evidence current.
- Pricing, fees, refunds, cancellation and dispute terms transparent.
- Payment provider/bank approval covers exact KRIM service and funds flow.
- Current no-freight-collection model enforced unless separately approved.
- Invoicing/accounting treatment approved by qualified adviser.
- Support capacity and complaint resolution operational.

### Market/corridor
- Market activation control explicitly approved.
- Corridor/provider/capability evidence current and independently reviewed.
- Route, facility, customs, cargo and vehicle restrictions assessed.
- Confirmed capacity and operating contacts available for pilot dates.
- Tracking data source, coverage, latency and limitations disclosed.
- Local language/timezone/currency and support tested.
- Disruption, claims, insurance and contingency plan available.
- Pilot scope, limits, stop conditions and success measures signed off.

## 8. Pilot and controlled launch framework

Do not launch all markets, modes and roles simultaneously.

**Stage 0 — Internal readiness:** synthetic users/data; verify permissions, workflows, audit, security and operations.

**Stage 1 — Design-partner validation:** interviews and review-only previews. Do not imply verification, contract, service availability or guaranteed capacity. Record consent and feedback.

**Stage 2 — Controlled operational pilot:** only after market/corridor/provider/legal readiness. Define one jurisdiction and bounded corridor/service; named verified provider; limited eligible cohort/cargo; confirmed capacity; contracts/insurance/pricing/tax/payment responsibilities; tracking/evidence; shipment/concurrency caps; stop conditions; incident owner; customer communications; daily reconciliation and post-pilot review.

**Stage 3 — Limited production:** expand only after pilot metrics, customer outcomes, incident review, unit economics and support capacity pass.

**Stage 4 — Repeatable expansion:** repeat the evidence pack for each jurisdiction/corridor. Never copy one provider or country approval to another.

## 9. Service operations and support

Assign accountable owners for platform engineering/release, security/privacy, partner verification, customer support/complaints, driver safety, warehouse/customs exceptions, finance/reconciliation, legal/compliance, market activation and data/AI governance.

Severity model:
- P0: critical safety, security, privacy or funds incident.
- P1: widespread outage or material shipment disruption.
- P2: significant customer/partner workflow failure.
- P3: limited defect or routine request.

Each case has ID, severity, owner, timestamps, affected tenant/route, communication plan, evidence and resolution. Customer-facing status must be accurate and must not disclose another party's confidential information. Set support hours/response targets to actual staffing; do not advertise 24/7 unless staffed and tested.

## 10. Incident and crisis response

Lifecycle: Detect → Triage → Contain → Assess impact → Notify accountable owners → Communicate → Recover → Validate → Close → Post-incident review.

Incident classes: safety/injury; shipment loss/theft/damage/custody dispute; account takeover/data exposure; privacy incident; fraud/incorrect charge/unauthorised transfer/ledger mismatch; customs/legal hold; provider/capacity failure; AI error; data corruption/backup failure/deployment regression.

Playbook:
1. Protect people and stop unsafe activity.
2. Disable affected capability/credential without destroying evidence.
3. Preserve immutable logs, events, files and timestamps.
4. Identify affected tenants, people, shipments, systems and jurisdictions.
5. Notify accountable legal/security/operations owners.
6. Meet statutory/contractual notification duties with qualified advice.
7. Communicate facts promptly; never speculate or conceal.
8. Restore known-good state and validate integrity.
9. Reconcile affected shipments, documents, notifications and financial records.
10. Publish root cause and corrective actions with owners.
11. Track actions to verified closure.

AI must not close critical incidents, determine liability or suppress user notifications.

## 11. Business continuity, backup and disaster recovery

Map critical dependencies: identity; customer/partner/driver workspaces; shipment/booking/events; documents/POD; notifications/queues; finance/billing; provider/tracking integrations; monitoring, DNS, CDN and deployment.

For each service tier approve RPO, RTO, backup frequency/retention/encryption, database and object-storage coverage, key/secret recovery, account/geographic separation, restore-test frequency/evidence, post-restore integrity checks and manual continuity procedures.

A backup is not proven until a restore is completed and checked. Test database, storage-object, key/configuration and application redeployment recovery. Keep offline recovery instructions and least-privilege break-glass access. Never claim zero data loss or untested recovery times.

## 12. Observability, service objectives and performance

Measure user-visible outcomes, not just infrastructure uptime.

Proposed pilot objectives for validation—not current performance claims or public SLAs:
- Critical customer request/booking path availability: 99.5% during declared pilot service hours.
- Critical API successful response rate: 99.5%, excluding documented client errors and approved maintenance.
- Core page load: p75 under 2.5 seconds on representative mobile networks.
- Durable in-app record for critical workflow event within 60 seconds.
- Queue age and delivery lag monitored against an agreed threshold.
- RPO/RTO set per service tier only after restore testing.

Observe availability, latency, errors, saturation, frontend route failures, DB pressure, queue age/retries/dead letters, webhook failures/duplicates, notification delivery, stale tracking, auth anomalies, shipment exceptions, provider capacity, reconciliation breaks and external-service costs.

Alerts require severity, owner, runbook, escalation route and noise controls. Dashboards must enforce tenant privacy and role visibility.

## 13. Data quality and AI governance

Every operational fact records source, timestamp, freshness/confidence and verification state. Unknown stays unknown. Corrections preserve prior value, actor, reason and evidence. Retention/deletion/access are purpose-limited and jurisdiction-aware.

AI outputs are labelled as suggestions/estimates where appropriate. Human review is mandatory for provider verification, dispatch exceptions, safety, customs, liability, refunds, finance, sanctions and access suspension. Evaluate hallucination, bias, language performance, prompt injection, data leakage and drift. Record model/version, prompt policy, provenance and reviewer decision for material actions. No training on confidential customer/provider data without lawful basis and permission. Provide manual fallback if AI or external data fails.

## 14. Accessibility, localisation and global UX

Check keyboard navigation/focus, screen-reader labels, semantic structure, contrast, zoom/reflow, reduced motion, touch targets, safe areas, narrow mobile through ultrawide layouts, translation completeness, locale dates/numbers/currency, IANA time zones/DST, RTL where needed, local units/address/phone formats, clear statuses and accessible documents.

KRIM visual identity remains aligned with the approved blue-and-white master design. Status colours convey real operational meaning; readability and contrast take priority.

## 15. Commercial health and responsible growth

Track qualified prospects, verified providers by capability/corridor, quotes, provider-confirmed bookings, completed shipments, on-time performance, claims, disputes, customer satisfaction, paying organisations, MRR/ARR, churn/retention, recognised KRIM revenue, cash collected, receivables, gross/contribution margin, CAC/payback, onboarding/support cost, provider/customer concentration, runway and safety incidents.

Do not treat page views, leads, quoted freight GMV, unconfirmed bookings or expected commission as revenue. Do not grow faster than verified capacity, support, cash and compliance allow.

## 16. Governance and continuous improvement

Assign named accountable owners: product, engineering/release, security/privacy, finance control, legal/tax adviser, partner/network verification, operations/control tower, customer support and market/corridor owner.

Use RACI for releases, data changes, provider approval, corridor activation, financial actions and incidents. Review privileged access. Record decisions, evidence, expiry and dissent. AI coding agents work on isolated branches and scoped tasks; no unrestricted production credentials, self-approval of critical changes or direct production deployment.

Recurring operating cycle:
- Daily: production health, security alerts, shipment exceptions, provider capacity and reconciliation exceptions.
- Weekly: release review, user feedback, defects, support and reliability trends.
- Monthly: financial close, access review, restore evidence, incident themes and market readiness.
- Quarterly: threat model, disaster recovery exercise, vendor/provider review, privacy, cost and resilience.
- Annually or on material change: legal/tax obligations, insurance, contracts, continuity and governance.

Every action has owner, due date, evidence and verified closure.

## 17. Master launch checklists

### Every production release
- [ ] Scope and owner approved.
- [ ] PR reviewed; required CI checks pass.
- [ ] Build artifact tied to commit SHA.
- [ ] Security/privacy/data-impact review complete.
- [ ] Unit/API/E2E tests pass for affected journeys.
- [ ] Tenant isolation and permission regression pass.
- [ ] Migration and rollback reviewed where applicable.
- [ ] Staging deployment and smoke tests evidenced.
- [ ] Backup/restore requirements met.
- [ ] Monitoring, alerting and support ownership ready.
- [ ] Customer communication and release notes prepared.
- [ ] Release approval recorded.
- [ ] Production deployment verified.
- [ ] Post-deploy smoke and critical journeys pass.
- [ ] Rollback/feature-disable readiness confirmed.

### Every market/corridor activation
- [ ] Legal entity, local permissions and tax reviewed.
- [ ] Provider identity and exact capability verified.
- [ ] Contract, insurance and liability reviewed.
- [ ] Capacity and service schedule confirmed.
- [ ] Route, cargo, customs and facility constraints reviewed.
- [ ] Pricing, FX, invoices and payment responsibilities approved.
- [ ] Customer terms, privacy and support localised.
- [ ] Tracking, notifications and exception process tested.
- [ ] Pilot limits, success criteria and stop conditions signed.
- [ ] Server-side activation approved by accountable owner.

## 18. Mandatory acceptance tests

1. No promotion without required approvals/checks.
2. Production artifact SHA matches tested staging artifact.
3. Rollback restores previous known-good release.
4. Kill switch disables capability without destroying data.
5. No secrets in repository or frontend bundle.
6. Staging and production credentials/data isolated.
7. Cross-tenant UI/API/storage/export attempts fail.
8. Role revocation takes effect within defined token/session window.
9. Privileged actions record actor, time, target and reason.
10. RLS/storage policies pass positive and negative tests.
11. Critical booking/quote/shipment browser journeys pass.
12. Duplicate booking cannot create duplicate shipment.
13. Event retry/order preserves integrity.
14. Stale tracking is never displayed as live.
15. Unverified customs/provider facts are never confirmed.
16. Expired driver/vehicle evidence blocks dispatch.
17. Custody/POD binds to exact leg and actor.
18. Essential service/security notices cannot be disabled.
19. Notification retry does not duplicate user-visible events.
20. Documents remain private to authorised parties.
21. Accessibility passes on supported journeys.
22. Locale/timezone/DST/currency/units render correctly.
23. Offline sync handles duplicate/conflicting events safely.
24. Provider outage degrades safely and alerts.
25. Queue backlog/dead letters are visible/actionable.
26. Restore meets approved RPO/RTO.
27. Storage objects and configuration are recoverable.
28. Incident drill identifies affected tenants and preserves evidence.
29. Incident notification follows legal review.
30. Finance journals remain balanced, immutable and reconciled.
31. Current model cannot collect or pay out provider freight.
32. Payment status cannot be client-forged.
33. Market/corridor activation is server-side and evidence-backed.
34. Capability approval does not imply all capabilities approved.
35. Capacity expiry/consumption/release works and cannot be double-counted.
36. Paid placement cannot bypass eligibility.
37. AI cannot autonomously dispatch, clear customs, approve payments or decide liability.
38. AI/external data failure has safe manual fallback.
39. Support case has severity, owner, audit and resolution evidence.
40. Release/market decisions have accountable owners.
41. Public claims match actual operating evidence.
42. Performance objectives measured on representative journeys.
43. Cost alerts prevent uncontrolled external API spend.
44. Access reviews and break-glass use are auditable.
45. Pilot stop conditions pause affected capability only.
46. Post-incident corrective actions close with evidence.

## 19. Prioritised implementation backlog

### P0 — protect the current platform
1. Review open security/booking/partner/driver PRs individually; reproduce tests and resolve review feedback.
2. Verify main-branch protection, required reviewers and CI checks.
3. Reconcile production/staging schema and migrations using schema-only diffs.
4. Complete RLS, storage and SECURITY DEFINER audit with synthetic cross-tenant tests.
5. Confirm backup/PITR settings and perform documented restore drill.
6. Verify staging/production deployment, DNS, artifact, rollback and smoke test.
7. Audit legacy payment/payout endpoints and enforce current no-freight-collection model.

### P1 — prove end-to-end workflows
8. Create synthetic personas and organisations for each ecosystem.
9. Implement automated Playwright journeys for customer, partner, driver and operations.
10. Test quote → provider confirmation → booking → shipment → tracking → POD → notification.
11. Verify document privacy, essential notifications and retries.
12. Complete synthetic finance ledger/reconciliation proof.

### P2 — controlled real-world pilot
13. Complete legal/tax/bank review and permitted KRIM own-revenue model.
14. Verify and contract real providers without overstating status.
15. Select one legally and operationally ready corridor only after evidence.
16. Staff support, incident, claims, safety and escalation.
17. Run limited pilot with strict caps and daily review.

### P3 — responsible scale
18. Improve performance, accessibility, localisation and mobile resilience.
19. Add licensed integrations and enterprise API/EDI on proven demand.
20. Expand corridors/countries only through repeated evidence and measured economics.

## 20. Final blueprint status

The 24-stage global architecture and planning sequence is complete at the documentation/blueprint level. This is not a claim that the platform is built, integrated, certified, deployed, commercially operational or globally available.

The package series is represented by documentation PRs #255–#272. At the time of inspection those PRs were open drafts and not merged into `main`. This Package X document is submitted as a draft PR. The documents must be reviewed, consolidated where necessary and approved before becoming adopted operating policy.

KRIM's next phase is implementation and proof, not another abstract roadmap: prioritise P0 safety, then automated end-to-end journeys, then a narrow compliant real-world pilot. Do not activate all markets or ecosystems at once.

## 21. Change record

Documentation-only proposal on an isolated branch. Repository metadata and open PR state were inspected. No application code, workflow, branch protection, CI setting, database/schema/data, Auth, Storage, secret, Cloudflare configuration, payment, provider, market, corridor, capacity, shipment, financial record or production deployment was changed.
