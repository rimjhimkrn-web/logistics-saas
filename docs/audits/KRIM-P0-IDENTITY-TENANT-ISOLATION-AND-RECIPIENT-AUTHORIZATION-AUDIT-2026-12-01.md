# KRIM P0 Identity, Tenant Isolation and Recipient Authorization Audit — 2026-12-01

## Executive result
**NO-GO for real customer/partner/driver activation until the listed controls are corrected and tested.** The canonical organization-membership and shipment-access policies provide a substantial isolation foundation, and sensitive evidence buckets are private. However, a high-risk authenticated write surface exists on partner discovery profiles: organization members can update their own discovery record fields that include verification, visibility and onboarding status. Several legacy tables also retain broad self-update or direct-write paths that must be retired or narrowed before the legacy and canonical models coexist in production.

Read-only production catalog and row-count audit. No RLS, grants, data, storage objects or functions were changed; no cross-tenant exploit tests or authenticated sessions were run.

## 1. Canonical tenant boundary controls — positive findings
- `private.krim_has_organization_access(user_id, organization_id)` requires the requesting user identity to match `auth.uid()` and an active membership in an active organization.
- Canonical `krim_shipments` SELECT policy scopes access to:
  - the customer organization;
  - a partner organization with a non-rejected assignment plus active membership and current organization eligibility; or
  - appropriately permissioned active operations members.
- Shipment legs are scoped through the parent shipment's customer organization.
- Shipment partner assignments are readable by the customer organization or the assigned partner organization.
- Driver assignments are readable only by the assigned driver user with active driver membership in the assignment organization.
- Driver evidence rows are readable only by the owning driver for their own assignment; customer access is limited to evidence attached to a verified POD for a shipment in the customer's organization.
- Driver verification documents are readable by the owning driver; private storage read is restricted to AAL2 platform admins.
- Canonical shipment/document/POD tables have RLS enabled. Sensitive partner compliance tables and customs document tables have FORCE ROW LEVEL SECURITY.
- The inspected private buckets `krim-partner-verification`, `krim-driver-evidence`, `krim-driver-verification` and `krim-warehouse-evidence` are all configured as non-public with 10 MiB limits and MIME allowlists.

These are static policy findings, not proof from live cross-tenant test sessions.

## 2. P0 — partner discovery profile can self-edit trust and publication fields
Table: `public.krim_partner_discovery_profiles`
- Authenticated has table-level SELECT/INSERT/UPDATE/DELETE privileges.
- Its only RLS policy is `org_isolation_all`, applying to ALL commands when the user has access to the row's organization (or is a platform admin).
- Columns include `onboarding_status`, `verification_status`, `visibility_status`, `self_registration_enabled`, `source_opportunity_id`, identity and service summary fields.
- No table trigger was found on this table to prevent changes to the review-controlled fields.
- The separate `krim_internal.register_partner_discovery` SECURITY DEFINER function creates profiles in safe initial states (`registered`, `pending`, `reviewable`), but it does not remove the direct authenticated UPDATE privilege.

**Impact:** A partner member with organization access can potentially change their own profile's verification/visibility/onboarding fields without the independent admin review workflow. This is a confirmed authorization-design gap. Whether a specific public discovery query currently trusts those fields requires a separate consumer audit; do not assume the field change alone makes a partner commercially eligible, because canonical shipment assignment functions also check the separate organization verification/compliance and capability records.

**Required fix:** revoke direct authenticated INSERT/UPDATE/DELETE on this table and expose narrow partner-editable fields through a guarded RPC; reserve verification, visibility, onboarding and source-provenance transitions for audited admin/service functions. Add immutable field/transition triggers as defence in depth. Validate every public discovery/search consumer against organization verification, current compliance and capability—not only discovery-profile flags.

## 3. P1 — legacy partner profile has broad self-update
Table: `public.partners`
- Authenticated users can UPDATE their own row using `user_id=auth.uid()`.
- Columns include `status`, name and contact information.
- No status-transition guard was found; only an updated-at trigger was found.
- This is a legacy identity table and is not the canonical organization verification model, but its status may still be read by legacy dispatch, shipment or directory code.

**Required fix:** restrict client updates to approved contact/profile columns; move status and partner identity transitions to audited privileged functions. Trace every legacy consumer and remove reliance on this table for commercial eligibility.

## 4. Driver profile: stronger controls, but continue testing
Table: `public.krim_driver_profiles`
- Authenticated has SELECT/INSERT/UPDATE; RLS scopes users to their own profile and active driver membership for insert/update.
- BEFORE INSERT/UPDATE trigger `private.krim_guard_driver_profile_verification`:
  - forces new profiles to pending unless AAL2 platform admin;
  - prevents users changing verification status except valid invitation acceptance to pending;
  - prevents changing user identity or onboarding mode;
  - prevents unauthorized organization changes;
  - changes to licence number/expiry reopen accepted licence evidence and reset profile verification to pending;
  - changes to name/country reset verification to pending.
