# KRIM Global Capability Decision Register — 30 November 2026

**Purpose:** Add an evidence-led decision layer over the existing KRIM blueprints, capability map, page register and audit library. This document does not replace those canonical inventories and does not certify any capability as production-ready.

**Repository baseline inspected:** `main`, commit `1f9d4eb6da8d5b025f6758730b8cc7bfae0d9144`. The recursive Git tree contained 2,395 entries: 2,186 files and 209 directories. Keyword-based path classification found files across all major ecosystems. These are repository footprint counts, not unique features, functioning workflows or readiness scores.

## 1. Executive decision

KRIM has a broad product and data foundation, with extensive existing blueprints, pages, audits and backend structures. The next challenge is not to invent another giant feature list. It is to prove the smallest connected business journeys, close integrity/security gaps, and avoid duplicating commodity software.

The repository's existing capability map (16 Nov 2026) classifies Marketplace, OS, Intelligence and Network as partial; fulfilment network activation remains blocked by the absence of independently verified active capabilities, approved pricing and live capacity in that baseline. The integration audit (16 Nov 2026) explicitly says external integration readiness is overstated by some dashboard claims.

**Strategic decision:**
1. Preserve the four connected divisions: Marketplace, OS, Intelligence and Network.
2. Use shared foundations rather than four disconnected products.
3. Build KRIM's differentiated logistics workflows and trust/control layer.
4. Buy or integrate commodity infrastructure where reliable providers exist.
5. Partner for regulated, asset-heavy and jurisdiction-specific services.
6. Defer advanced intelligence and global fulfilment claims until lawful, high-quality operational data and real demand exist.
7. Treat the first repeatable, narrow India workflow as the proof point; keep the architecture global from day one.

## 2. Evidence and interpretation rules

Use the following states per capability:
- **Existing foundation:** code, schema, page or design is present; functionality may not be verified.
- **Implemented / E2E unverified:** relevant implementation evidence exists, but a reproducible end-to-end test is missing.
- **Partial:** some lifecycle or safeguards exist; material gaps remain.
- **Integration architecture only:** interface, documentation or adapter pattern exists; no provider connection has been verified.
- **Connected, test passed:** named provider/environment and repeatable test evidence exist.
- **Operationally verified:** real authorised users/providers completed the workflow with traceable evidence.
- **Commercially validated:** real paying customer, collected/reconciled revenue and measured cost-to-serve exist.
- **Blocked:** a legal, security, data, provider, pricing, migration or operational prerequisite prevents activation.
- **Future / discovery:** hypothesis, not a delivery commitment.
- **Unknown / re-audit:** evidence is stale or insufficient.

A page, table, route, edge function, country record, green dashboard badge or successful CI run is not proof of a functioning business capability. Always record evidence date, environment, scope, test identity and commit/deployment SHA.

## 3. Repository footprint snapshot

Keyword classification of file paths (overlapping concepts assigned to one first-match bucket; not a product-completion metric):

| Path category | Files |
|---|---:|
| Partner | 284 |
| Customer / shipper | 206 |
| Driver | 157 |
| Warehouse | 126 |
| Customs / trade / documents | 113 |
| Transport / shipment / tracking / quote / route | 192 |
| Finance / payment / invoice / payout | 117 |
| Admin / enterprise / operations / analytics | 148 |
| Identity / security / access | 106 |
| Global localisation / country / currency / market | 29 |
| Communications / support / notifications | 37 |
| Engineering / infrastructure / tests / workflows | 284 |
| Other / shared / unclassified | 387 |

The repository also contains substantial existing product documentation, including:
- `docs/KRIM-ECOSYSTEM-CAPABILITY-MAP-2026-11-16.md`
- `docs/KRIM-GLOBAL-ECOSYSTEM-MASTER-STRATEGY.md`
- `docs/KRIM-GLOBAL-OPERATING-BLUEPRINT-AND-LAUNCH-GATES.md`
- `docs/KRIM-END-TO-END-INTEGRATION-STATUS.md`
- `docs/KRIM-SUSTAINABLE-REVENUE-PLAN.md`
- `docs/audits/KRIM-EXTERNAL-INTEGRATION-READINESS-AND-PROVIDER-INVENTORY-AUDIT-2026-11-16.md`
- The large global master page register and global platform readiness register.

