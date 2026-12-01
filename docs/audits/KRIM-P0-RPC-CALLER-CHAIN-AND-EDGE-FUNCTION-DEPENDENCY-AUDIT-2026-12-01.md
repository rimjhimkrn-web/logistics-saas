# KRIM P0 RPC Caller-Chain and Edge Function Dependency Audit
**Date:** 2026-12-01  
**Environment:** Production PostgreSQL catalog and deployed Supabase Edge Function source; read-only  
**Status:** Caller mapping pass completed for selected high-risk helpers and refund execution. No function invoked and no deployment or database mutation.

## Executive result
This pass traced live SQL function-body references, cron commands, triggers, and selected deployed Edge Function sources for the private SECURITY DEFINER functions prioritised in the RPC registry. It found that three private eligibility helpers are consumed by database-side lifecycle/readiness routines, one helper has no downstream SQL caller in the inspected function-body inventory, and the refund-execution claim has one explicit Edge Function caller protected by a disabled-by-default environment gate.

No blanket revocation is safe. The correct remediation is to revoke direct client EXECUTE from helper functions while preserving trusted owner-context calls from reviewed SECURITY DEFINER callers, after a staging dependency test. Do not revoke the shared organization/permission primitives without tracing every dependent path.

## 1. Private helper caller map

### A. `private.krim_market_country_operational(bigint)`
**Authenticated EXECUTE:** Yes  
**Observed SQL callers:**
- `private.krim_enforce_market_activation_on_shipment_write()` (trigger function; not directly executable by authenticated)
- `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)` (internal eligibility predicate; not directly executable by authenticated)
- Additional reference appeared in a guarded capacity-availability lane publication trigger function.

**Disposition:** Retain internal use; revoke direct authenticated EXECUTE after confirming all calls execute as function owner and after staging tests. No public client wrapper is needed unless an actual user-facing market-status feature is identified.

### B. `private.krim_partner_capability_covers_shipment(bigint,bigint)`
**Authenticated EXECUTE:** Yes  
**Observed SQL callers:**
- `public.krim_accept_global_quote(bigint)`
- `public.krim_admin_review_capacity_resource(bigint,text,text)`
- `public.krim_admin_review_network_lane(bigint,text,text)`
- `public.krim_admin_review_partner_capability(bigint,text,text)`
- `public.krim_admin_review_partner_service_area(bigint,text,text)`
- `public.krim_admin_review_warehouse_facility(uuid,text,text)`
- `public.krim_assign_driver_to_partner_shipment(bigint,uuid)`
- `public.krim_award_leg_partner_quote(bigint)`
- `public.krim_create_global_shipment(bigint,bigint,bigint,text,numeric)`
- `public.krim_customer_list_partner_quotes(bigint[])`
- `public.krim_partner_reserve_shipment_leg_capacity(...)`
- `public.krim_partner_submit_service_area(...)`
- `public.krim_partner_submit_service_capability(...)`
- `public.krim_respond_to_partner_assignment(bigint,boolean,text)`
- `public.krim_submit_leg_partner_quote(...)`
- `public.krim_submit_partner_quote(...)`
- `private.krim_leg_dispatch_authorization_is_current(...)`
- `private.krim_guard_leg_dispatch_authorization()` and capacity availability lane guard trigger routines.

**Disposition:** High-value internal helper. Keep database-internal use. Revoke direct authenticated EXECUTE only after testing all listed callers in staging. Any user-facing capability result must be returned by a public wrapper that derives the caller's organization and validates access to the exact shipment.

### C. `private.krim_partner_compliance_is_current(bigint)`
**Authenticated EXECUTE:** Yes  
**Observed SQL callers:** Used in the partner eligibility and capacity/lane lifecycle routines, including partner quote/assignment eligibility, capacity resource/availability guards, service-area/capability workflows, and exact-leg dispatch authorization. The function-body scan also identified the partner dispatch authorization predicate and associated trigger guards.

