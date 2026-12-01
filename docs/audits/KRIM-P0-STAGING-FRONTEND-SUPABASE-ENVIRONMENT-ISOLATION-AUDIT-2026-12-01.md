# KRIM P0 — Staging Frontend-to-Supabase Environment Isolation Audit

Date: 2026-12-01

## Executive decision

**Staging environment isolation: NO-GO for the `staging/driver-ecosystem` branch.** The default `main` and `staging/owner-admin-url-fix` configuration correctly maps `krim-staging.pages.dev` hostnames to the Staging Supabase project. However, the current `staging/driver-ecosystem` branch contains a divergent configuration that always selects the Production Supabase project and does not recognize the Cloudflare Pages staging hostname before falling back to production.

A Cloudflare branch preview for that branch would therefore be expected to use Production Supabase if deployed from this branch using its current `platform/krim-config.js`. This is a source-level determination; no such branch preview was deployed or accessed during this audit.

## 1. Supabase projects verified

Read-only Supabase project metadata:

| Environment | Project ref | Region | Status |
|---|---|---|---|
| Production | `ebltviniygljwwseplph` | ap-northeast-1 | ACTIVE_HEALTHY |
| Staging | `qrpcivhdxobiaofppbkl` | ap-south-1 | ACTIVE_HEALTHY |

Both are separate projects in the same Supabase organization. Their database engine versions differ (Production PostgreSQL 17.6.1.165; Staging 17.11.0.018), so this audit does not claim binary/runtime parity.

## 2. Branch configuration comparison

### `main` and `staging/owner-admin-url-fix`

Both branches have identical `platform/krim-config.js` blob SHA `6f8a6a2f27dff146d94453860ea70a440c678be4`.

The configuration:
- Checks `window.location.hostname` before honoring page metadata or a global override.
- Recognizes `krim-staging.pages.dev` and every subdomain ending in `.krim-staging.pages.dev`.
- Forces those hosts to environment `preview`.
- Selects Staging project URL and publishable key for non-production environments.
- Selects Production project URL/key only when environment is `production`.

This is a useful fail-safe for Cloudflare Pages project preview and branch-preview hostnames under `krim-staging.pages.dev`.

### `staging/driver-ecosystem`

Its `platform/krim-config.js` blob SHA is `64892c980d50ee2762836d965af5ff419f32d5f9`.

Differences:
- It does not contain the `krim-staging.pages.dev` hostname override.
- It accepts `window.KRIM_ENVIRONMENT` or page metadata first.
- Otherwise, Cloudflare Pages `*.krim-staging.pages.dev` hostnames do not match its listed development/preview patterns.
- Such a host falls through to `production`.
- Its Supabase configuration contains only the Production project URL and Production publishable key; there is no Staging project branch.

**Result:** a deployment built from this branch is statically configured to connect to Production, including when served from a KRIM Staging Cloudflare branch-preview hostname unless an external override is injected. Do not use this branch for owner/driver staging review or runtime testing until corrected and verified.

### `staging/phase00-env-isolation`

Its `platform/krim-config.js` blob SHA is `32e320112b0ee46bcb68e4fe5e173a288ea3e263`.

This branch includes the staging hostname override and selects the Staging Supabase project for every non-production environment. It also has a `platform/krim-supabase.js` client initializer that refuses to fall back to a hardcoded Production URL/key if shared configuration is absent.

This is stronger fail-closed behavior, but the branch is historical and must not be merged wholesale: previous migration/source reconciliation found substantial divergence.

## 3. Additional legacy configuration risk

The following files were identical between `main` and `staging/owner-admin-url-fix`:
- `core/krim-config.js`
- `core/krim-supabase.js`

The legacy `core/krim-config.js` contains `ENV: "production"`, a placeholder Supabase URL and a visibly truncated placeholder key. If this legacy adapter is loaded by a page, it is not a valid staging environment configuration and may fail initialization. Whether each legacy HTML route still loads this adapter requires a route-level dependency inventory; do not assume it is active or harmless without that check.

The modern `platform/krim-supabase.js` on `main` has a hardcoded Production fallback if shared configuration is missing. On `staging/phase00-env-isolation`, this fallback is absent and missing configuration throws. The `main`/owner-admin fallback can defeat environment isolation on a page that loads the client without the shared config. Audit all imports/script tags before changing it.

## 4. Verification scope and limits

Completed:
- Read-only GitHub branch inventory for staging-related branches.
- Compared full contents and blob identities for platform config/client files on `main`, `staging/owner-admin-url-fix`, `staging/driver-ecosystem`, and `staging/phase00-env-isolation`.
- Read-only Supabase project metadata verification for Production and Staging.
- No Supabase SQL, RPC, Auth, Storage, Edge Function, or data operation was executed.

Not completed:
- Cloudflare project environment-variable names/settings or values.
- Live browser/network inspection of each branch preview.
- Route-by-route legacy adapter dependency inventory.
- Automated hostname-to-project contract test.
- Confirmation of every staging branch's config; only the named branches above were directly compared.
- Production or staging deployment SHA/configuration certification.

## 5. Required remediation

1. Treat `staging/driver-ecosystem` as **blocked for runtime testing** until its environment selection is corrected.
2. Establish one canonical shared environment resolver. Staging Cloudflare hostname detection must take precedence over page metadata and global overrides.
3. For every non-production hostname/environment, select only the Staging project. Unknown or unrecognized preview hosts should fail closed rather than default to Production.
4. Remove hardcoded Production client fallbacks from staging-capable bundles; missing shared configuration must stop initialization.
5. Inventory and retire or repair legacy `core/krim-config.js` consumers.
6. Add automated contract tests for:
   - `krim-staging.pages.dev` → Staging project.
   - `<branch>.krim-staging.pages.dev` → Staging project.
   - Production hostname → Production project.
   - localhost/preview/unknown preview → Staging or fail closed, never Production.
   - hostile `window.KRIM_ENVIRONMENT="production"` and production meta tag on staging hostname cannot override the staging hostname rule.
   - absent shared config cannot fall back to Production.
7. Verify the built preview's resolved project ref through a safe, non-mutating runtime diagnostic before allowing user review. Never expose service-role credentials; browser publishable keys are public client credentials and remain subject to RLS.
8. Do not deploy or merge any remediation until the complete route/build contract and staging-only Supabase target are verified.

## 6. Change record

- Source/config and project metadata inspection only.
- No code files modified as part of the audit.
- No secrets or key values copied into this report.
- No database, Auth, Storage, Edge Function, Cloudflare setting, or deployment changed.
- No migration or PR merged.

**Decision: Staging isolation is PARTIAL. `main` and `staging/owner-admin-url-fix` have a host-based staging route; `staging/driver-ecosystem` is Production-bound and must not be used for staging runtime review until remediated.**
