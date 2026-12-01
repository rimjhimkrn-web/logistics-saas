# KRIM P0 — GitHub Branch Governance and Deployment Pipeline Audit

Date: 2026-12-01

## Executive decision

**Production deployment governance: NO-GO for release certification.**

The repository's default `main` branch is not protected. Its GitHub branch response reports `protected=false`, protection disabled and no required status checks. The repository rulesets endpoint returned an empty list. Consequently, the passing PR checks observed in this audit are informational and are not enforced as merge requirements by repository branch governance.

The website deployment workflow publishes GitHub Pages automatically on every push to `main`. A separate branding workflow can also commit and push changes directly to `main`. This creates a production publication path that bypasses pull-request review and required-check enforcement.

## 1. Branch and governance state

- Default branch: `main`, at commit `28e1916a6a56d64b2ea25d2188267ce0c414f944`.
- `main` API metadata: `protected=false`; protection `enabled=false`; required status-check enforcement `off`.
- Repository rulesets API returned an empty array.
- The branch inventory returned a large set of feature, audit, staging and release branches; sampled branches were not protected.
- The previously used branch `staging/owner-admin-url-fix` was not found by the exact branch lookup in this pass. This does not establish whether Cloudflare's staging project still exists; it establishes only that this named Git branch was not returned.
- GitHub Environments/Pages deployment metadata and deployment records were not available through the approved read-only GitHub connector routes. Required reviewers, wait timers, deployment branch restrictions and latest live deployment SHA therefore remain **UNKNOWN**.

## 2. Production website deployment path

Workflow: `.github/workflows/deploy-krim-pages.yml`

Observed behavior:
- Trigger: every push to `main`, plus manual dispatch.
- Build: copies the repository into `_site`, copies `public/customer-os`, checks assets and uploads the Pages artifact.
- Deploy: uses `actions/deploy-pages@v4` under the `github-pages` environment.
- Permissions: `contents: read`, `pages: write`, `id-token: write`.
- No pull-request trigger and no path filter.
- No explicit approval gate in workflow YAML. The referenced GitHub Environment may have settings, but these could not be read.

**Impact:** any direct push to `main` can initiate a full GitHub Pages deployment. The workflow builds the full repository tree, not a narrow page subset. This is a confirmed automatic production publication path, although the latest actual deployed SHA was not verified.

## 3. Direct-to-main branding automation

Workflow: `.github/workflows/krim-global-brand-rollout.yml`

Observed behavior:
- Trigger: push to `main` changing `.github/workflows/trigger-global-brand-rollout.txt`, plus manual dispatch.
- Grants `contents: write`.
- Checks out `main`, runs `scripts/apply-global-brand-rollout.py`, stages all tracked HTML pages and pushes a commit directly to `main`.
- Does not create a pull request or wait for required status checks.
- Since Pages deploys on every main push, this workflow can initiate a second production deployment after its automated commit.

**Impact:** a workflow with write permission can alter every tracked HTML page and publish directly, outside normal PR review. Keep this workflow disabled or redesign it to produce a branch/PR and require checks. Do not trigger it during this audit.

## 4. Workflow review and deployment separation

Fourteen workflow files were present in the main tree (13 YAML workflows plus two text trigger files; 12 YAML files counted as workflows). The principal paths reviewed:

| Workflow | Trigger / effect | Governance observation |
|---|---|---|
| `deploy-krim-pages.yml` | push main; deploy Pages | Automatic production deployment |
| `krim-global-brand-rollout.yml` | trigger-file push main/manual; commits to main | Direct main write and deploy cascade |
| `krim-production-smoke.yml` | push main, PR to main, manual | Read-only tests; not enforced as required checks |
| `krim-static-link-audit.yml` | push main, PR, manual | Read-only audit; enforcement not required by branch protection |
| `krim-android-internal-apk.yml` | trigger-file push main/manual; EAS build | Uses `EXPO_TOKEN`; no code write |
| `krim-partner-mobile.yml` | push main/mobile branch, PR, manual | Validation only |
| `krim-schema-export.yml` | push to `mobile/krim-partner-app` on workflow-file path; manual | Reads Production DB URL and export passphrase secrets |
| `krim-private-schema-review.yml` | push to mobile branch on workflow-file/script paths; manual | Reads encrypted artifact and schema passphrase |
| `krim-staging-schema-bootstrap.yml` | workflow_run after successful schema export | Applies schema-only export to Staging if configured and target schemas empty |

