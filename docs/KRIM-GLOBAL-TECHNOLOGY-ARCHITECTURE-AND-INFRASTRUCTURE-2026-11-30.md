# KRIM Global Technology Architecture & Infrastructure Decision — 30 November 2026

**Status:** Proposed architecture baseline for owner review. Documentation only; this is not an implementation, security certification, capacity test or production release approval.

## 1. Executive architecture decision

KRIM should evolve its existing platform as a **global, multi-tenant logistics operating system using a modular-monolith core, managed cloud services and provider integrations**. Do not start a full rewrite or split into microservices now.

Keep the current source of truth:
- GitHub repository: `rimjhimkrn-web/logistics-saas`.
- Cloudflare Pages/Workers as the current web delivery/edge direction.
- Existing Supabase projects for PostgreSQL, authentication, storage and Edge Functions.
- GitHub Actions for source checks and automation.
- Playwright for browser journeys; Postman or equivalent for API checks.

These are the known stack components from prior repository/project audits. Their existence does not prove every environment, deployment, backup, provider connection or runtime workflow is healthy. Refresh actual state before changes.

**Architecture principle:** one canonical domain model, shared trust controls, clear module boundaries, asynchronous integration contracts and market-specific activation gates.

## 2. Target logical architecture

```
Customers | Partners | Drivers | Warehouses | Customs | Finance | Enterprise | Admin
                                  |
                   Responsive web applications / PWA
                                  |
             Cloudflare DNS / CDN / WAF / Pages / Edge
                                  |
              Versioned application API / Edge Functions
                                  |
       Identity & tenancy | Authorization | Rate limits | Audit
                                  |
      ---------------------------------------------------------
      | Marketplace | Shipment OS | Network | Finance | Docs |
      | Notifications | Integrations | Analytics | AI assist  |
      ---------------------------------------------------------
                                  |
        PostgreSQL (canonical records) | Private object storage
                                  |
       Outbox / queues / scheduled workers / webhook handlers
                                  |
   Maps | Carrier | ERP/TMS/WMS | Email/SMS/WhatsApp | Accounting
       Customs partners | Telematics | Payment providers (gated)
```

This is a logical view, not a claim that every box exists or is deployed today. Implement incrementally. Do not create a separate service for each box.

## 3. Application and frontend architecture

### Decision
- Retain the existing responsive web application and page ecosystem.
- Use a shared design system, reusable navigation, form, status, accessibility and localisation components.
- Organise code by business domain and user journey, not by arbitrary page count.
- Prefer progressive enhancement/PWA capabilities where useful; native mobile apps can follow validated operational needs.
- Keep public marketing/discovery pages separate from authenticated workspaces and privileged administration.
- Use feature flags and market/service entitlements to hide unavailable functions; server-side authorization remains mandatory.

### Required quality
- Mobile-first and desktop/ultrawide responsive layouts.
- Accessible keyboard, screen-reader, contrast, reduced-motion and touch behavior.
- Clear loading, empty, success, failure, offline and retry states.
- No customer-facing placeholder claims, false capacity or unverified route availability.
- Global language, date/time, number, currency, address and measurement formatting.
- Preserve KRIM homepage brand standards and common navigation.

### Avoid
- Rewriting every HTML page at once.
- A second parallel frontend or duplicate source repository.
- Relying on hidden buttons or frontend-only checks for authorization.
- Exposing staging preview mechanisms in production.

## 4. Backend architecture: modular monolith first

Use domain boundaries inside the existing backend. Candidate modules:
1. Identity, organizations and memberships.
2. Customer/shipper CRM and enquiry.
3. Partner onboarding, verification and capability.
4. Catalogue, service coverage and corridor activation.
5. Quote, pricing and commercial acceptance.
6. Shipment, legs, assignments and operational events.
7. Driver, vehicle, custody and proof of delivery.
8. Warehouse, inventory and movements.
9. Customs/trade document coordination.
10. Finance records, fees, invoices and reconciliation.
11. Notifications and customer support.
12. Integrations, webhooks and developer access.
13. Analytics, AI governance and reporting.
14. Platform governance, audit and market configuration.