**Decision:** do not generate another route-by-route catalogue here. Keep page-level truth in the master page register and audit library; this register focuses on capability ownership and build/buy/partner decisions.

## 4. Four strategic divisions — capability decision map

### A. KRIM Marketplace — demand, discovery and commercial handoff

| Capability | Existing evidence baseline | Decision | Activation gate |
|---|---|---|---|
| Customer enquiry and shipment request | Customer pages, organisation/shipment structures and request workflows | **BUILD / simplify** the differentiated journey | Customer identity, organisation scope, validated cargo/route/mode, duplicate prevention and enquiry persistence |
| Partner discovery and service matching | Partner profiles, service areas, capabilities and corridor structures | **BUILD** matching rules; **PARTNER** for actual service supply | Independently verified partner, current capability, coverage, capacity, schedule and eligibility per service cell |
| Quote request and comparison | Quote and rate-card structures, partner quote pages | **BUILD** commercial workflow; no fabricated rates | Approved positive rate, currency, validity, terms, tax treatment and partner-authorised quote |
| Booking/contract handoff | Quote acceptance and assignment structures | **BUILD** traceable handoff | Explicit customer acceptance, partner acceptance, contract responsibility and idempotent state transition |
| Reviews and service quality | Feedback/performance surfaces | **BUILD** evidence-based quality records | Verified completed service, anti-manipulation controls and dispute/appeal path |
| Premium marketplace features | Strategic concepts | **DISCOVER later** | Demand, measurable value, lawful terms and service capacity |

**Initial operating boundary:** under the proposed India model, customers contract with and pay the service provider directly. KRIM's referral/coordination role and fee require qualified CA/legal review. Do not route freight funds through KRIM.

### B. KRIM OS — operating software for logistics businesses

| Capability | Existing evidence baseline | Decision | Activation gate |
|---|---|---|---|
| Customer workspace and shipment visibility | Customer app and lifecycle pages; shipment/event structures | **BUILD / integrate** shared journey | Customer/tenant isolation, accurate status and end-to-end tests |
| Partner CRM, onboarding and quote workspace | Extensive partner app and verification flows | **BUILD** core lifecycle and trust controls | Real organisation onboarding, evidence review, capability activation and partner acceptance |
| Driver operations | Driver app/modules, assignment, vehicle and POD structures | **BUILD** dispatch/custody workflow; **INTEGRATE** GPS/maps | Verified driver/vehicle, consent, assignment authorization, tracking privacy and POD evidence |
| Warehouse operations | Warehouse pages and inventory/movement structures | **BUILD** domain-specific inventory invariants | Facility/owner isolation, stock ledger, atomic movement, receiving/QC and reconciliation tests |
| Customs/trade workflow | Customs pages, document and country/corridor audits | **PARTNER** licensed filing/execution; **BUILD** evidence/workflow orchestration | Licensed provider per jurisdiction, official-source rules, document custody, clearance evidence and legal review |
| Operations control tower | Operations workspace, exceptions, shipment and event foundations | **BUILD** cross-ecosystem orchestration | Freshness, role scope, actionable exception queues, escalation and audit |
| Finance operations | Invoicing/AP/AR/tax/refund/settlement surfaces | **BUILD** transparent records and reconciliation; **INTEGRATE** regulated rails/accounting | Legal/tax model, separate freight vs KRIM revenue ledgers, reconciled source records; keep freight collection disabled |
| Enterprise workspace | Enterprise pages for multi-branch, finance, documents, analytics, integrations | **BUILD** governance and configurable workflow; **INTEGRATE** ERP/identity where justified | Real enterprise pilot, tenant isolation, support/SLA, security review and willingness to pay |
| SaaS plans/subscriptions/entitlements | Prior audit found no complete dedicated subscription lifecycle | **BUILD only after discovery** a minimal entitlement/billing layer; **BUY/INTEGRATE** payment and tax services as eligible | Customer interviews, paid feature proof, plan/entitlement model, legal and payment approval, sandbox tests |

### C. KRIM Intelligence — decision support

