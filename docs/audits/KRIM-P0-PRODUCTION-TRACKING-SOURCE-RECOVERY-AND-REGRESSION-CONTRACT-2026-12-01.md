# KRIM P0 — Production tracking source recovery and regression contract

Date: 2026-12-01

## Scope

Read-only retrieval from production Supabase project `ebltviniygljwwseplph`.
The following deployed entrypoints were archived under
`recovery/production-edge-functions/`:

| Function | Deployed version | JWT verification | Source characters |
|---|---:|---|---:|
| `krim-driver-gps-update` | 9 | true | 12,319 |
| `krim-driver-tracking-session` | 7 | true | 10,485 |
| `public-shipment-tracking` | 23 | false | 10,766 |

For each function, the deployed `index.ts` differed from the corresponding
`main` file. The `main` and `staging/phase00-env-isolation` files were
byte-identical to each other for all three functions and did not match the
deployed source.

## Safeguards preserved in the archive

- GPS upload remains blocked by `CONSENT_NOTICE_APPROVED = false` and a
  deployment environment gate requiring both enablement and the matching
  legal approval version.
- Tracking-session start is blocked by the same approval conditions; the
  stop action remains available.
- GPS uploads require the shipment and driver assignment to be in transit,
  a verified driver with licence, active driver membership, exact linked
  partner/driver shipment-leg identity, an active session, and matching
  consent text/hash/version/language.
- Public tracking requires a 32-character hexadecimal tracking token.
  GPS positions are suppressed for terminal shipments, when the legal gate
  is closed, and when the session's assignment, membership, organization,
  driver, platform, or consent checks fail. Ordinary tracking events exclude
  GPS records.

## Regression contract

`tests/edge-functions/production-tracking-source-contract.mjs` checks the
recovered source snapshots for these safeguards. The workflow
`.github/workflows/krim-recovered-tracking-source-contract.yml` runs the
contract in Node.js 20.

This is a static source contract, not a Deno compile, integration test,
JWT test, or live function invocation. It does not validate environment
secret values or deployed dependencies.

## Promotion decision

**NO-GO for deployment or promotion.** The archived files are provenance
snapshots and intentionally live outside `supabase/functions/`. Do not
replace current production or staging functions with these files until a
separate review validates dependencies, runtime compatibility, secret
requirements, rate limits, privacy/legal approval, end-to-end behavior,
rollback and explicit release authorization.

No database, Edge Function, Auth, Storage, secret, or runtime setting was
changed. No function was invoked. No secrets or user tracking data were
retrieved.
