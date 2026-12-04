# KRIM P0 Application, Edge Function and Repository RPC Dependency Inventory
**Date:** 2026-12-01  
**Scope:** Live production Supabase Edge Function inventory/source, GitHub default-branch code search, targeted database caller scans  
**Status:** Partial source inventory completed; full repository checkout/source grep remains outstanding. Read-only; no deployment or data changes.

## 1. Executive result
- Retrieved the live deployed source for all 22 Edge Functions returned by the production Supabase function-list endpoint.
- Exact-string scan of all retrieved Edge Function source files found **no direct reference** to the five high-risk private helper RPCs:
  - `krim_market_country_operational`
  - `krim_partner_capability_covers_shipment`
  - `krim_partner_compliance_is_current`
  - `krim_warehouse_org_eligible`
  - `krim_user_has_active_partner_assignment`
- The refund Edge Function `execute-razorpay-refund` directly calls `krim_claim_razorpay_refund_execution`.
- `create-global-razorpay-order`, `verify-razorpay-payment`, `krim-payment-verification-status`, `krim-notification-retry-worker`, and `krim-notification-provider-adapter` contain references to shared authorization helpers already identified in the prior caller-chain report.
- GitHub code search for `supabase.rpc`, `createClient(`, the private helper names, refund RPC names, and `functions.invoke` returned no indexed matches on the repository default branch. This search result is inconclusive: GitHub code search index did not return repository files, so it cannot establish absence of frontend or workflow callers.
- No full repository archive/checkout or source tree listing capability was available through the connected GitHub actions in this pass. Therefore frontend bundles, generated assets, all workflow files and external service code have not been exhaustively scanned.

## 2. Production Edge Function inventory
The live project returned 22 ACTIVE functions. Source was retrieved for each and scanned for the exact RPC/function identifiers listed above.

| Edge Function | Version | JWT required | Relevant finding |
|---|---:|---|---|
| `public-shipment-tracking` | 23 | No | No selected helper RPC names found |
| `krim-driver-tracking-session` | 7 | Yes | No selected helper RPC names found |
| `create-global-cashfree-order` | 13 | Yes | Retired response; HTTP 410 |
| `create-global-razorpay-order` | 25 | Yes | Calls `krim_has_organization_access`; legacy checkout remains subject to payment capability gate |
| `create-razorpay-order` | 15 | Yes | Retired response; HTTP 410 |
| `global-admin-control` | 28 | Yes | Authenticated admin control; AAL2 gate in source |
| `razorpay-webhook` | 28 | No | Provider webhook; raw-body signature validation previously audited |
| `verify-razorpay-payment` | 25 | Yes | Calls `krim_has_organization_access`; legacy payment verification subject to payment activation gate |
| `process-payment--` | 15 | Yes | Retired response; HTTP 410 |
| `krim-global-growth-operations` | 15 | Yes | No selected private helper names found; authorized growth operations |
| `krim-payment-verification-status` | 14 | Yes | Calls `krim_has_organization_access` |
| `krim-driver-gps-update` | 9 | Yes | No selected private helper names found; GPS remains subject to consent/launch flags |
| `verify-global-cashfree-payment` | 15 | Yes | Retired response; HTTP 410 |
| `krim-notification-retry-worker` | 14 | No | Calls `krim_has_permission`; worker-specific secret/admin gate previously audited |
| `krim-ai` | 28 | Yes | No selected private helper names found; uses current-user context helper |
| `krim-payment-capability-status` | 12 | Yes | No selected private helper names found |
| `krim-public-contact-inquiry` | 20 | No | Public intake endpoint; no selected helper names found |
| `execute-razorpay-refund` | 7 | Yes | Calls `krim_claim_razorpay_refund_execution`; explicit environment approval gate |
| `krim-global-payment-options` | 11 | Yes | No selected private helper names found |
| `cashfree-payment-webhook` | 14 | No | Retired response; HTTP 410 |
| `krim-notification-provider-adapter` | 18 | Yes | Calls `krim_has_permission` for `admin.platform` |
| `krim-auth-workspace-route` | 1 | Yes | No selected private helper names found |

JWT-disabled endpoints are not inherently unsafe: public contact/tracking and provider/worker endpoints require their own narrow protections. Their separate controls and limitations are recorded in the earlier API/storage audit.

## 3. Payment endpoint retirement findings
Source retrieval confirmed the following endpoints return HTTP 410 and do not create or verify payments:
- `create-razorpay-order`
- `process-payment--`
- `create-global-cashfree-order`
- `verify-global-cashfree-payment`
- `cashfree-payment-webhook`

