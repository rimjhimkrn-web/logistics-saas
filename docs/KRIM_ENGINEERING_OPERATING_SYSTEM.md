# KRIM Logistics — Engineering Operating System

**Status:** Draft operating standard on an isolated documentation branch  
**Last reviewed:** 2026-11-30  
**Owner approval:** Required before adoption, merge, production changes or deployment.

## 1. Purpose and operating principles

This document defines how KRIM is designed, built, tested, secured, released and operated by the owner, developers and AI agents.

Operating principles:
1. Global-ready architecture; evidence-based market activation.
2. Build only differentiated logistics capabilities; buy, integrate or partner for commodity capabilities.
3. Preserve existing working infrastructure unless an evidence-based replacement case is approved.
4. One canonical repository and one documented source of truth.
5. Small changes, isolated branches, automated tests and human release approval.
6. Security, data integrity, trust and long-term service value before speed.
7. Track evidence, not optimistic status labels.
8. Keep recurring tool and infrastructure costs visible and within an owner-approved budget.

## 2. Current platform baseline (known, not a release certification)

- GitHub repository: `rimjhimkrn-web/logistics-saas`; default branch `main`.
- Public homepage/master visual reference: https://rimjhimkrn-web.github.io/logistics-saas/
- Cloudflare staging host: https://krim-staging.pages.dev/
- Supabase production project: `ebltviniygljwwseplph` (Tokyo).
- Supabase staging project: `qrpcivhdxobiaofppbkl` (Mumbai).
- Existing repository includes extensive static HTML/application assets and GitHub Actions checks.
- Earlier static audit scanned 2,011 files and 1,017 HTML pages. This was source-level analysis only, not proof of live route health, runtime authorization or transaction correctness.
- Earlier database review found 391 public tables in each Supabase project, divergent migration histories (561 production records vs 163 staging records), and 24 public tables without policies in each project. These findings require object-by-object classification; they are not instructions to bulk-change schema or policies.
- Existing production payment-related functions remain in the environment. They must not be treated as approved for current commercial use.

Revalidate these numbers before using them for a release decision. Counts are audit snapshots and may change.

## 3. Architecture and system ownership

| Layer | Current preferred system | Responsibility | Replacement rule |
|---|---|---|---|
| Source control | GitHub | Canonical code, issues, PRs, history | Do not duplicate source of truth |
| AI coding | Copilot Free initially; evaluate Cline/other agents | Bounded implementation and review | Select by measured quality, cost and privacy |
| Editor | VS Code or suitable browser IDE | Development and debugging | No requirement to use a specific paid IDE |
| Web delivery | Cloudflare Pages/Workers | Static hosting, edge delivery and selected APIs | Keep unless verified needs exceed fit |
| Database/auth/storage | Existing Supabase projects | PostgreSQL, identity, storage and edge functions | No migration/replacement without full business case |
| CI | GitHub Actions | Static checks, tests, security checks | Reuse and improve existing workflows |
| Browser QA | Playwright | Cross-browser and journey testing | Introduce incrementally |
| API QA | Postman or equivalent | Contract and integration tests | Keep collections versioned where safe |
| Design | Figma | Product flows, components and design specs | Avoid parallel, conflicting design systems |
| Marketing assets | Canva | Social/marketing content | Keep separate from application source |
| Monitoring | Select a low-cost error/uptime service | Runtime errors and availability | Choose after data/privacy and budget review |

AI coding subscriptions are optional. Start with one primary tool. Free plans have usage limits and change over time; verify the vendor's current plan before relying on a quota. Do not assume any tool is connected, installed or entitled until verified.

## 4. Product and ecosystem inventory

Maintain one canonical backlog with each item tagged by ecosystem, user role, market, priority, owner, dependencies, acceptance criteria and evidence.

Ecosystems to inventory:
- Customer / shipper
- Partner / carrier / freight forwarder
- Driver
- Warehouse
- Customs and trade documentation
- Operations control tower
- Finance and accounting
- Enterprise / procurement
- Platform administration
- Shared platform services: identity, organisation, permissions, notifications, localisation, integrations, analytics, support and governance

Page counts and HTML routes are not equivalent to completed product capabilities. For each journey, record:
- Entry point and actor.
- Preconditions and required permissions.
- Inputs, validation and state transitions.
- API/database/storage dependencies.
- Notifications and audit events.
- Failure, retry, cancellation and recovery behavior.
- Accessibility and localisation expectations.
- Automated and manual test evidence.
- Whether it is preview-only, staging verified or production verified.

