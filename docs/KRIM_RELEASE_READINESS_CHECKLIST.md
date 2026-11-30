# KRIM Release Readiness Checklist

Use this checklist for each release. A checked box requires a linked artifact, test result or named approval. Do not mark an item complete based on assumption.

## Change identification
- [ ] Issue/task ID and acceptance criteria linked.
- [ ] Branch is isolated from `main`.
- [ ] PR scope and changed files reviewed.
- [ ] Affected user journeys, routes, APIs, tables, functions and storage buckets identified.
- [ ] Risk classification recorded: normal / security / data / identity / finance / legal / infrastructure.

## Code and automated quality
- [ ] Existing implementation and shared dependencies inspected before editing.
- [ ] Lint/type/unit checks run where applicable.
- [ ] Static link/asset checks run.
- [ ] Dependency and secret scans reviewed.
- [ ] Relevant API and database integration tests run.
- [ ] Playwright journey tests run where applicable.
- [ ] Test evidence attached; unrun tests explicitly listed.

## Security and data integrity
- [ ] No secrets or real personal data introduced.
- [ ] Tenant/organisation isolation verified with separate synthetic identities.
- [ ] RLS and storage permissions reviewed for changed objects.
- [ ] Privileged functions and grants reviewed where changed.
- [ ] MFA and admin authorization preserved.
- [ ] Webhook signature, replay and idempotency behavior tested where applicable.
- [ ] No unapproved production schema/auth/storage/payment changes.

## Staging verification
- [ ] Deployment workflow and target environment identified.
- [ ] Deployed commit SHA matches the reviewed PR commit.
- [ ] Deployment reports success.
- [ ] Staging URL and critical routes load.
- [ ] Browser journeys and negative permission tests pass.
- [ ] Mobile/responsive and accessibility checks completed where relevant.
- [ ] Logs and errors reviewed.
- [ ] Owner reviewed staging and approved production release.

## Production approval and recovery
- [ ] Explicit owner approval recorded.
- [ ] Backup/restore readiness confirmed for affected data systems.
- [ ] Rollback build/commit and operator identified.
- [ ] Database compatibility and rollback limitations documented.
- [ ] Production deployment executed through approved workflow.
- [ ] Production health check and critical journey verification completed.
- [ ] Monitoring/alerts checked after release.
- [ ] Release report records commit, deployment, tests, approver, risks and follow-up issues.

## Commercial and legal guardrails
- [ ] No freight collection, partner settlement or payment feature activated without explicit approval and legal/banking review.
- [ ] Country, corridor and service activation has documented provider and regulatory readiness.
- [ ] Customer-facing claims accurately describe actual availability, contracting party and service responsibility.