| Capability | Existing evidence baseline | Decision | Activation gate |
|---|---|---|---|
| Operational reporting | Enterprise, operations and finance reports | **BUILD** trustworthy domain metrics | Reconciled source of truth, tenant-safe access and metric definitions |
| AI document extraction / assistance | AI edge function and governance surfaces | **INTEGRATE** model providers; **BUILD** controlled workflow | Data rights, redaction, evaluation set, human review, audit and provider privacy terms |
| Route and freight intelligence | Route/planning and pricing foundations | **DISCOVER / BUILD later** | Sufficient verified lane data, explainability, benchmarking and customer validation |
| Delay/exception prediction | Event and exception foundations | **DISCOVER later** | Reliable labels, data quality, precision/recall measurement and human override |
| Warehouse optimisation | Inventory and movement foundations | **DISCOVER later** | Operational pilot data and measurable improvement |
| Sustainability/emissions intelligence | Strategic concept | **PARTNER + BUILD methodology layer** | Recognised methodology, input provenance, transparent estimates and customer validation |

Do not train or expose cross-customer intelligence using data without lawful rights, contractual permission and privacy-safe aggregation. AI recommendations must not silently authorise dispatch, financial, compliance or safety decisions.

### D. KRIM Network — supply and integration ecosystem

| Capability | Decision | Activation gate |
|---|---|---|
| Carriers, fleet operators, freight forwarders | **PARTNER** for fulfilment; **BUILD** verification/capability registry | Contract, business identity, licence/insurance where applicable, service capability, coverage, capacity, SLA and periodic renewal |
| Drivers and vehicles | **PARTNER / onboard**; **BUILD** credential and assignment control | Identity/credential checks, vehicle compliance, consent, availability and dispatch test |
| Warehouses and fulfilment facilities | **PARTNER** facilities; **BUILD** inventory and facility workflow | Facility verification, operator authority, capacity, service scope, safety and stock accountability |
| Customs brokers and trade specialists | **PARTNER** licensed professionals; **BUILD** coordination/document status | Jurisdictional licence validation and contract; KRIM must not imply it is the licensed broker |
| Technology and data providers | **BUY / INTEGRATE / PARTNER** | Security/privacy review, API contract, support SLA, cost, data rights and tested revocation |
| Insurance, finance and other regulated services | **PARTNER only** unless appropriately authorised | Local legal/regulatory approval, qualified provider and explicit scope boundaries |

## 5. Shared platform foundations — build once, reuse everywhere

| Foundation | Decision | Why it matters / next proof |
|---|---|---|
| Identity, organisations, memberships, roles, permissions | **BUILD / harden** | Central trust boundary; cross-tenant negative tests and MFA |
| Country, region, address, locale, currency, timezone, units | **BUILD canonical data model; integrate authoritative reference sources** | Global correctness; stable codes, source/version and locale tests |
| Market, corridor, service and capability activation | **BUILD** | Fail-closed service availability; evidence expiry and owner approval |
| Shipment, leg, quote, assignment and event model | **BUILD canonical domain model** | One traceable lifecycle across customer, partner, driver, warehouse and operations |
| Document/evidence vault and audit history | **BUILD controls; BUY storage infrastructure** | Ownership, private access, retention, malware handling and audit |
| Notifications and consent | **BUILD orchestration; INTEGRATE delivery providers** | Persistent in-app history, transactional priority, retries, delivery status and channel consent |
| CRM and acquisition | **BUY/INTEGRATE CRM first; BUILD logistics-specific qualification and attribution** | Avoid recreating generic sales software; preserve consent and traceability |
| Product catalogue, plans and entitlements | **BUILD minimal domain model** | Separate product access from payment provider and tax configuration |
| Finance ledger/reconciliation | **BUILD domain integrity; INTEGRATE accounting/payment rails when approved** | Separate freight value, KRIM revenue, provider liabilities, fees, tax and refunds |
| API gateway, keys, webhooks, quotas and logs | **BUY/INTEGRATE gateway where economical; BUILD domain contracts** | Secure external access, idempotency, revocation and observability |
| Analytics and data governance | **BUILD definitions and access rules; BUY warehouse/BI only when justified** | Truthful metrics and tenant-safe aggregation |
| Monitoring, backup, security scanning and CI | **BUY/INTEGRATE commodity tools; configure and test** | Reliability and recoverability without building infrastructure from scratch |

## 6. Build / buy / integrate / partner rules

**BUILD** when the capability is central to KRIM's differentiated logistics workflows, trust model, data model or cross-ecosystem orchestration.

**BUY** when a mature provider can deliver a commodity capability more securely and economically than KRIM can maintain (for example, email delivery, maps, monitoring, identity verification components or accounting infrastructure). Compare data residency, privacy, portability, pricing, uptime and exit costs.

