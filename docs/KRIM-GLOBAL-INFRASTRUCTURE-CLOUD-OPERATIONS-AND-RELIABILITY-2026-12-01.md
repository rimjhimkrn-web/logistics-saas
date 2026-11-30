# KRIM Global Infrastructure, Cloud Operations & Reliability Architecture
**Package N — 1 December 2026**

Status: architecture and evidence register; documentation-only proposal. This document is not an infrastructure certification, deployment record, backup verification, or approval to change production.

## 1. Executive decision

Keep the current stack as the initial global platform foundation:
- GitHub: canonical source, version history, pull requests, issue tracking and CI.
- Cloudflare Pages: static/global web delivery and branch preview deployments; use Workers selectively for edge/API workloads where justified.
- Supabase: managed PostgreSQL, Auth, Storage and Edge Functions.
- GitHub Actions: source checks, security checks, release orchestration and test evidence.
- Playwright: browser journeys and release smoke tests.
- External providers: maps, messaging, email, GPS/telematics, accounting, customs and payment rails only when commercial, legal and technical gates are satisfied.

Do not migrate platforms or split into microservices merely to appear globally scaled. Start with a modular architecture, clear service boundaries, measured bottlenecks, repeatable deployment and tested recovery. Expand infrastructure only when actual usage, latency, availability, compliance or cost data justifies it.

## 2. Current verified infrastructure snapshot

Read-only inspection on 1 Dec 2026:

| Item | Production | Staging |
|---|---|---|
| Supabase project | logistics-saas | KRIM Logistics Staging |
| Project ref | ebltviniygljwwseplph | qrpcivhdxobiaofppbkl |
| Region | ap-northeast-1 (Tokyo) | ap-south-1 (Mumbai) |
| Project status | ACTIVE_HEALTHY | ACTIVE_HEALTHY |
| PostgreSQL | 17.6.1.165 / major 17 | 17.11.0.018 / major 17 |
| Supabase health issues query | no health issues returned; health checks complete | no health issues returned; health checks complete |

Interpretation:
- Both managed projects currently report healthy/active at the time of inspection.
- This does not prove application availability, end-user latency, successful deployment, error-free Edge Functions, successful backups, restore capability, data replication or SLA attainment.
- Different regions and minor PostgreSQL versions are confirmed. The staging region is closer to the current India-first operator, while production is in Tokyo. Do not move either project without measured latency, user geography, data residency, migration and cost analysis.
- Earlier audit snapshots recorded 22 production and 6 staging Edge Functions; migration histories were highly divergent (561 vs 163 records, zero shared version identifiers). Revalidate before any release. Do not blindly push, reset, rebase or rewrite migration histories.

## 3. Cloud topology and trust boundaries

### Logical topology

Users and business systems
→ Cloudflare DNS / CDN / TLS / Pages
→ browser application
→ authenticated Supabase API / Edge Functions
→ PostgreSQL, Auth and private Storage
→ approved external service providers.

GitHub branch and PR
→ automated source checks and security scans
→ isolated preview/staging build
→ Playwright and API tests against synthetic data
→ human release approval
→ production deployment
→ post-deployment health checks and monitoring.

### Boundary rules
- Browser code may contain only public/publishable identifiers and keys. Never expose service-role keys, database passwords, provider secrets, signing keys or private tokens.
- All sensitive business operations must be authorised server-side and tenant/resource scoped. A hidden UI control is not an access-control boundary.
- Private evidence and commercial documents remain in private storage with short-lived authorised access; public CDN caching must not expose private objects.
- Edge endpoints must apply authentication or their own verified signature/token model, rate limits, input validation, idempotency and audit logging as appropriate.
- Webhooks must verify provider signatures, timestamps and replay/idempotency protections before state changes.
- Keep production and staging credentials, buckets, callback URLs, OAuth redirects and provider accounts separate.
- Staging-only review conveniences must never create production bypasses or production data exposure.

## 4. Environment model

Maintain four explicit environments:

1. Local/development — synthetic fixtures, developer credentials, no production secrets.
2. CI/test — ephemeral or isolated test data; deterministic automated tests.
3. Staging — production-like configuration, separate Supabase project and credentials, synthetic or authorised minimised data, reviewable preview URLs.
4. Production — approved live users and data; least privilege, backups, monitoring, change control and recovery plan.

Required environment registry:
- owner and purpose;
- project/account/region;
- source branch and deployment target;
- secrets owner and rotation date (never secret values);
- allowed origins, redirect URLs and webhook endpoints;
- database migration baseline;
- storage bucket mapping;
- external provider mode (sandbox/live);
- data classification and retention;
- monitoring and incident contact;
- recovery point and restore procedure.