Each module owns its rules and public interfaces. Cross-module writes must use a documented service boundary or transactionally safe operation. Avoid arbitrary client-side writes across unrelated tables.

### When to split a service
Only consider extracting a service when measured needs justify it: independent scaling, fault isolation, release cadence, regulatory/data boundary or provider-specific integration. Require an owner, SLO, runbook, cost model, API contract, data ownership and operational support plan first.

## 5. Data architecture and canonical records

### System of record
PostgreSQL remains the canonical transactional system unless a measured review approves a change. Avoid multiple competing shipment or partner master records.

Canonical concepts should include:
- Person/user, legal entity, organization, membership, role and permission.
- Country, jurisdiction, market, region, location, address and timezone.
- Partner, capability, service area, corridor, equipment and capacity evidence.
- Customer enquiry, quote, quote version, commercial agreement and acceptance.
- Shipment, shipment leg, assignment, custody event, milestone and exception.
- Driver, vehicle, credential, availability and proof-of-delivery evidence.
- Warehouse, facility, inventory item, stock ledger, receipt, movement and count.
- Document, evidence, owner, classification, retention and review state.
- Notification, consent, delivery attempt, idempotency key and audit event.
- Product, plan, entitlement, invoice, fee, refund, tax and reconciliation record.
- Integration provider, connection, environment, credential reference, webhook and sync cursor.

These are conceptual entities, not instructions to create duplicate tables. Reconcile with existing schema before any migration.

### Data rules
- Stable internal IDs; use ISO and provider identifiers as mapped attributes, not primary identity for everything.
- Store event timestamps in UTC; preserve source timezone and local business date where needed.
- Use exact decimal/numeric representations for money; never floating-point arithmetic for accounting.
- Store currency explicitly with every monetary amount.
- Preserve original source documents and immutable evidence metadata where lawful.
- Record provenance, actor, timestamp, reason and correlation ID for material state changes.
- Use idempotency keys for quote acceptance, booking, assignment, payment callbacks and notification jobs.
- Use append-only ledger/event patterns for financial and custody history where appropriate.
- Retention, deletion, export and legal hold must be jurisdiction-aware.

### Migration gate
The production and staging migration histories were previously found to be completely divergent (561 vs 163 records, zero shared version identifiers in the inspected snapshot). Before schema writes: read-only schema diff, object mapping, ownership review, backup and restore test, migration plan, staging rehearsal and explicit owner approval. Never blindly push, reset or rewrite migration history.

## 6. Multi-tenancy, identity and security architecture

Security is a platform foundation, not a final-stage add-on.

- Organization membership is the default business data boundary.
- Users may belong to multiple organizations; every action must resolve the active organization and verify membership and role.
- Enforce authorization on the server/database, not only in UI.
- RLS policies must encode actual ownership and relationship rules; `authenticated` alone is not authorization.
- Use least privilege, MFA for privileged operations, session revocation and secure recovery.
- Never put service-role/secret keys in browsers, mobile bundles or public repository files.
- Keep private documents in private storage with per-object ownership/authorization checks and short-lived access where appropriate.
- Treat SECURITY DEFINER functions as privileged code requiring narrow grants, explicit identity/permission checks, safe search_path and tests.
- Separate production and staging credentials, origins, projects and data.
- Audit privileged actions and sensitive data access.
- Rate-limit public endpoints, protect webhooks with signature verification and replay/idempotency controls.
- Maintain dependency, secret, code and container scans as relevant.

### Mandatory negative tests
Customer A cannot access Customer B; Partner A cannot access Partner B; Driver A cannot access Driver B; warehouse users cannot cross facility/tenant boundaries; non-admin cannot execute admin functions; staging preview cannot authorize production access.

Do not weaken RLS, MFA, verification, triggers or production authorization to make previews or tests pass.

