# KRIM P0 — Driver no-auth staging preview readiness audit

Date: 2026-12-01
Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

## Scope

Read-only source review of all 18 Driver OS staging pages under `app/driver/staging/`, the driver sign-in/sign-up pages, and the staging environment configuration. No authentication attempt, Supabase request, database read/write, or operational action was performed.

## Findings

| Finding | Count |
|---|---:|
| Driver OS staging pages reviewed | 18 |
| Pages calling `auth.getSession()` | 17 |
| Pages with `KRIM_AUTH_DISABLED` / `KRIM_STAGING_PREVIEW` preview branch logic | 0 |
| Pages performing Supabase table reads after a valid session | 17 |
| Pages with literal Supabase RPC calls | 7 |
| Pages with no Supabase auth/session call (static page) | 1 |

The single static page is `page-02-assignment-inbox.html`. It does not call Supabase or require a session. The other 17 pages call `auth.getSession()`; when no session exists, they generally display a public-preview / not-signed-in message and do not load private records. Page 01 explicitly tells the visitor to use Driver Sign In. The reviewed pages do not immediately redirect unauthenticated visitors to sign-in.

The shared root `config.js` sets `window.KRIM_AUTH_DISABLED = true` on preview hosts, but none of the 18 Driver OS pages consumes this flag. Therefore the flag does **not** disable authentication or create a data-rich owner review mode.

The 7 pages with literal RPC call sites are pages 04, 05, 06, 07, 10, 12 and 16. Their calls occur in authenticated workflows; public no-session paths return before the protected data/action code. This was static control-flow inspection only, not runtime verification.

## Decision

**Backend environment selection:** static contract and dependency checks pass; actual browser runtime project identity remains pending.

**No-auth visual review readiness:** **NOT READY** for a complete owner review. The pages are reachable without sign-in, but 17 of 18 are session-gated and show empty/private-data states rather than representative synthetic preview data. The `KRIM_AUTH_DISABLED` flag is currently informational/config-only and must not be mistaken for a security bypass.

## Safe remediation design

1. Keep real authentication and all production/real-data operations unchanged.
2. Add a separate explicit staging-only visual preview mode, selected by hostname and a dedicated preview route/query flag.
3. Use clearly labelled synthetic fixtures only; never query Supabase for demo data and never write data.
4. Disable/hide all mutating controls, GPS, upload, acceptance, milestone, POD, incident, support, profile and security actions in visual preview mode.
5. Ensure preview mode is impossible on the Production hostname and cannot be enabled by a user-controlled query parameter on Production.
6. Keep real authenticated staging testing as a separate later gate, after backend identity is confirmed and synthetic isolation tests pass.

No application files, database objects, policies, grants, Auth settings, Storage objects or Edge Functions were changed by this audit.