Promotion is by reviewed source commit and reproducible configuration, not by copying an untracked staging database or manually editing production. Staging and production schema drift must be resolved by reviewed, ordered migrations after full diff and backup assessment.

## 5. Global delivery, CDN and edge strategy

- Serve static assets and public pages through Cloudflare's global edge.
- Cache immutable, versioned assets aggressively; use short or revalidated caching for HTML and configuration.
- Never cache authenticated API responses or private documents as public content. Define explicit cache-control and vary rules.
- Use image optimisation, compression, modern formats, lazy loading and route-level asset budgets.
- Keep country-specific legal/service availability decisions server-authoritative; do not trust browser locale or geolocation as permission to transact.
- Use Workers for narrowly scoped edge logic (routing, lightweight validation, caching, webhook ingress only where correctly secured). Keep transactional source of truth in PostgreSQL.
- Do not put critical shipment, finance or tenant authorization logic solely in client-side code or edge cache.
- Validate DNS, TLS, HSTS, redirects, canonical host, robots/noindex rules and security headers for every production hostname.

## 6. Deployment and release controls

Target release pipeline:

feature branch
→ pull request
→ formatting/lint/type checks
→ static HTML/link/accessibility checks
→ dependency and secret scanning
→ unit/component/API tests
→ build artifact
→ preview deployment
→ Playwright critical journeys
→ database migration compatibility review
→ security and privacy approval where applicable
→ named human release approval
→ production deployment
→ live HTTP/browser smoke tests
→ telemetry watch and release record.

Controls:
- Protect main and release branches; require review and successful checks where GitHub settings permit. Repository ruleset/branch protection status was not fully confirmed in the prior audit; recheck it in GitHub settings.
- Pin actions and dependencies where practical; commit lockfiles and use least-privilege workflow permissions.
- Use environment-scoped secrets and production deployment protection. Never print secrets in logs.
- Build once and promote the same artifact where the platform permits.
- Record commit SHA, workflow run, artifact/build ID, deployment ID, approver, migration IDs and test evidence.
- A passing source-level workflow is not proof that the deployed website, login, RLS, storage, payment or shipment journey works.
- The earlier GitHub workflow audit confirmed static/source validation workflows, but did not verify successful Cloudflare staging or production deployment. This remains open.

## 7. Rollback and forward recovery

For application releases:
- Maintain a known-good production deployment and tested rollback instructions.
- Cloudflare Pages production rollback targets are previously successful production deployments; preview deployments are not rollback targets. Keep a release ledger and ensure the intended prior deployment remains available.
- Roll back application code independently from database changes only when schema compatibility permits.
- Prefer expand/contract database changes: add backward-compatible fields/structures, deploy compatible code, backfill with checkpoints, switch reads/writes, then remove old structures in a later approved release.
- Do not assume a code rollback reverses a database migration or restores deleted data.
- For failed schema changes, use a reviewed forward-fix or a deliberate database restore plan; never improvise destructive reverse SQL under incident pressure.

Incident release record must include impact, start/end time, affected regions/services, detection source, owner, mitigation, rollback/forward-fix decision, data-integrity assessment, customer communication, root cause and follow-up actions.

## 8. Database availability, backups and restore

Known facts:
- Both Supabase projects currently report ACTIVE_HEALTHY.
- Backup plan, latest successful backup timestamp, retention, PITR status and restore history were not exposed by the project-health read performed for this package. These are **unknown**, not assumed enabled.
- Prior audits identified substantial production/staging migration-history divergence and schema differences.

Required controls:
1. Confirm each project's plan, daily backup availability, retention and latest successful backup in the Supabase dashboard.
2. Confirm whether PITR is available/needed and price it against business RPO/RTO; do not enable a paid add-on without explicit cost approval.
3. Export and protect independent logical backups of database schema/data as appropriate, with encryption and off-account/off-region storage. Keep secrets separately.
4. Back up Storage objects separately: database backups contain Storage metadata, not the actual uploaded objects.
5. Back up edge-function source, configuration manifests, DNS/Cloudflare settings, GitHub workflows, provider configuration references and recovery runbooks.
6. Run a restore drill into a separate recovery project. Validate schema, representative synthetic records, constraints, RLS, functions, storage object availability, Auth/session implications, event processing and application connectivity.
7. Measure actual restore duration and data loss window; record achieved RPO/RTO.
8. Repeat restore drills on a schedule and after major architecture changes.