## 7. API, event and integration architecture

### Internal API
- Version public APIs and document request/response schemas.
- Use scoped keys or OAuth-style delegated access for external systems as appropriate.
- Apply per-tenant quotas, rate limits, audit, key rotation and revocation.
- Define stable error codes, pagination, filtering and deprecation policy.
- Keep secrets server-side and redact sensitive fields from logs.

### Events and asynchronous work
Use a transactional outbox or equivalent reliable pattern for important domain events. Workers should:
- Process at-least-once delivery safely.
- Use idempotency and deduplication.
- Retry transient failures with bounded exponential backoff and jitter.
- Send exhausted work to a dead-letter/review queue.
- Preserve attempt history and operator replay controls.
- Never silently discard essential customer/security notifications.

Event examples: enquiry created, quote issued/accepted/expired, shipment booked, partner accepted, driver assigned, pickup completed, exception raised, POD reviewed, invoice issued and notification delivered/failed.

### External integration contract
Every provider integration needs:
- Business owner and user outcome.
- Provider, country/region and environment.
- Data fields exchanged and lawful purpose.
- Contract/terms, privacy/security review and data retention.
- Credential reference in secret manager (never the secret in docs).
- API limits, pricing, uptime/support and incident contact.
- Signature, authentication, idempotency and replay protection.
- Contract tests, sandbox evidence and production verification.
- Monitoring, reconciliation, revocation and exit/export plan.

Do not label an integration connected until a named provider/environment passes a repeatable test and the evidence is recorded.

## 8. Cloud, environments and delivery

### Environments
- Local/development: synthetic data and isolated credentials.
- CI: ephemeral or controlled test fixtures; no production secrets.
- Staging: production-like configuration, synthetic identities/data, safe provider sandboxes and explicit owner preview.
- Production: separate project, domains, secrets, access controls, monitoring and approval.

Staging authentication exceptions must be narrow, time-limited, auditable and impossible to reuse in production. Prefer designated owner preview authorization over general auth bypass.

### CI/CD target
`feature branch → pull request → lint/static/security checks → unit/integration tests → staging deploy → Playwright E2E → owner release approval → production deploy → live smoke/health checks → monitor`

- Pin dependencies and commit lockfiles.
- Generate build artifacts once and promote the same immutable artifact where platform supports it.
- Record commit SHA, build ID, environment and migration version in release evidence.
- Protect main and production environments with review/approval gates.
- Provide rollback or forward-fix procedure and verify rollback readiness.
- Do not equate passing source-level CI with a live deployment test.

### Deployment evidence
For every release record: source PR, commit SHA, workflow run, artifact, staging URL/build, E2E report, approval, production deployment ID, health check and rollback reference.

## 9. Availability, performance and resilience

Set measurable service objectives after measuring real baseline; do not advertise unsupported uptime.

Initial engineering objectives to evaluate in pilot:
- Define service-level indicators for page availability, API latency, error rate, queue age, webhook processing and notification delivery.
- Alert on user-impacting failures, not every noisy log.
- Apply timeouts, bounded retries, circuit breakers and graceful degradation to external providers.
- Cache public reference data; do not cache tenant-sensitive responses across users.
- Use pagination and query budgets for large tables.
- Index measured high-volume query paths; avoid speculative index churn.
- Test concurrency and atomic state transitions for quote acceptance, booking, assignment and inventory movement.
- Maintain a provider-independent fallback/manual procedure for critical operations where feasible.

## 10. Backup, disaster recovery and business continuity

A healthy database indicator is not proof of recoverability.

Required before production-critical growth:
1. Document backup method, frequency, retention and encryption.
2. Confirm point-in-time recovery eligibility and retention.
3. Export critical configuration and infrastructure definitions securely.
4. Test restoration into an isolated project.
5. Verify application compatibility against the restored schema and object storage.
6. Test file/document recovery and integrity.
7. Define RPO (maximum tolerable data loss) and RTO (maximum tolerable recovery time) with business owners.
8. Maintain incident contacts, escalation, customer communications and post-incident review.
9. Repeat restore exercises periodically and after major architecture changes.