### Important schema workflow risk

The schema export workflow's manual-dispatch path is not explicitly restricted in YAML to a trusted branch. It uses the Production database URL and export passphrase secrets. With no required branch protection and no verified environment approval, secret-bearing workflow dispatch from an untrusted/modified branch is a supply-chain risk to assess.

The automatic push trigger is limited to `mobile/krim-partner-app` and the workflow file path. The downstream staging bootstrap has an explicit successful-run and exact source-branch condition, uses the Staging DB URL, checks application schemas are empty, applies one transaction and imports no row data. Those are positive controls, but do not substitute for protected workflow source and protected secret access.

Do not manually dispatch the production schema export from arbitrary branches. Do not run the staging bootstrap until backup/restore and migration reconciliation gates are met.

## 5. Current check evidence

Recent PR runs for the Auth, Storage and runtime-configuration audit branches show successful:
- KRIM static link audit
- KRIM production smoke checks

The recovered tracking-source contract workflow also passed on its latest recorded branch SHA after earlier failed iterations.

These are test outcomes for the specific PR commits, not required branch protection checks. No live Pages deployment was initiated by this audit. The latest Pages deployment SHA could not be verified.

## 6. Staging separation and unknowns

- GitHub branch lookup for `staging/owner-admin-url-fix` returned 404.
- No `staging` branch was confirmed by the lookup.
- Staging branch-like names and environment labels are not proof of a live staging deployment.
- Cloudflare Pages project `krim-staging`, its connected Git repository/branch, production branch, preview-branch policy, environment variables, build command/output directory, deployment approvals and current deployment SHA were not accessible through the connected GitHub actions.
- GitHub Pages `github-pages` Environment reviewers and branch restrictions were not verified.
- GitHub secrets and environment-scoped secrets were not inspected; values must never be retrieved or copied.

## 7. Required remediation sequence

1. Protect `main`: require PRs, require current status checks (production smoke, static audit, relevant contract/security suites), block force-push and deletion, dismiss stale approvals, require code-owner review for workflows/migrations/security.
2. Add a dedicated CODEOWNERS policy for `.github/workflows/**`, `supabase/**`, deployment scripts, auth/storage policies and release configuration.
3. Disable or redesign the direct-push branding workflow. Generate a branch/PR; never push generated HTML directly to `main`.
4. Restrict production Pages deployment to the protected main branch and configure the `github-pages` Environment with required reviewer approval if supported by the plan.
5. Restrict production-secret workflows to a protected trusted ref and protected GitHub Environment. Require approval before production DB export/decryption; avoid production secrets in PR/untrusted branch contexts.
6. Create/verify a dedicated Staging branch and Cloudflare staging project binding. Staging deployments must use staging-only Supabase URL/keys and no production secrets.
7. Add explicit environment promotion: staging tests and review → immutable artifact/SHA → approval → production deploy; no rebuild from a moving branch between approval and deploy.
8. Record latest deployment SHA, workflow run, environment, actor and rollback target. Verify rollback procedure without executing a production rollback.
9. Revisit third-party GitHub Actions pinning; prefer reviewed immutable commit SHAs for supply-chain-sensitive actions instead of mutable major tags.
10. Only after protections are active, re-run all audit workflows and prove branch protection rejects a test PR missing required checks (use a harmless isolated test branch).

## 8. Change record

- Read-only GitHub branch metadata, rulesets, workflow run metadata, repository tree and workflow YAML review.
- No workflow dispatched, no deployment created, no branch protection or ruleset changed, no secret read, no repository settings changed.
- No PR merged.

**Decision: DEPLOYMENT GOVERNANCE NO-GO.** Main is unprotected, Pages auto-deploys on main pushes, and branding automation pushes directly to main. Cloudflare staging binding and GitHub deployment-environment approvals remain unknown.