No project restore, pause, migration, backup setting or data operation was performed for this package.

## 9. Reliability objectives and service health

Set formal SLOs only after baseline telemetry exists. Proposed dimensions:
- Availability: public pages, authenticated API, booking/quote workflows, shipment event ingestion and notifications tracked separately.
- Latency: p50/p95/p99 for key API and browser journeys, by region and route.
- Correctness: booking duplication, shipment/leg consistency, event idempotency, notification delivery and ledger reconciliation.
- Freshness: tracking/event lag and status update delay.
- Recovery: achieved RPO/RTO from restore drills.
- Support: incident acknowledgement and resolution by severity.

Do not publish uptime claims or SLA guarantees without measurement and operational capability. Alert on user-impacting symptoms, not just server CPU. Maintain synthetic probes for homepage, partner/customer entry points, login, quote/booking in test mode and public tracking with safe test references.

## 10. Monitoring and observability

Centralise:
- Cloudflare request/status/latency and deployment health.
- Browser JavaScript errors, failed navigation and web-vitals.
- Supabase database health, slow queries, connection saturation, storage errors, Auth failures and Edge Function errors.
- GitHub Actions failures, dependency/security alerts and release metadata.
- Provider webhook failures, retries, dead-letter queues and delivery latency.
- Business-level signals: quote/booking conversion, stuck shipments, overdue events, document failures, notification retries and reconciliation exceptions.

Logs must be structured, timestamped in UTC, correlated with request/trace IDs, redacted for PII/secrets and retained according to policy. Restrict access to logs and audit access. Sampling is acceptable for high-volume diagnostics only if critical security/audit events are separately retained.

Cloudflare Workers Logs and metrics are useful for Workers workloads; they do not automatically prove observability of all static Pages requests or Supabase services. Supabase logs cover its own services; combine telemetry with application-level synthetic monitoring.

## 11. Capacity, performance and scale

Scale by measurement:
- Establish baseline traffic, request rates, database connections, query latency, storage volume, egress, function invocations, cache hit ratio and cost.
- Index only demonstrated query bottlenecks; avoid speculative indexes and uncontrolled schema growth.
- Use pagination, bounded queries, connection pooling, idempotent background jobs and queue-based work for slow integrations.
- Add read replicas, partitioning, queues, regional write architecture or service extraction only when measured load or availability needs justify them.
- Design shipment/event history for high volume, retention and archival without losing legally required audit evidence.
- Test peak scenarios, retry storms, provider outage, duplicate webhooks and partial regional failures.
- Do not promise active-active global database writes. Multi-region write topology adds consistency, conflict, data-residency and operational complexity; defer until requirements and capability justify it.

## 12. Disaster recovery and business continuity

Create a business impact analysis for:
- database loss/corruption;
- Cloudflare/DNS outage;
- GitHub account/repository compromise;
- Supabase region/service incident;
- leaked credentials or malicious deployment;
- external carrier, email, maps, payment or messaging provider outage;
- ransomware/account takeover;
- loss of key operator access.

For each scenario define owner, detection, manual fallback, customer communications, data recovery, provider escalation, target RPO/RTO, evidence and post-incident review. Maintain two authorised recovery administrators with MFA and offline recovery procedures. Keep emergency access separate from day-to-day use and audit its activation.

## 13. Cost governance

Use a free/low-cost development-first posture without treating free tiers as production resilience guarantees.
- Maintain a monthly cost register by provider, environment, service and business purpose.
- Set usage alerts/budgets where available; review egress, storage, logs, build minutes, function invocations, database compute and AI usage.
- Keep staging scaled down when idle if safe; never pause production automatically without an approved policy.
- Avoid duplicate monitoring, analytics and AI subscriptions.
- Compare upgrade costs against expected business value, availability, support, backup and recovery needs.
- Record owner, renewal date, cancellation path, data export and lock-in risk for every paid vendor.

## 14. Portability and long-term infrastructure independence

- GitHub repository and documented build process remain the source of truth.
- Keep infrastructure configuration and deployment instructions version-controlled without secrets.
- Use PostgreSQL-compatible schemas and standard export formats where practical.
- Maintain export procedures for database, storage objects, documents, events and audit data.
- Document Cloudflare DNS/CDN/Pages settings and domain ownership.
- Keep provider adapters behind stable internal interfaces; avoid hard-coding one vendor across business logic.
- Test restoration/migration to a separate project periodically.
- Portability does not mean frequent provider switching; it means a credible exit path and recoverable business data.