**Disposition:** Internal eligibility helper. Revoke direct authenticated EXECUTE after validating all dependent SECURITY DEFINER routines and trigger paths. Never expose arbitrary-organization compliance status to a client. If a partner needs to see its own compliance state, use a caller-bound self-organization wrapper returning only the minimum actionable status.

### D. `private.krim_warehouse_org_eligible(bigint)`
**Authenticated EXECUTE:** Yes  
**Observed SQL callers:** No additional SQL function body, trigger action, or cron command reference was returned in the bounded exact-name scan beyond the function itself. Warehouse RPCs exist, but the scanned references did not prove they call this helper.

**Disposition:** Strongest revocation candidate in this group. Before revocation, search all Edge Function source, frontend source, dynamic SQL and external jobs for direct RPC use. If none exists, revoke authenticated EXECUTE in staging and run warehouse onboarding, facility registration, review and dashboard tests. Do not infer unused solely from the SQL scan.

### E. `private.krim_user_has_active_partner_assignment(bigint)`
**Authenticated EXECUTE:** Yes  
**Observed SQL callers:** No downstream SQL function-body, trigger or cron caller was identified in the bounded exact-name scan. The helper itself was returned by the catalog search.

**Disposition:** Potential unused direct RPC / boolean oracle. Search frontend, Edge Functions and external integrations. If no legitimate direct use exists, revoke authenticated EXECUTE. If used, replace with a wrapper that checks caller membership and shipment visibility before returning a result.

## 2. Shared private identity helpers — do not revoke blindly
- `private.krim_has_organization_access(uuid,bigint)`
- `private.krim_has_permission(uuid,bigint,text)`

These are called by multiple deployed Edge Functions and database routines. The Edge Function review confirmed:
- `create-global-razorpay-order` calls `krim_has_organization_access` after authenticating the user and checking the requested organization.
- `verify-razorpay-payment` calls `krim_has_organization_access` for the shipment's customer organization after authenticating the user.
- `krim-notification-provider-adapter` calls `krim_has_permission` for `admin.platform` after validating the user session.
- Other reviewed admin, customs, claims and warehouse routines use the shared organization/permission helpers.

The helper implementations bind a supplied user ID to `auth.uid()` for authenticated calls (previous audit). Keep these primitives only as reviewed internal dependencies; a later change can remove direct client EXECUTE if no client code calls them directly. Preserve trusted caller chains and run full E2E tests.

## 3. Refund execution caller chain — explicit feature gate found
Deployed Edge Function `execute-razorpay-refund`:
- Status ACTIVE, version 7, `verify_jwt=true`.
- Explicitly checks environment variables:
  - `KRIM_LEGACY_REFUND_EXECUTION_ENABLED` must equal `true`.
  - `KRIM_LEGACY_REFUND_APPROVAL_VERSION` must equal `2026-11-15-v1`.
- If either condition is not met, returns HTTP 503 with `KRIM_REFUND_EXECUTION_NOT_APPROVED` before authenticating or invoking the refund RPC.
- If enabled, validates the bearer session and UUID request ID, then calls `private.krim_claim_razorpay_refund_execution(uuid)` using the caller's user-scoped client.
- The database claim requires AAL2, finance permission, reviewer identity, requester/reviewer separation, full amount and paid payment state (prior audit).
- The Edge Function then calls the Razorpay refund API with the stable idempotency key; provider final status is intended to be reconciled by signed refund webhook.

**Important:** The code contains a strong explicit feature gate, but the actual secret values are not readable through the audited tool and were not checked. Therefore, we cannot assert the gate is currently disabled based solely on source. Verify the two environment settings in the Supabase dashboard without disclosing values; confirm the enabled flag is absent/false and the approval version is not set to the required value. Keep the refund function deployed but fail-closed until a separately approved legacy refund exception is documented. Current KRIM partner-direct freight model does not authorize new platform freight refunds.