- The trigger does not force re-review for every editable contact field (e.g. phone/company name); those fields should remain non-authoritative for identity/dispatch decisions.
- Driver dispatchable-list and vehicle-binding functions separately require verified profile and accepted front/back licence documents. This is a positive defence in depth.
- Current production driver profile count is zero; no real driver data exists to test the workflow.

## 5. Canonical document and POD access
- `krim_document_records` SELECT is scoped by organization membership.
- `krim_document_access_grants` SELECT is scoped to the owning organization or explicit user; authenticated has SELECT only, no direct grant mutation privilege.
- `krim_shipment_documents` SELECT is scoped through the shipment's customer organization. Partner access to customer shipment documents is not granted by this policy; use an explicit document grant/partner assignment rule if a partner needs a document.
- `krim_pod_records` SELECT permits the customer organization to read only verified PODs and permits the linked partner organization to read its POD records. Validate that the partner organization ID is always bound to the exact assignment/leg (staging has stronger composite identity FKs than production; production migration reconciliation remains open).
- Driver evidence storage is private. Drivers can upload/read only under their own user/assignment path; customers can read only the evidence path referenced by a verified POD; AAL2 platform admins can preview. Driver verification storage reads are admin-only, while drivers can upload and clean up unregistered own uploads.
- Partner verification bucket reads are limited to own active organization or AAL2 platform admin; writes are constrained to the submitter's organization/user path.

## 6. P1 — legacy shipment and dispatch tables remain unsafe coexistence surfaces
Previously established legacy policies remain relevant:
- `shipment_dispatches`: authenticated partners can INSERT rows when `partner_id` belongs to their user, but the policy does not bind the supplied shipment/leg to an accepted assignment or canonical dispatch authorization. Trigger chain can update legacy shipment status, including delivered. Current rows: zero.
- `shipment_requests`: partner update policy is scoped to legacy `partner_id`, but broad row-level UPDATE allows status changes; transition validator permits delivered transitions without canonical POD. Customer INSERT policy permits `customer_id IS NULL`, creating ownerless requests. Current rows: eight.
- `notifications`: users can SELECT/UPDATE their own rows, which is appropriately user-scoped, but direct UPDATE is row-level rather than column-level; ensure users can only mark read/unread and cannot alter notification content, recipient or shipment linkage.
- These are legacy controls and must not be treated as equivalent to canonical shipment/assignment/POD protections.

**Required fix:** retire or revoke direct legacy dispatch/status writes after dependencies are mapped; replace with canonical RPCs. Require a non-null authenticated customer owner for customer shipment creation (or use a separate unauthenticated lead-capture path with explicit abuse controls). Restrict notification UPDATE to read-state fields only.

## 7. Snapshot counts
- Canonical shipments: 18
- Canonical partner assignments: 0
- Driver profiles: 0
- Partner discovery profiles: 0
- Legacy partner rows: 10
- Legacy shipment requests: 8
- Legacy dispatches: 0
- Document access grants: 0
- Document records: 0

Empty canonical tables reduce immediate exposure but do not make an unsafe write policy acceptable before onboarding.

## 8. Prioritized remediation
1. Remove direct authenticated writes to `krim_partner_discovery_profiles` and protect review-controlled fields through guarded RPCs.
2. Restrict `partners` self-update columns; eliminate legacy status as an authorization source.
3. Restrict `notifications` updates to read-state only.
4. Close legacy `shipment_dispatches` and `shipment_requests` direct status/dispatch mutation paths; preserve required audit/notification dependencies during migration.
5. Require authenticated customer ownership for canonical shipment creation; separately rate-limit and validate public lead capture.
6. Review every SECURITY DEFINER read/search function and public view for correct tenant filters and non-leaking result columns.
7. Add automated two-customer, two-partner, two-driver negative tests for direct table reads, RPCs, storage download/list, signed URL issuance, notification access, shipment IDs, POD paths and revoked membership.
8. Add positive tests for explicit accepted assignment, verified POD customer read, assigned partner read and AAL2 admin access.
9. Run tests using real authenticated JWTs against staging, not service_role or SQL editor owner context; verify both API and storage endpoints.
10. Keep activation NO-GO until tests pass and legacy write surfaces are retired or strictly constrained.

## Evidence limitations
This is a static production catalog/policy/grant/function inspection and row-count snapshot. It does not include API-level authenticated requests, guessed-ID testing, signed URL tests, RLS bypass attempts, storage downloads, or concurrent role changes. No claim of observed data leakage or exploitation is made. The partner discovery direct-write privilege is nevertheless a confirmed authorization gap because the table grants authenticated UPDATE and the RLS policy permits organization members to update their own row without protecting verification/visibility/onboarding fields.