## 15. Prioritised gap register

| Priority | Gap / evidence needed | Required next action | Owner / gate |
|---|---|---|---|
| Critical | Actual Cloudflare staging and production deployment status not verified by connected inspection | Inspect Pages project settings, connected repo, production branch, preview branch, latest deployment IDs/build logs and public HTTP checks | Owner + infrastructure |
| Critical | Backup plan, latest backup, retention and PITR unknown | Inspect Supabase Dashboard > Database > Backups for both projects; record plan and timestamps | Owner; cost approval for paid changes |
| Critical | No restore drill evidence | Restore a protected backup to a separate recovery project and execute validation checklist | DBA/infrastructure |
| Critical | Production/staging migration histories diverge (previous snapshot: 561 vs 163, no shared version IDs) | Produce schema-only diff and migration reconciliation plan; no blind push/reset | DBA + reviewer |
| High | Release branch protections/rulesets not fully verified | Inspect branch protection, required checks, environment approvals and ruleset settings | Repository owner |
| High | Runtime E2E deployment tests incomplete | Build staging browser/API smoke suite with synthetic accounts and safe fixtures | QA |
| High | Application/Cloudflare/Supabase telemetry not unified | Define correlation IDs, redaction, retention and actionable alerts | Operations |
| High | Storage object backups not independently confirmed | Verify export/restore of private Storage objects and access policies | Storage owner |
| High | RPO/RTO not agreed or measured | Business impact analysis and timed recovery drill | Owner + operations |
| Medium | Performance baseline absent | Establish regional synthetic probes and p95 latency baseline | QA/operations |
| Medium | Cost budgets/alerts and service ownership not evidenced | Create vendor/service cost register and monthly review | Owner/finance |
| Medium | Provider outage fallbacks incomplete | Document manual quote, shipment event, notification and support procedures | Operations |
| Medium | Infrastructure portability untested | Rehearse database/storage export and recovery into isolated project | Infrastructure |

## 16. Release readiness checklist

A production release is blocked unless:
- PR scope, owner, risk and rollback plan are clear.
- Automated checks and security scans pass.
- Critical tenant-isolation, auth, storage and business journey tests pass.
- Database changes are backward-compatible and migration history is reconciled.
- Backup freshness and recovery plan are confirmed for the change's risk.
- Staging deployment is successful and verified over HTTP/browser/API.
- Required human approvals are recorded.
- Production deployment ID/commit is recorded.
- Post-release smoke checks and monitoring show healthy operation.
- No unapproved freight collection, settlement, provider payment or market activation is enabled.

## 17. Immediate execution sequence

1. Inspect Cloudflare Pages project and latest staging/production deployments in the owner dashboard.
2. Verify Supabase plan and backup status for production and staging.
3. Create a separate recovery project only after cost and privacy review; run a restore drill.
4. Reconcile schema and migration histories without altering either live project.
5. Confirm GitHub branch protections and deployment environment approvals.
6. Implement the minimum staging smoke tests and production health checks in reviewed PRs.
7. Add telemetry and incident/recovery runbooks.
8. Establish measured SLOs and cost budgets after collecting a baseline.

## 18. Change record and evidence boundary

Package N actions completed:
- Read-only Supabase project metadata inspection for production and staging.
- Read-only Supabase health issue query for both projects.
- Official documentation review for Cloudflare Pages Git integration, previews, rollback, Workers observability and Supabase backup/restore.

Not done:
- No Cloudflare dashboard access or deployment inspection.
- No DNS, domain, Pages, Workers, GitHub Actions, secrets or environment settings changed.
- No Supabase backup configuration, PITR, restore, pause, migration, SQL write, schema, data, Auth, Storage or Edge Function change.
- No deployment, rollback, paid upgrade or new provider connection.
- No claim that KRIM is production-ready or disaster-recovery-ready.

## References

- Cloudflare Pages Git integration: https://developers.cloudflare.com/pages/configuration/git-integration/
- Cloudflare GitHub integration and preview deployments: https://developers.cloudflare.com/pages/configuration/git-integration/github-integration/
- Cloudflare Pages rollbacks: https://developers.cloudflare.com/pages/configuration/rollbacks/
- Cloudflare Workers Logs: https://developers.cloudflare.com/workers/observability/logs/workers-logs/
- Cloudflare Workers metrics: https://developers.cloudflare.com/workers/observability/metrics-and-analytics/
- Supabase Database Backups: https://supabase.com/docs/guides/platform/backups
