# KRIM P0 — Driver staging Supabase isolation remediation

Date: 2026-12-01

## Summary

This change repairs the driver ecosystem staging branch's frontend backend selection. The original `staging/driver-ecosystem` branch hardcoded the Production Supabase URL and publishable key in its root `config.js`, even though it marked `*.krim-staging.pages.dev` hosts as preview and set `KRIM_AUTH_DISABLED=true`. Thus the visual staging-preview/auth-disable flag did not isolate database traffic.

The remediation is proposed on a separate branch and targets only `staging/driver-ecosystem`. It is not merged or deployed.

## Source audit evidence

- 18 HTML pages under `app/driver/staging/` were reviewed for script tags.
- 17 pages load `../../../config.js` and use `window.KRIM_SUPABASE`; one additional index page has no external script tag in the inspected source.
- The driver sign-in page also loads `../config.js`, which resolves to the same root `config.js`.
- Driver dashboard and live-tracking staging pages query authenticated driver assignments, memberships, organizations and tracking events through the client initialized by that root config.
- The branch's root `config.js` set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` to Production constants before environment detection. It never selected the Staging project.
- The branch's `platform/krim-config.js` similarly hardcoded Production and did not recognize the Cloudflare staging hostname.
- Its `platform/krim-supabase.js` included a hardcoded Production fallback if shared config was missing.

## Remediation in this proposal branch

Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

1. Replaced root `config.js` with the repository's reviewed main-branch environment-aware config. The hostname-first guard forces `krim-staging.pages.dev` and all subdomains to `preview` before reading page metadata/global overrides; non-production environments select the isolated Staging project.
2. Replaced `platform/krim-config.js` with the hostname-first, dual-project configuration.
3. Replaced `platform/krim-supabase.js` with the historical fail-closed initializer: it requires the shared config and no longer contains a Production URL/key fallback.
4. Added `tests/security/driver-staging-supabase-isolation.test.mjs`, a Node VM contract test covering the root config's staging hostname precedence, production selection, localhost-to-staging mapping, and fail-closed shared client configuration.

## Test status

The test file is committed, but execution has **not yet been observed** in GitHub Actions or a local runtime in this task. It must be run before merge. The test is a source/config contract, not a live Supabase connection test.

Expected assertions:
- `krim-staging.pages.dev` selects Staging even when global/meta configuration says production.
- Branch preview hostnames under `.krim-staging.pages.dev` select Staging.
- Production GitHub Pages hostname selects Production.
- Localhost selects Staging.
- Shared platform client has no hardcoded Production fallback.

## Safety boundaries

- No database queries/RPCs, Auth operations, Storage operations, Edge Function calls, or Supabase writes were performed as part of the remediation.
- No secrets were read. The browser publishable keys already present in source are public client keys, not service-role credentials.
- No Cloudflare deployment was initiated.
- The proposal does not enable driver GPS or change driver access controls.
- The change must be preview-tested with a safe, read-only project-reference diagnostic before any runtime user review.

## Merge and release gate

Do not merge until:
1. The Node contract test passes.
2. The full driver staging page/script dependency scan is completed, including all public/legacy driver pages linked into this workspace.
3. The branch preview is verified to use Staging project ref `qrpcivhdxobiaofppbkl` without making writes.
4. Production hostname still selects Production.
5. No staging page or imported client can bypass the shared environment resolver.
6. The staging deployment owner approves the preview.

**Decision: Remediation proposal prepared; staging isolation remains NO-GO pending automated test execution and safe runtime verification.**