RPO/RTO values must be chosen from business impact, provider plan and measured restore times; do not invent a guarantee.

## 11. Observability and operations

Use structured logs, metrics and traces with:
- Request/correlation ID, tenant-safe context, service/module and environment.
- Redaction of personal, financial, credential and document content.
- Application error rates, latency, availability and resource saturation.
- Queue depth/age, retries and dead-letter counts.
- Webhook signature/replay failures.
- Notification delivery and escalation status.
- Storage access anomalies and privileged action audit.
- Database slow queries, connection pressure and backup/restore health.

Potential tools include Cloudflare observability, Supabase logs/metrics, GitHub Actions, Playwright and a cost-reviewed error-monitoring provider such as Sentry. Evaluate current plan, retention, privacy, region, alert routing and costs before enabling a paid tool.

## 12. Global readiness and jurisdiction boundaries

Global architecture must support:
- ISO country and subdivision references.
- Multiple languages and locale-aware formatting.
- Currency codes, precision and exchange-rate provenance.
- Time zones, daylight-saving transitions and local business calendars.
- Address formats, postal systems and phone formats.
- Metric/imperial units and commodity-specific units.
- Road, rail, ocean, air and multimodal legs.
- Jurisdiction-specific privacy, tax, identity, trade, customs, sanctions and record retention.
- Local provider, service and support coverage.

Do not assume one country's legal, tax, customs, payment or data rules apply worldwide. A market/corridor/service cell remains inactive until its legal, partner, capacity, pricing, insurance, support and operational evidence is approved.

## 13. AI architecture and governance

AI is an assistive capability, not an authority boundary.
- Use a provider abstraction so models can be evaluated or replaced.
- Send only minimum necessary data; redact personal/confidential information where feasible.
- Record model/provider/version, purpose, input data class, output, confidence/evaluation and human action where material.
- Evaluate hallucination, extraction accuracy, bias, language quality, prompt injection and data leakage.
- Require human approval for pricing commitments, dispatch, customs declarations, compliance decisions, financial actions, claims and safety-critical actions.
- Do not train on customer/partner data without lawful rights and contractual permission.
- Provide an off switch and manual fallback.

Start with low-risk document assistance, enquiry classification and internal search after data/security gates; defer autonomous optimisation until reliable labelled data exists.

## 14. Cost-efficient technology selection

Use existing stack first. Choose tools by total cost of ownership, not popularity.

| Need | Starting choice | Buy/integrate only when |
|---|---|---|
| Source control and reviews | Existing GitHub repository | A concrete collaboration/security need is unmet |
| Frontend delivery and edge | Existing Cloudflare Pages/Workers | Measured limits or requirements justify another platform |
| Transaction database/auth/storage | Existing Supabase | Measured scale, reliability, compliance or cost evidence requires change |
| CI automation | Existing GitHub Actions | Current runner limits or test orchestration become a bottleneck |
| Browser tests | Playwright | Add hosted browser service only if local/CI coverage is insufficient |
| API testing | Postman or equivalent | Shared team governance or automation needs justify paid tier |
| Monitoring | Existing provider logs plus low-cost error monitoring | Alerting/retention/SLO requirements exceed free capability |
| Email/SMS/WhatsApp | Provider adapters; defer activation until ready | Real domain, consent, verified sender, provider approval and delivery tests |
| Maps/routing | Adapter boundary | A real workflow and route-quality need is validated |
| Accounting/ERP | Integrate established products | Real finance operations and user requirements justify selection |
| AI models | Provider abstraction and limited experiments | Evaluations, data rights and unit economics support production use |

Free tiers are appropriate for controlled development and early tests, not an assumption of production-grade backup, support, uptime, compliance or capacity. Recheck prices and limits before purchasing.

## 15. Implementation phases and exit gates

