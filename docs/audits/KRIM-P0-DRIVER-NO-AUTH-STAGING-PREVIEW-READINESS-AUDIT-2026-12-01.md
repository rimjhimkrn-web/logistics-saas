# KRIM P0 — Driver no-auth staging preview readiness audit

Date: 2026-12-01
Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

## Initial findings

Read-only source review of all 18 Driver OS staging pages found:
- 17 pages called `auth.getSession()` and required a real session before loading private data.
- 1 page (`page-02-assignment-inbox.html`) was static and did not call Supabase.
- None of the 18 pages originally consumed the `KRIM_AUTH_DISABLED` flag as a preview-mode branch.
- 7 pages contained literal RPC call sites (pages 04, 05, 06, 07, 10, 12 and 16); their protected action paths were behind session checks.
- Unauthenticated pages generally stayed on the page and displayed empty/private-data states rather than redirecting to sign-in. Page 01 previously instructed the user to use Driver Sign In.

## Implemented staging-only review guard

Added `assets/krim-driver-staging-auth-guard.js` and loaded it synchronously before inline page scripts on all 18 Driver OS pages and the driver sign-in/sign-up pages.

On `*.krim-staging.pages.dev` only, the guard:
1. Returns an unauthenticated result from `auth.getSession()` / `auth.getUser()`, so an existing browser session is not loaded by these pages.
2. Blocks sign-in, sign-up, OTP/OAuth, session-exchange and refresh methods.
3. Shows a visible KRIM public staging review banner.
4. Disables operational controls within the page content; keeps navigation and read-only refresh/filter/pagination controls usable.
5. Intercepts form submission before the page's own submit handlers.
6. Does not create a fake user/session and does not call `fetch`, RPC, or any Supabase data endpoint.

The static assignment inbox also loads the banner/guard but remains independent of Supabase. Driver sign-in and registration pages are visibly disabled on the staging preview. The guard returns immediately on non-staging hostnames, leaving Production authentication untouched.

## Automated verification

Workflow run: `46628137646`
Commit: `cf3078e4dcf339dcba28728179dc7db3bf6cc0d2`

- Driver staging environment isolation contract: PASS.
- Recursive driver Supabase dependency audit: PASS.
- Static link audit: PASS.

The contract test verifies:
- Staging hostname overrides hostile Production metadata.
- Staging preview auth returns no session and blocks sign-in/sign-up methods.
- Production host leaves auth behavior untouched.
- All 17 Supabase-backed driver pages load the guard synchronously after config and before page logic.
- Static assignment inbox has no Supabase client/session/RPC dependency and still loads the guard.

Cloudflare Pages deployment for commit `cf3078e`: SUCCESS.
Branch preview: `https://fix-driver-staging-supabase.krim-staging.pages.dev`.

## Important security boundary

This is a frontend-only public visual-review guard, not an authorization boundary. Supabase RLS, grants, RPC authorization and private storage policies remain the actual security controls. No authenticated driver test or database operation was performed. Do not treat this preview as evidence that live driver workflows work.

The pages expose their layouts and unauthenticated empty states, not synthetic private shipment/driver records. The next enhancement, if required, is a dedicated synthetic fixture layer that remains disconnected from Supabase and keeps every operational action disabled.

## Remaining gate

The no-auth visual review guard is deployed and automated checks pass. Actual browser confirmation of the selected Supabase project reference is still pending because the assistant's external browser/container environment cannot retrieve the Cloudflare preview. The diagnostic page remains available at:

`https://fix-driver-staging-supabase.krim-staging.pages.dev/driver-environment-diagnostic.html`

It must show environment `preview` and project reference `qrpcivhdxobiaofppbkl` before authenticated staging testing is considered.