**INTEGRATE** when users need to connect existing systems such as ERP/TMS/WMS, carrier tracking, telematics, accounting, maps, communications or customs systems. Do not label an integration connected until a named provider/environment has passed a documented test.

**PARTNER** when real-world assets, licences, regulated authority, local expertise or fulfilment capacity are required. This includes transport, warehouses, customs brokerage and insurance distribution.

**DEFER** when demand, data quality, legal basis, unit economics or support capacity is unproven.

No provider is selected merely because it appears in a page, dashboard or marketing list. Every provider record must include owner, use case, country/environment, data scope, contract/terms, price, credentials reference (never the secret), test evidence, last health check, support contact and revocation/exit process.

## 7. External integration decision register

The 16 Nov 2026 external-integration audit found the following status. Recheck before any activation:

| Provider / category | Recorded state | Decision |
|---|---|---|
| Supabase | Connected core platform; individual journeys require tests | Retain; harden and test |
| GitHub / Pages | Repository and Pages workflows exist | Retain; verify staging/production deployment evidence separately |
| Telegram founder alerts | Internal path exists; delivery not verified in that audit | Test safely; do not treat provider acceptance as human receipt |
| HubSpot | No verified deployed integration in that audit | Optional CRM integration; connect only when owner authorises and workflow is designed |
| Resend email | Sending/domain/delivery not verified; send path disabled in audit | Defer until domain, sender identity, consent and delivery testing are ready |
| WhatsApp Cloud API | No deployed/verified send path in audit | Defer; use approved manual contact until provider onboarding and consent rules are ready |
| Facebook / Instagram | Business presence, no verified publishing/inbox/lead-sync integration | Keep social links/manual operation; automate later if justified |
| LinkedIn / YouTube | No verified integration path in audit | Manual presence; integrate only for a clear business workflow |
| Razorpay | Technical functions exist; merchant/settlement readiness unverified | Keep freight collection disabled; do not infer merchant approval |
| Cashfree | Legacy functions remain deployed despite discontinuation decision | Do not use; controlled dependency review and retirement plan required |
| Carrier / ERP / TMS / WMS / GPS / port / terminal APIs | Architecture/page references only; no provider-specific E2E proof | Not connected; select one provider only after a real pilot need |

The integration audit specifically warned that some dashboard READY labels were unsupported. Public-facing status must distinguish: Connected & tested; Implemented—not tested; Architecture only; Planned; Disabled; Blocked. Show scope and evidence timestamp.

## 8. Commercial sequence — sustainable, not speculative

1. **First validate a narrow workflow:** a real business problem in partner operations, customer enquiry, quoting or shipment visibility.
2. **Interview target businesses:** carriers, freight forwarders, warehouse operators and shippers; record problem frequency, existing tools, budget authority and willingness to pay.
3. **Pilot software before freight-payment complexity:** a limited KRIM OS workflow with manual onboarding/support and clear pilot terms.
4. **Validate a SaaS offer:** measure active usage, retention, support cost, implementation effort and willingness to pay. Do not publish invented prices.
5. **Validate the referral/coordination model separately:** written agreements, qualified attribution, completed qualifying service, tax/legal review and reconciled fee.
6. **Add integrations only when demanded:** prove time saved, error reduction or revenue impact.
7. **Expand by corridor and market only after gates pass.**

Measure: qualified leads, time-to-quote, quote acceptance, partner response, completed fulfilment, repeat usage, SaaS active usage/retention, collected KRIM revenue, refunds, support cost, acquisition cost and contribution margin. Keep freight GMV separate from KRIM revenue. Never treat registrations, page views, test payments or unpaid invoices as revenue.

## 9. Global capability activation gates

For each country/corridor/service cell, record:
1. Jurisdiction and service scope.
2. Legal entity, contracting party and liability model.
3. Registrations, licences and tax treatment confirmed by qualified sources.
4. Independently verified provider and current capability.
5. Route/mode/cargo/volume restrictions and capacity.
6. Approved pricing and currency/validity.
7. Customs/trade documents and official release responsibilities where relevant.
8. Insurance and claims responsibilities.
9. Customer/partner terms and data/privacy requirements.
10. Payment/invoicing/settlement method, if applicable, approved and tested.
11. Customer support, escalation and service recovery coverage.
12. End-to-end test evidence and owner activation approval.