| Phase | Deliverable | Exit evidence |
|---|---|---|
| A. Stabilise | Source-of-truth, schema/deployment map, backups | Read-only schema diff; migration plan; restore proof; release evidence |
| B. Secure core | Identity, tenant boundaries, document access, audit | Synthetic cross-tenant negative tests; MFA and storage tests |
| C. Connect core journeys | Enquiry → quote → acceptance → shipment → assignment → POD | End-to-end test with traceable state transitions and notification records |
| D. Reliable operations | Outbox, retries, monitoring, support and recovery | Failure injection, retry/replay tests, alerts and runbooks |
| E. Pilot integrations | One maps/tracking/communication/accounting integration selected by demand | Contract, sandbox and production proof, costs and rollback |
| F. SaaS readiness | Entitlements, tenant configuration, usage and billing boundary | Legal approval, sandbox lifecycle, audit and pilot customer evidence |
| G. Global expansion | Locale, market, jurisdiction and provider packs | Market activation checklist passed per corridor/service |
| H. Intelligence | Evaluated analytics and AI workflows | Data rights, quality metrics, human oversight and validated customer value |

## 16. Immediate technical backlog

| Priority | Action | Acceptance criteria |
|---|---|---|
| P0 | Refresh production/staging schema and migration divergence | Read-only schema diff, migration map, approved no-write remediation plan |
| P0 | Verify actual Cloudflare staging and production deployment paths | Workflow/config reviewed, exact deployed SHA and live health evidence |
| P0 | Verify backup and perform isolated restore exercise | Documented restore, integrity checks and measured recovery time |
| P1 | Cross-tenant access regression suite | Customer/partner/driver/warehouse/finance/admin isolation tests pass |
| P1 | Review privileged functions and storage policies | Function-by-function risk review and owner-approved remediation |
| P1 | Shipment/quote/assignment state-machine tests | Concurrent, duplicate, stale and unauthorized requests safely handled |
| P1 | Notification outbox/retry lifecycle | Persistent event, delivery attempts, idempotency, dead-letter and escalation |
| P2 | Integration registry and provider adapter contract | Provider status evidence, secret references, scopes, tests and revocation |
| P2 | Performance baseline | Measured latency, query load, queue age and realistic concurrency |
| P2 | AI privacy/evaluation controls | Approved use case, test set, data minimization and human review |

## 17. Change control and explicit approval

This document authorizes no production action. Obtain owner approval before:
- Changing Supabase schemas, migrations, RLS, functions, auth, storage or secrets.
- Changing DNS, Cloudflare production settings or deployment targets.
- Connecting a third-party account or incurring a paid subscription.
- Activating payment collection, settlement, refunds or payouts.
- Moving production data or enabling cross-border data transfers.
- Enabling a real market, route, provider or customer transaction.
- Enabling autonomous AI decisions or sensitive data processing.

Any implementation must be isolated on a feature branch, reviewed through a PR, tested in staging, and promoted only with explicit release approval.

## 18. Audit baseline and limitations

This decision uses previously inspected project context as of 30 November 2026:
- Cloudflare Pages staging project `krim-staging` and the existing GitHub Pages homepage.
- Supabase production project `ebltviniygljwwseplph` and staging project `qrpcivhdxobiaofppbkl`.
- Prior audit found 391 public tables per project, 24 public tables without policies per project, and completely divergent migration histories (561 production vs 163 staging records, zero shared version identifiers in that snapshot).
- Prior repository/CI audit found source-level checks, but did not establish a successful staging or production deployment.
- Prior security review identified untested cross-tenant runtime journeys and unverified storage isolation.
- Prior integration review identified provider integrations that were architecture-only or unverified.

These are dated audit observations, not live certifications. Refresh before acting. No code, schema, database, authentication, storage, secret, provider, payment or deployment changes were made to create this document.

**Architecture north star:** global by design, modular by domain, secure by default, integrated rather than reinvented, observable and recoverable, and economically sustainable.
