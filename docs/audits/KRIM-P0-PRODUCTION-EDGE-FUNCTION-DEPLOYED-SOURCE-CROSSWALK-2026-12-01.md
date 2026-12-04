# KRIM P0 — Production Edge Function deployed-source crosswalk
Date: 2026-12-01

## Scope and method
Read-only comparison of the live Production Supabase Edge Function inventory and each deployed function's retrieved `index.ts` against `supabase/functions/<slug>/index.ts` on repository `main`. The Supabase function source retrieval returned the deployed version and source bytes; GitHub returned the current main-branch file content and Git blob SHA. Exact equality below means byte-for-byte equality of the retrieved `index.ts` only. It does not prove the original deployment commit, bundled dependency graph, secret values, or runtime configuration.

No function was invoked, deployed, modified, or disabled. No secrets were read.

## Inventory
Production project reference: `ebltviniygljwwseplph`.
Live inventory: 22 ACTIVE functions. Staging inventory: 6 ACTIVE functions (separately reconciled in the staging provenance report).

## Production crosswalk results

### Exact byte-for-byte main-source matches — 12
| Function | Deployed version | verify_jwt | Result |
|---|---:|---|---|
| `krim-payment-verification-status` | 14 | true | Exact |
| `global-admin-control` | 28 | true | Exact |
| `verify-razorpay-payment` | 25 | true | Exact |
| `krim-public-contact-inquiry` | 20 | false | Exact |
| `process-payment--` | 15 | true | Exact |
| `krim-ai` | 28 | true | Exact |
| `krim-notification-retry-worker` | 14 | false | Exact |
| `execute-razorpay-refund` | 7 | true | Exact |
| `razorpay-webhook` | 28 | false | Exact |
| `create-global-razorpay-order` | 25 | true | Exact |
| `krim-notification-provider-adapter` | 18 | true | Exact |
| `krim-global-payment-options` | 11 | true | Exact |

### Present on main, but deployed source differs — 8
| Function | Deployed version | verify_jwt | Deployed bytes | Main bytes | Finding |
|---|---:|---|---:|---:|---|
| `verify-global-cashfree-payment` | 15 | true | 805 | 807 | Non-identical; main blob shared with two other legacy Cashfree retirement stubs |
| `cashfree-payment-webhook` | 14 | false | 805 | 807 | Non-identical; main blob shared with two other legacy Cashfree retirement stubs |
| `create-global-cashfree-order` | 13 | true | 805 | 807 | Non-identical; main blob shared with two other legacy Cashfree retirement stubs |
| `create-razorpay-order` | 15 | true | 817 | 841 | Non-identical |
| `krim-payment-capability-status` | 12 | true | 5,859 | 3,805 | Material size difference; inspect semantic changes before any deployment |
| `public-shipment-tracking` | 23 | false | 10,766 | 10,378 | Material size difference; preserve live safeguards pending detailed diff |
| `krim-driver-gps-update` | 9 | true | 12,319 | 11,610 | Material size difference; preserve consent/disablement safeguards pending detailed diff |
| `krim-driver-tracking-session` | 7 | true | 10,485 | 10,053 | Material size difference; inspect before any deployment |

The three Cashfree deployed stubs are each 805 bytes while the main file is 807 bytes; their endings match, but a normalized comparison also differed. This is not classified as harmless whitespace. Their exact difference must be inspected before retirement or replacement.

### No matching function directory on main — 2
| Function | Deployed version | verify_jwt | Deployed bytes | Finding |
|---|---:|---|---:|---|
| `krim-auth-workspace-route` | 1 | true | 2,892 | No `supabase/functions/krim-auth-workspace-route/index.ts` on main |
| `krim-global-growth-operations` | 15 | true | 18,376 | No `supabase/functions/krim-global-growth-operations/index.ts` on main |

A missing main-branch file is not evidence that the deployed function is unauthorized or obsolete. Search historical branches, tags, PRs and commits before classifying it.

## Result
- Live Production functions: 22.
- Exact current-main source matches: 12.
- Present on main but non-identical deployed source: 8.
- No matching main source directory: 2.
- Deployment-to-original-Git-commit provenance: not yet established. A current main blob match is source-content parity, not proof of the historical commit used for deployment.
- Complete bundle parity: not established; comparison covers retrieved `index.ts` only.

## Required next actions
1. Inspect exact textual diffs for all 10 non-parity functions (8 mismatches + 2 missing paths).
2. Search historical branches, tags, PRs and commit history for the two missing functions and older deployed source versions.
3. Record per-function source blob SHA, candidate commit SHA, deployment version/time, JWT setting, and dependency files.
4. Review the security-sensitive tracking/GPS changes against the live database authorization model and consent gates.
5. Keep Cashfree endpoints in retirement-only posture; do not enable collection. Do not deploy source merely to make the counts match.
6. Review the production payment capability and legacy order functions against the current payment NO-GO policy before any future deployment.
7. Capture secret *names and configuration metadata only*; do not attempt to retrieve or publish secret values.

## Safety decision
This is a source-provenance audit, not a deployment recommendation. Production and staging function deployments remain unchanged. Payment collection, refunds, partner settlement and live staging market migration remain NO-GO under the current operating gates.
