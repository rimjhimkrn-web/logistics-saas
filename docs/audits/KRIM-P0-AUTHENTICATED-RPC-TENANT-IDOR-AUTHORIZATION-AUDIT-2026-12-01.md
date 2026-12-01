# KRIM P0 Authenticated RPC, Tenant Isolation and IDOR Authorization Audit
**Date:** 2026-12-01  
**Environment:** Production Supabase catalog and function definitions; read-only static inspection  
**Disposition:** No function invocation, no JWT impersonation, no cross-tenant probes, no data mutation.

## Executive result
A focused pass reviewed authenticated-executable SECURITY DEFINER functions, private-schema exposure privileges, critical shipment/partner/document/finance RLS, and selected high-impact RPC bodies. Strong identity-bound checks exist in many critical workflows. However, the review found a callable boolean-oracle surface in the private schema and confirmed that the complete 174-function authenticated SECURITY DEFINER inventory still requires function-by-function review and staging tests.

This is not a penetration test. No cross-tenant data disclosure or unauthorized state change was demonstrated.

## Confirmed catalog facts
- Production has 333 SECURITY DEFINER functions in `public`, of which 151 are executable by `authenticated`.
- Production has 53 SECURITY DEFINER functions in `private`, of which 23 are executable by `authenticated`.
- Production has 82 SECURITY DEFINER functions in `krim_internal`; none are executable by anon or authenticated.
- No anon-executable SECURITY DEFINER functions were found in these three schemas.
- Schema USAGE: `authenticated` has USAGE on `private`; anon does not. Neither anon nor authenticated has USAGE on `krim_internal`.
- The database session did not expose a readable PostgREST exposed-schema setting (`current_setting('pgrst.db_schemas')` returned NULL). Therefore, this audit cannot conclude whether `private` is currently routable through the Data API. The database privilege posture still grants authenticated schema USAGE and EXECUTE on 23 private SECURITY DEFINER functions; verify the actual API exposed-schema configuration and remove unnecessary grants regardless.
- All reviewed SECURITY DEFINER functions use a configured function-level search_path, commonly empty search_path. This is a positive hardening control, not proof of correct authorization.

## P0 — Authenticated callable SECURITY DEFINER boolean oracles in private schema
The following functions accept arbitrary organization/shipment/country IDs and return a boolean derived from protected records, without binding the requested IDs to the caller's own identity or membership:
- `private.krim_partner_capability_covers_shipment(p_organization_id, p_shipment_id)`
- `private.krim_partner_compliance_is_current(p_organization_id)`
- `private.krim_warehouse_org_eligible(p_organization_id)`
- `private.krim_market_country_operational(p_country_id)`

All four are SECURITY DEFINER and EXECUTE-granted to authenticated; their function bodies do not call `auth.uid()` or require membership/permission. They return only booleans, not rows, but can be used as cross-tenant existence/eligibility oracles if `private` is exposed through PostgREST or another authenticated RPC route. They can reveal whether a competitor organization is compliant, has route capability for a shipment, qualifies as a warehouse, or whether a market is operational.

**Required fix:** revoke EXECUTE from anon/authenticated unless a documented client use case exists. If a client-facing result is genuinely required, create a public wrapper that derives the caller identity and limits checks to the caller's own organization and authorized shipment. Keep raw helpers callable only by trusted backend/service-role execution. Verify API exposed schemas and test direct RPC denial in staging.

## P1 — Private schema client-role exposure should be removed or explicitly justified
- Authenticated has schema USAGE on `private` and EXECUTE on 23 SECURITY DEFINER functions. The private schema contains both internal helper functions and operational RPC implementations.
- Several functions are individually well guarded (AAL2 + admin/platform permission, active membership, exact shipment/customs/assignment checks, reviewer separation, or private evidence ownership). Examples include driver licence expiry administration, customs document submission/review, customs broker assignment, claims review, warehouse transitions, and refund workflow functions.
- Direct exposure of these private implementation functions creates an unnecessarily broad API surface and makes future authorization mistakes easier. Keep implementation routines private to trusted execution and expose a small, reviewed public RPC surface. If PostgREST does not expose `private`, that reduces direct API reachability but does not remove the excessive database EXECUTE grants.
- Revoke EXECUTE selectively only after caller inventory confirms wrappers and Edge Functions; do not mass-revoke without dependency analysis.

## P1 — Shipment/document/ledger RLS reviewed in this pass
- `krim_shipments` authenticated SELECT policy scopes customers to active membership, assigned partners to assignment membership, operations users to shipment.view, and eligible partners to open opportunities plus current compliance and capability checks.
- `krim_shipment_partner_assignments` authenticated SELECT scopes customers to their shipment organization and partners to their own organization.
- `krim_shipment_documents` SELECT is scoped to the shipment's customer organization. Partner access is not generally granted by this policy; any partner document workflow must use a separately reviewed grant/path.
- `krim_document_records` SELECT is organization-scoped; `krim_document_access_grants` SELECT is limited to owning organization or explicit user.
- Ledger transaction and entry SELECT policies are organization-scoped through the parent transaction. Authenticated has SELECT, not direct write grants on these two ledger tables in the reviewed grants inventory.
- Existing P0 findings still apply: authenticated can directly write referral and revenue allocation tables under org-access RLS; direct finance permission/approval controls are not consistently enforced at the table layer. These require separate remediation and do not become safe merely because SELECT is tenant-scoped.