No refund function was invoked and no provider request was sent.

## 4. Payment order and verification Edge Function callers
- `create-global-razorpay-order` (JWT required) authenticates the user, validates request fields, checks organization access using `krim_has_organization_access`, then reads the payment capability registry and applies the country/currency/provider capability gate. This is a legacy checkout path and must remain disabled for KRIM's partner-direct freight model unless specifically approved.
- `verify-razorpay-payment` (JWT required) authenticates the user and checks customer organization access before verifying order/payment and shipment binding. Keep the endpoint subject to the global payment activation gate.
- `create-razorpay-order` is deployed ACTIVE but the function source retrieval returned only deployment metadata without source content; its caller and gate could not be confirmed in this pass.
- `razorpay-webhook` is JWT-disabled by design and performs provider signature verification (previous audit).
- Cashfree endpoints remain retirement/legacy paths; do not re-enable.

## 5. Additional deployed Edge Function observations
- `global-admin-control`: JWT required; validates authenticated user, obtains MFA assurance level and requires AAL2 before privileged control actions.
- `krim-notification-provider-adapter`: JWT required; authenticates user and checks `admin.platform` via shared permission helper.
- `krim-global-growth-operations`: JWT required; authenticates the user and uses service-role operations after user authorization; public discovery intake path records signals but explicitly does not activate a partner.
- `krim-driver-tracking-session`: JWT required; authenticates user before privileged tracking-session work.
- `krim-ai`: JWT required; derives current user context using `krim_ai_current_user_context()`, rather than accepting a caller-supplied user ID for role context.
- Edge Function list includes multiple JWT-disabled endpoints (provider webhook, public tracking, public contact inquiry, notification retry worker, retired Cashfree webhook). Their individual justification and guards are covered in the earlier API/storage audit. No new unclassified JWT-disabled endpoint was found in this pass.

## 6. Cron and trigger caller results
- No cron command directly referenced the five selected helper names or a refund function.
- No trigger action statement directly referenced these helper names or refund functions; trigger functions may call them internally, as recorded above.
- Cron and trigger scans are static and bounded to catalog-visible definitions. They do not reveal external schedulers, frontend callers, dynamic SQL strings, or hidden service integrations.

## 7. Repository source search limitations
GitHub code search on the default branch returned no indexed matches for the five private helper names and selected refund RPC names. This is not proof that the repository has no callers: the repository search index returned no results, and code search does not inspect all historical branches, generated bundles, external deployments, or dynamically composed RPC names. A local full-repository text search on the exact deployed commit is still required before any revocation.

## 8. Safe revocation order
1. Preserve `krim_has_organization_access` and `krim_has_permission` while their Edge Function and SQL caller chains exist.
2. In a staging clone, remove authenticated EXECUTE from the four direct boolean helpers and `krim_user_has_active_partner_assignment`; verify all internal SECURITY DEFINER and trigger call chains still succeed.
3. Search all app source, deployed frontend bundles, all Edge Functions, workflows and external jobs for direct RPC names and aliases.
4. If any legitimate client feature needs results, expose a public wrapper that derives caller identity and limits the result to own organization/authorized records.
5. Test negative cross-tenant IDs and revoked/expired memberships, plus positive authorized partner/customer/warehouse journeys.
6. Only then prepare an explicit production migration with dependency evidence, rollback SQL and owner approval. Never change production grants during this audit phase.

## Scope limitations and disposition
- Read-only source/catalog inspection only. No Edge Function invoked, no payment/refund API called, no cron job run, no JWT impersonation and no database changes.
- The exact source of `create-razorpay-order` could not be retrieved. GitHub default-branch code search yielded no indexed results. Full repository checkout/source grep remains outstanding.
- Refund environment gate values were not read; source gate exists, runtime state unverified.
- P0 migration reconciliation remains NO-GO. Partner activation, dispatch, payments and payouts remain NO-GO pending all required remediation and tests.