## 5. Work intake and prioritisation

Every task must have:
- Unique issue/task ID and concise outcome.
- Business/user value and affected ecosystem.
- Scope and explicit non-goals.
- Acceptance criteria written as observable outcomes.
- Data/security/payment/legal impact classification.
- Dependencies and rollback plan.
- Test plan and evidence required.
- Cost estimate or usage impact where applicable.

Priority:
- P0: active security incident, data loss, severe service outage or legal/safety exposure.
- P1: core journey blocked, tenant isolation risk, data integrity risk, critical operational failure.
- P2: important capability, reliability, accessibility or integration improvement.
- P3: visual refinement, convenience or low-impact enhancement.

Do not use page count, code volume or AI-generated output volume as a measure of progress.

## 6. Branch, PR and agent policy

Branch naming:
- `feat/<short-purpose>`
- `fix/<short-purpose>`
- `security/<short-purpose>`
- `docs/<short-purpose>`
- `test/<short-purpose>`

Rules:
- Never work directly on `main`.
- One coherent task per branch and PR.
- Avoid multiple agents editing the same files concurrently.
- Every PR states purpose, scope, affected routes/APIs/tables, risk level, tests run, known gaps, screenshots where useful and rollback steps.
- Require human review for security-sensitive, financial, identity, data-model, migration and deployment changes.
- Do not merge draft PRs or PRs with unresolved critical checks.
- No self-approval by an AI agent; owner/reviewer retains merge authority.

## 7. Required test pyramid

### A. Static and unit checks
- HTML/link and asset checks.
- JavaScript/TypeScript lint/type checks where configured.
- Unit tests for calculations, validation, state transitions and permission helpers.
- Dependency and secret scanning.

### B. API and database integration checks
- API contract validation.
- Synthetic-data database tests.
- RLS/role tests with separate identities.
- Storage object ownership and access tests.
- Webhook signature and replay/idempotency tests.

### C. Browser and end-to-end journeys
- Customer request → partner quote → customer review/acceptance → shipment execution.
- Partner onboarding → evidence upload → review → approval/rejection.
- Driver invitation → verification → assignment → pickup/delivery → proof of delivery.
- Notifications: creation, in-app history, delivery state, retry and deduplication.
- Owner/admin review with MFA and least privilege.
- Mobile viewport, keyboard, screen-reader basics and reduced-motion checks.

### D. Operational checks
- Staging health and critical route checks.
- Error monitoring and uptime.
- Backup completion and restore evidence.
- Deployment/rollback drill.
- Production smoke test after approved release.

A passing static audit does not prove runtime correctness. A successful CI job does not prove that staging or production deployment succeeded.

## 8. Security, privacy and regulated operations

Mandatory:
- Least privilege and role-specific access.
- Tenant/organisation isolation.
- RLS and storage policy tests using synthetic identities.
- MFA for privileged administrative operations.
- Secret management outside source control.
- Audit logs for sensitive actions.
- Data minimisation, retention and deletion rules.
- Secure webhook signature validation, replay protection and idempotency.
- Dependency and vulnerability monitoring.
- Documented incident response and access revocation.

Sensitive change classes:
1. Production database/schema/migrations.
2. Auth, MFA, RLS, storage access and SECURITY DEFINER functions.
3. Payment collection, refunds, partner payouts and financial ledger.
4. Secrets, DNS, domains, certificates and production deployment.
5. Legal/compliance claims and country activation.

These require explicit owner approval before execution, plus relevant professional review where appropriate. Never bulk-fix security advisor findings without understanding each object and its intended access model.

## 9. Current commercial-model guardrail

The intended initial India operating model is a referral/marketing/coordination marketplace, subject to qualified CA/legal confirmation. Under that proposed model, the service partner contracts with and receives freight payment directly from the customer; KRIM's fee is separate and documented.

Until the owner approves a legally reviewed alternative:
- Keep KRIM freight collection and partner settlement disabled.
- Do not activate Cashfree or Razorpay freight payment paths.
- Do not imply KRIM is the carrier, insurer, customs broker or contracting freight principal unless the actual agreement and licences support that role.
- Do not activate a country, corridor or service without provider verification, legal review, support readiness and operational evidence.

## 10. Global readiness and market activation