Market states: Researching → Preparing → Pilot-ready → Active → Paused. A country entry or translated page is not market activation.

## 10. Recommended execution order

| Order | Workstream | Why now | Exit evidence |
|---|---|---|---|
| 0 | Reconcile migration/schema and deployment truth | Prevent unsafe changes and false release confidence | Schema comparison, migration mapping, backup/restore evidence; deployment target and commit verified |
| 1 | Trust and organisation isolation | Foundation for every ecosystem | Separate-identity negative tests for customer, partner, driver, warehouse, finance and admin |
| 2 | One narrow partner-to-customer commercial journey | Prove real demand and service supply | Verified provider capability, approved quote, customer acceptance and auditable direct contracting/payment handoff |
| 3 | Shipment execution and driver custody | Prove fulfilment, not just enquiry | Assignment, dispatch, milestones, exception, POD and customer visibility on one synthetic/authorised pilot |
| 4 | Notifications and support recovery | Prevent silent failures | In-app history, essential alert delivery, retry/idempotency and support escalation tests |
| 5 | Warehouse and customs integrations | Add only where a real pilot needs them | Facility/stock invariants and licensed customs partner workflow tested |
| 6 | Minimal SaaS product and entitlements | Validate recurring software revenue | Paid-feature discovery, entitlement tests, legal/payment approval and a controlled pilot |
| 7 | External integration registry and first provider integrations | Stop unsupported READY claims | Named provider, scope, environment, contract, test evidence, health and revocation |
| 8 | Intelligence and sustainability products | Build from lawful, reliable operating data | Evaluated model/metric, transparent methodology and customer validation |
| 9 | UAE and subsequent market preparation | Expansion after repeatable home-market operations | Full market activation gates and owner approval |

This order is dependency-aware, not a promise that all later work must wait if an independent safe task can proceed.

## 11. Immediate backlog

| Priority | Task | Acceptance criteria |
|---|---|---|
| P0 | Reconcile migration and schema drift before any schema write | Read-only schema diff, object mapping, backup/restore evidence and approved migration plan |
| P1 | Revalidate actual deployment workflow and staging commit | Workflow YAML reviewed, deployment record, exact commit SHA, live health evidence |
| P1 | Cross-tenant isolation regression suite | Separate synthetic identities prove denied cross-organisation reads/writes across core ecosystems |
| P1 | Verify one complete customer-to-partner quote handoff | Approved provider/capability, commercial terms, exact quote ownership, acceptance and audit events |
| P1 | Verify driver assignment through POD | Eligible driver, authorised assignment, custody events and immutable evidence linkage |
| P1 | Correct integration readiness claims | Every public status has provider/scope/test timestamp; unverified READY claims removed or relabelled |
| P1 | Preserve non-custodial commercial guardrail | Negative tests prove no freight collection/settlement paths are enabled for the current model |
| P2 | Notification reliability journey | Booking-created in-app record, history, delivery state, retries and essential/marketing separation |
| P2 | SaaS discovery and minimum product specification | Interview evidence, chosen painful workflow, package hypothesis and willingness-to-pay record |
| P2 | Provider registry design | Provider, scope, region, environment, credential reference, owner, test/health, contract and revocation fields |
| P3 | Advanced AI, route intelligence and emissions | Only after data rights, quality and customer-value evidence |

## 12. Decisions requiring owner approval

- Selecting and paying for any external provider or subscription.
- Connecting CRM, email, WhatsApp, payment, mapping, telematics or other third-party accounts.
- Activating a real country, corridor, service, partner or customer transaction.
- Publishing prices, subscriptions, regulated-service claims or service availability.
- Enabling any payment collection, refund, settlement or payout capability.
- Production database, auth, storage, secret, DNS or deployment changes.
- Merging this register or changing the canonical blueprint.

## 13. Sources and limitations

This register synthesizes repository documents and tree inventory inspected on 30 November 2026, especially the capability map, global ecosystem master strategy, global operating blueprint, integration status and external integration readiness audit. Several source audits are dated 16 November 2026 or earlier and must be refreshed before operational decisions. No provider was connected, no user/partner was contacted, no money was moved, no production configuration changed and no workflow was certified by creating this document.

**Core rule:** Build globally, prove one valuable journey at a time, activate only with evidence, and earn sustainably by delivering measurable value.
