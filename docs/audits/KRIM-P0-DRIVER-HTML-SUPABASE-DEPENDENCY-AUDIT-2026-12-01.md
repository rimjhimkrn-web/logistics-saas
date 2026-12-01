# KRIM P0 — Driver HTML Supabase dependency audit

Date: 2026-12-01

## Scope and method

A read-only GitHub Actions scanner reviewed driver-related HTML entrypoints, inline scripts, locally referenced JavaScript and recursively referenced static JavaScript imports. It records project references and client initialization markers without printing source lines or credentials.

Workflow run: `46626855192`
Artifact: `krim-driver-supabase-dependency-audit`
Artifact ID: `15477115425`
Scanned commit: `8eb552d08e487a1c7b8089a01309d7a82d0d8be0`

## Recursive scan results

| Measure | Result |
|---|---:|
| Driver-related HTML pages scanned | 78 |
| Pages with Supabase project references | 21 |
| Pages with Supabase client dependency markers | 23 |
| Local JavaScript dependency files scanned | 26 |
| Production-only client file occurrences | **0** |
| Pages referencing the Staging project | 21 |
| External dependency occurrences | 21 |
| Unresolved local dependency occurrences | **0** |

All 21 external dependencies are the same Supabase JavaScript CDN include: `https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2`. The scanner did not download or execute remote CDN code. This URL uses a floating major-version tag rather than a pinned exact release; pinning and integrity strategy should be handled as a separate supply-chain improvement after compatibility review.

The only local dependency file containing both project references and the Supabase client marker is root `config.js`. It selects Production only when `KRIM_ENVIRONMENT === "production"`; the hostname detector gives `*.krim-staging.pages.dev` priority and selects preview, which maps to the Staging project. The scan found no local dependency that references Production without also referencing Staging.

The initial count of 25 unresolved/external script references was a scanner classification limitation. The recursive scanner now distinguishes external CDN dependencies from unresolved local dependencies; it found zero unresolved local references.

## Runtime diagnostic

Added `driver-environment-diagnostic.html`, a noindex, read-only diagnostic that displays:
- browser hostname;
- `window.KRIM_ENVIRONMENT`;
- Supabase client project reference;
- expected Staging project reference.

It does not sign in, query tables, or write data. Cloudflare Pages successfully deployed commit `8eb552d` to the branch preview:

`https://fix-driver-staging-supabase.krim-staging.pages.dev/driver-environment-diagnostic.html`

The web inspection connector and container network could not retrieve this Cloudflare preview from the assistant environment. Therefore the page is deployed, but its browser-rendered result has not been independently observed here.

## Limits

- Static import analysis handles literal JavaScript import/export and importScripts references. It does not resolve computed/dynamic import paths, arbitrary runtime script injection, worker URLs assembled at runtime, or remote CDN source contents.
- The CDN library code is not downloaded or audited in this pass.
- Static source analysis does not prove actual runtime selection.
- No authenticated browser session, Supabase read/write, RPC, Auth, Storage or live business operation was executed.

## Decision

**Recursive static dependency audit: PASS within stated scope.**

**Driver staging runtime certification: PENDING.** The diagnostic page must render the expected Staging project reference `qrpcivhdxobiaofppbkl` on the deployed branch preview before authenticated driver testing is permitted.

No Production or Staging data was changed.
