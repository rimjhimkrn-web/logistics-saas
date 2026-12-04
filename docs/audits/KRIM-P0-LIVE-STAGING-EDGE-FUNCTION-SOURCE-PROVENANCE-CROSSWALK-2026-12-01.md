# KRIM P0 — Live staging Edge Function/source provenance crosswalk
Date: 2026-12-01

## Result
A fresh read-only Supabase inventory was taken for Production (`ebltviniygljwwseplph`) and Staging (`qrpcivhdxobiaofppbkl`). All six currently deployed staging Edge Functions were retrieved through the Supabase Edge Function read API and compared byte-for-byte with `index.ts` from the historical Git commit `88eb0a3c33ea6215d9650b76201141d3caa9da05` on `staging/phase00-env-isolation`.

**All six deployed staging entrypoint files are exact byte-for-byte matches to that historical source commit.** This establishes source-content provenance for the entrypoint, not a full reproducible deployment attestation for imported dependencies, environment variables, or build output.

## Staging crosswalk

| Function | Deployed version | verify_jwt | Historical source | Exact entrypoint match |
|---|---:|---:|---|---|
| `global-admin-control` | 3 | true | `supabase/functions/global-admin-control/index.ts` | PASS |
| `krim-phase00-provision-test-organizations` | 3 | true | `supabase/functions/krim-phase00-provision-test-organizations/index.ts` | PASS |
| `krim-public-contact-inquiry` | 1 | false | `supabase/functions/krim-public-contact-inquiry/index.ts` | PASS |
| `krim-resend-email-worker` | 2 | false | `supabase/functions/krim-resend-email-worker/index.ts` | PASS |
| `krim-phase00-test-user-invites` | 4 | true | `supabase/functions/krim-phase00-test-user-invites/index.ts` | PASS |
| `owner-testing-authorize` | 6 | true | `supabase/functions/owner-testing-authorize/index.ts` | PASS |

Source commit: `88eb0a3c33ea6215d9650b76201141d3caa9da05`.

The source files were compared as complete strings; all deployed and Git source character lengths matched and no differing character was found.

## Material findings

1. **The correct source baseline is the historical Phase00 branch for these staging functions.** The active audit branch's tree does not contain the four Phase00/owner helper directories and contains a different `global-admin-control` source than the deployed staging entrypoint. Do not deploy from the active audit branch or main as a substitute.
2. `global-admin-control` deployed staging v3 exactly matches the Phase00 source, which imports the staging-project guard. The main/audit-branch copy lacks that guard and is not the correct staging deployment source.
3. `krim-phase00-provision-test-organizations` and `krim-phase00-test-user-invites` are staging-only test/provisioning functions by naming and source location. They must remain isolated to staging; before any Phase00 user provisioning, review their authorization, idempotency, cleanup and test-account restrictions. This audit did not invoke them.
4. `krim-resend-email-worker` is intentionally JWT-disabled and uses a dedicated cron-secret check in source. Preserve the secret-authenticated boundary; do not change JWT mode without a separate reviewed design.
5. `krim-public-contact-inquiry` is intentionally JWT-disabled as a public intake endpoint; it validates consent and input, uses server-provided Cloudflare client IP for throttling when present, and uses service-role operations internally. Keep request size/rate limits and abuse controls under separate runtime tests.
6. `owner-testing-authorize` is JWT-enabled and source-controlled in the Phase00 branch. It is owner-testing-only; do not expose it to production or broaden its access.
7. Deployment SHA-256 identifiers returned by Supabase are recorded in the live deployment inventory but are not Git commit SHAs. The entrypoint byte comparison is the provenance proof used here; it does not infer a commit from those deployment identifiers.

## Production inventory snapshot
Production currently lists 22 ACTIVE Edge Functions; staging lists 6 ACTIVE Edge Functions. Production includes payment-related Razorpay/Cashfree endpoints and operational functions not present in staging. This is an environment deployment difference, not a reason to bulk-deploy production functions into staging. Payment and freight settlement remain disabled under KRIM's current operating model.

## Limitations
- Read-only inventory and source retrieval only.
- No function invocation, deployment, secret access, environment-variable value retrieval, JWT-mode change, or function update.
- Exact entrypoint comparison does not independently attest remote imports, lockfiles/import maps, runtime configuration, secret values, or Supabase build pipeline.
- Production's 22 deployed functions were inventoried by name/version/JWT setting in this pass but were not all byte-crosswalked to source in this report.

## Decision
- Staging deployed function inventory: PASS (6 functions enumerated).
- Staging entrypoint source provenance: PASS (6/6 exact matches to Phase00 commit).
- Active audit/main branch as a safe staging deployment source: NO-GO for the differing/missing function sources.
- Production deployment parity: NOT REQUIRED; do not bulk sync.
- Runtime backup/recovery certification: still pending.
- Live staging market migration: NO-GO pending backup/restore gates.

No live resources were changed.