The retired Razorpay/Cashfree creation and verification endpoints return no-store responses explaining that the legacy integration is retired. This is a useful safety layer, but deployed functions remain ACTIVE as deployment objects. Do not equate ACTIVE deployment metadata with an operational payment route.

The canonical Razorpay global order/verification endpoints remain deployed and require a separate activation decision. KRIM's partner-direct freight model does not authorize KRIM to collect freight payments or settle partners. Keep the capability registry and checkout gates disabled unless legal/CA and operating-model approval explicitly changes.

## 4. RPC dependency result for selected private helpers
| Private function | Edge Function exact-name references | SQL caller status | Proposed next action |
|---|---|---|---|
| `krim_market_country_operational` | None found in 22 deployed source files | Database trigger/internal lifecycle callers found | Preserve internal callers; candidate to revoke direct authenticated EXECUTE after staging owner-context test |
| `krim_partner_capability_covers_shipment` | None found | Many public SECURITY DEFINER lifecycle/admin/customer/partner callers | Preserve internal callers; revoke direct client EXECUTE only after staging regression tests |
| `krim_partner_compliance_is_current` | None found | Partner eligibility, capacity and dispatch caller chain found | Preserve internal callers; revoke direct client EXECUTE only after staging regression tests |
| `krim_warehouse_org_eligible` | None found | No SQL caller identified in bounded scan | Candidate for staging revocation after frontend/external caller search |
| `krim_user_has_active_partner_assignment` | None found | No SQL caller identified in bounded scan | Candidate for staging revocation after frontend/external caller search |

A lack of exact string matches is not proof of no indirect/dynamic caller. Search may miss generated bundles, aliases, schema-qualified identifiers, string concatenation, RPC wrappers, or remote integrations.

## 5. Shared helper dependencies
The deployed Edge Functions use:
- `private.krim_has_organization_access` from global Razorpay order creation, Razorpay payment verification, and payment verification status.
- `private.krim_has_permission` from notification retry/admin notification adapter paths.

Do not revoke these shared helpers until direct callers are converted to reviewed wrappers and all dependent routines are tested.

## 6. Repository source discovery limitations
GitHub default-branch search was attempted for:
- `supabase.rpc`
- `createClient(`
- `functions.invoke`
- each of the five private helper identifiers
- `krim_claim_razorpay_refund_execution`
- `execute-razorpay-refund`

All returned no indexed file results. This is an index/search limitation, not proof of zero code references. The connected GitHub tools exposed file fetch/search but not a repository tree/clone/download action suitable for a complete source grep. Historical branches, current main frontend source, built assets, and workflow files remain to be searched through a full checkout or a purpose-built CI scan.

## 7. Safe next technical step
Create a CI-only source scanner on a temporary audit branch that:
1. Checks out the exact repository commit and all tracked source files.
2. Scans frontend source, generated build assets, Supabase functions, workflow YAML, SQL migrations, scripts and docs for direct RPC names and generic `.rpc(` / `functions.invoke(` calls.
3. Resolves wrapper variables and string-constructed function names where possible.
4. Emits a sanitized CSV/JSON inventory containing path, line, identifier, call site and commit SHA (no environment values or secrets).
5. Runs against all currently active branches relevant to production/staging and records branch/commit.
6. Fails if a private implementation helper is called from browser code or if a retired payment endpoint is referenced as active checkout.
7. Does not run database migrations, print environment secrets, or alter any runtime.

Only after that source inventory is reviewed should a staging-only migration test remove authenticated EXECUTE from the selected private helpers. Verify all SECURITY DEFINER owner-context callers still work, then add negative cross-tenant direct-RPC tests. Production grants remain unchanged.

## 8. Final status
- 22/22 deployed Edge Function source files retrieved and exact-string scanned.
- 5 selected private helper names: zero exact references found in those Edge Functions.
- Refund claim: one direct deployed Edge Function caller, behind an explicit source-level environment gate; runtime values unverified.
- Shared authorization helpers: direct Edge Function callers confirmed; preserve.
- Legacy payment endpoints: 5 retirement/HTTP 410 responses confirmed; canonical global Razorpay routes remain separate.
- Full frontend/repository/workflow source scan: NOT COMPLETE.
- No production/staging database mutation, function invocation, payment/refund call, environment setting read, or deployment occurred.
- P0 migration reconciliation remains NO-GO; partner activation, dispatch, payments and payouts remain NO-GO pending remediation and verified tests.