Global platform design should support:
- Locales and translation keys.
- Currency codes and precision; no floating-point money calculations.
- UTC storage plus source/local timezone for display and deadlines.
- Explicit measurement units and conversion rules.
- Country-specific addresses, tax fields and documents.
- Regional privacy, consumer, trade, transport and data rules.
- Country/corridor/service capability configuration.
- Accessibility and low-bandwidth/mobile usage.

Market activation checklist:
1. Country and corridor defined.
2. Legal entity/contracting model reviewed.
3. Required registrations, licences and tax treatment confirmed.
4. Verified providers and service evidence.
5. Pricing, quote ownership and liability clear.
6. Support and escalation coverage ready.
7. Payment and invoicing model approved.
8. Data/privacy and retention rules approved.
9. End-to-end tests passed.
10. Owner authorises activation.

## 11. Staging-to-production release procedure

1. Task approved and acceptance criteria agreed.
2. Isolated branch created from current approved base.
3. Code and tests reviewed.
4. CI checks pass; failures are resolved or explicitly accepted.
5. Security/data/payment impact reviewed.
6. Staging deployment trigger and target commit verified.
7. Staging URL, commit SHA and deployment status recorded.
8. Playwright/API/RLS tests executed with synthetic accounts.
9. Owner reviews staging behavior and approves release.
10. Backup/rollback readiness confirmed for affected systems.
11. Production deployment executed through the approved workflow only.
12. Live health checks and critical user journeys verified.
13. Monitoring observed; release report and known limitations recorded.

Rollback must identify the prior known-good build, the responsible operator, the trigger conditions, and any database compatibility considerations. Database rollback is not assumed safe merely because frontend rollback is available.

## 12. Cost and procurement control

Maintain a monthly register:
- Tool/service and purpose.
- Free-tier quota and reset date.
- Expected and actual usage.
- Paid plan price, taxes and billing currency.
- Data retention/privacy terms.
- Owner and cancellation path.
- Business justification and measurable value.

Rules:
- Prefer existing infrastructure and free tiers for development.
- Do not add paid subscriptions just because a vendor markets an AI feature.
- Upgrade only when a measured bottleneck or production requirement justifies it.
- Keep at least one export/backup path for critical data.
- Recheck current vendor pricing before purchase; prices and quotas change.

## 13. Operating dashboard fields

The owner dashboard should show:
- Ecosystem and capability.
- Task/issue and PR.
- Responsible human/agent.
- Status and evidence link.
- Priority and risk class.
- Blocker/dependency.
- Tests passed/failed/not run.
- Staging deployment SHA and URL.
- Production release SHA and approval.
- Rollback reference.
- Cost/usage impact.

Allowed status vocabulary:
- Not inspected
- Inspected
- Planned
- In progress
- Implemented on branch
- PR opened
- Automated checks passed
- Staging deployed
- Staging verified
- Approved for release
- Production deployed
- Production verified
- Blocked
- Rejected / superseded

Never collapse these states into a single “done” status.

## 14. Immediate backlog created by the audits

| Priority | Work item | Acceptance evidence |
|---|---|---|
| P0 | Reconcile production/staging migration histories safely | Schema-only diff, migration mapping, backup/restore evidence; no blind push |
| P1 | Verify actual Cloudflare staging and production deployment workflows | Workflow config, target branch, deployment record and live health result |
| P1 | Test tenant isolation across customer, partner and driver roles | Automated negative-access tests using synthetic identities |
| P1 | Classify all public tables without policies | Owner-reviewed table-by-table classification and documented access intent |
| P1 | Review authenticated-executable SECURITY DEFINER functions | Function inventory, grants, search_path and permission review |
| P1 | Verify payment webhook signatures and disable unapproved freight flows | Code/config evidence and negative tests |
| P1 | Test private storage upload/read/delete isolation | Separate-identity tests and object ownership evidence |
| P2 | Add Playwright core journey suite | Repeatable CI run with retained test report |
| P2 | Add rollback and restore drill documentation | Successful staging drill and owner sign-off |
| P2 | Add error/uptime monitoring | Alert test and incident ownership |
| P2 | Consolidate ecosystem capability inventory | Canonical backlog with deduped routes mapped to actual user journeys |

## 15. Adoption and change control

This document is a proposed operating standard, not evidence that the controls are already implemented. Before adoption:
- Owner reviews and approves the policy.
- Engineering confirms it matches actual workflows and repository structure.
- Existing PRs and workflows are mapped to this standard.
- Gaps are turned into tracked issues.
- The standard is versioned and reviewed after material architecture, legal or security changes.