## P1 — Direct authenticated writes to business/trust and finance records
- `krim_partner_discovery_profiles`: authenticated has SELECT/INSERT/UPDATE/DELETE and the RLS policy is organization-scoped ALL. As already recorded in the identity audit, there is no demonstrated column-level boundary preventing self-edit of verification/visibility/onboarding trust fields. Revoke direct writes and provide a guarded partner-edit RPC; keep trust fields admin-controlled and auditable.
- `krim_customer_referrals`: authenticated has INSERT/UPDATE/DELETE under a policy requiring access to both referenced acquisition profiles. This protects tenant ownership but does not establish that users are authorized to create or alter referral attribution, qualification, fee terms, or reward state. Make referral attribution immutable after creation and write through a guarded RPC.
- `krim_revenue_allocations`: authenticated has INSERT/UPDATE/DELETE under organization-isolation RLS. Org membership is not a finance permission. Remove direct client writes; only trusted finance workflow functions should create or amend revenue allocations with approval/audit controls.
- These are confirmed privilege/policy design gaps; no fraudulent or cross-tenant row mutation was attempted or observed.

## P1 — Refund workflow functions need activation gate alignment
- `private.krim_refund_request_submit` is authenticated-executable. It requires a paid order, exact full amount (partial refunds disabled), and either the customer user or active membership in the order's customer organization.
- `private.krim_refund_request_review` requires AAL2, active finance/platform/operations membership, finance.manage or admin.platform, and prevents the customer requester reviewing their own request.
- `private.krim_claim_razorpay_refund_execution` requires AAL2, the same approving reviewer, distinct customer requester, active finance membership and permission, approved-pending-execution state, no provider refund ID, and a paid INR Razorpay order with matching amount. It atomically claims the request and returns a bounded provider-execution payload; this database function itself does not call Razorpay.
- These controls are meaningful, but the broader platform's payment/refund activation gate remains disabled/NO-GO. Confirm no Edge Function or external worker can execute the returned payload while refunds are disabled. Do not infer that this database function itself sends a refund.

## P1 — Caller-supplied organization identifiers require strict binding
- Customs broker assignment, close, document review and customs transition routines accept actor-organization IDs as parameters. The reviewed bodies generally validate that the actor organization matches the shipment customer, accepted broker, or authorized platform/operations organization and that the caller has the required permission. This is a sound pattern only when consistently applied.
- Retain tests proving arbitrary organization IDs, another tenant's shipment/customs case, an unrelated broker assignment, and spoofed actor organization are rejected.
- The helper functions `private.krim_has_organization_access` and `private.krim_has_permission` compare the supplied user ID to `auth.uid()` whenever an authenticated JWT is present; this prevents an authenticated caller from asking about another user's membership/permission. Preserve that identity binding.

## P2 — Additional RPC hygiene
- Trigger-only `public.generate_tracking_number()` is executable by anon and authenticated. It is a trigger function and not a direct data-access RPC, but unnecessary direct EXECUTE should be revoked after confirming trigger operation is unaffected.
- Build a machine-readable RPC registry recording function name/signature, schema, SECURITY DEFINER, owner, search_path, EXECUTE grants, caller identity source, permission, organization binding, exact object binding, mutation class, and external side effects.
- Every function that accepts a user ID, organization ID, shipment ID, assignment ID, document ID, payment ID, or storage path must have explicit ownership/authorization tests for a second tenant.

## Required test matrix (staging/disposable identities only)
1. Customer A cannot read, update, cancel, add documents to, or create customs cases against Customer B shipments.
2. Partner A cannot inspect Partner B compliance/capability/warehouse eligibility, access Partner B shipment documents, accept Partner B assignments, or reuse Partner B capacity.
3. Caller cannot spoof `p_user_id`, `p_organization_id`, `p_actor_organization_id`, `p_submitter_organization_id`, reviewer IDs, shipment IDs, assignment IDs, or document IDs.
4. A revoked/expired member, suspended organization, expired compliance approval, or revoked capability is rejected at action time and on idempotent retry.
5. Authenticated client cannot directly execute internal boolean helpers or private implementation routines unless explicitly allowlisted.
6. Customer cannot review own claim/refund; partner cannot review own verification; admin requires AAL2 and reviewer separation.
7. Finance tables reject authenticated direct INSERT/UPDATE/DELETE; only approved workflow RPCs can write.
8. Refund provider execution remains unreachable while the payment/refund feature gate is disabled.
9. Cross-tenant storage paths, guessed object names and signed URLs are rejected.

## Scope limitations
- Static inspection of production definitions, grants, schema usage, and selected RLS policies only.
- No RPCs were invoked, no authenticated test identities were used, no cross-tenant IDOR probes were run, and no records were modified.
- The complete 174-function authenticated SECURITY DEFINER inventory has not yet received a per-function source review. The present findings are a focused sample, not a clean bill of health for all RPCs.
- Actual PostgREST exposed-schema configuration could not be read from the database session; verify in project API settings.
- No production or staging DDL, grants, RLS policies, secrets, Edge Functions, or deployment settings were changed.
- Migration reconciliation, partner activation, dispatch, payments and payouts remain NO-GO.
