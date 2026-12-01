# KRIM P0 — Driver onboarding, identity verification and dispatch eligibility audit

Date: 2026-12-01  
Environment inspected: Production Supabase, read-only  
Code branch reviewed: `fix/driver-staging-supabase-isolation-2026-12-01`

## Executive result

Driver identity and dispatch authorization have several strong server-side controls, but the end-to-end onboarding journey is not yet complete or internally consistent.

**Release decision: NO-GO for real driver onboarding/dispatch.** This is based on incomplete profile/document submission UX, no real driver/fleet records in the inspected snapshot, and two consistency gaps in verification/dispatch-readiness paths. No database, Auth, Storage, RPC, Edge Function, GPS, shipment, or user data was changed.

## 1. Current production data snapshot

| Record set | Count |
|---|---:|
| Active driver memberships | 1 |
| Driver profiles | 0 |
| Driver verification documents | 0 |
| Driver invitations | 0 |
| Vehicles | 0 |
| Vehicle documents | 0 |
| Driver–vehicle bindings | 0 |
| Driver assignments | 0 |

The snapshot proves no production driver/fleet/assignment journey is demonstrated by records. It does not prove there are no external test users or off-platform arrangements.

## 2. Signup and account provisioning path

### Observed browser flow

1. `auth/driver-signup.html` allows a person to create an Auth account. It stores name, phone, country, company and licence number in Auth user metadata and sets `krim_account_type=driver`.
2. Email confirmation returns through `auth/auth-callback.html`, which directs driver metadata accounts to `auth/driver-signin.html`.
3. Driver sign-in checks active `krim_organization_members` rows. If no active driver membership exists and the user metadata says driver, it calls `krim_provision_driver_organization()`.
4. That SECURITY DEFINER function creates an active `carrier` organization with `organization_type_code='driver_individual'`, then creates an active driver membership. It does not create a `krim_driver_profiles` row.
5. Sign-in then opens the Driver Workspace once an active driver membership and active organization are found.

### Confirmed onboarding gap

- The only database function found inserting `krim_driver_profiles` is `krim_accept_driver_invitation(text)`.
- That invitation-acceptance function creates the profile in `pending` state and links it to the eligible carrier organization.
- The public signup form collects licence and company details but, for the no-invitation self-provision path, those fields remain Auth metadata; they are not inserted into the driver profile by `krim_provision_driver_organization()`.
- The web Driver Profile & Compliance page is read-only. The mobile driver's Profile tab only displays profile data. Neither supplies a profile-creation/edit/document-submission workflow.
- The driver verification storage upload policy requires an existing driver profile and active driver membership. Thus a self-provisioned user without a carrier invitation has no visible driver profile/document submission path in the reviewed web/mobile clients.

This conflicts with `auth/driver-access.html`, which says access should be organization-provisioned and self-selecting Driver does not grant access, while the public signup/sign-in path does provision an individual driver organization and membership from editable signup metadata.

### Required product decision

Choose and implement one consistent route before launch:
- **Partner-led model (recommended for initial India activation):** make the public flow request/accept an invitation from a verified carrier; do not silently create an active commercial driver membership from a self-selected metadata flag. Preserve a clear account-request state until a carrier invitation is accepted.
- **Independent-driver model:** explicitly support individual drivers with a separate eligibility, identity, insurance, vehicle ownership and carrier/market authorization pathway. Do not represent the current `driver_individual` organization as a verified commercial carrier.

Do not simply add an automatic verified profile to `krim_provision_driver_organization()`; profile and evidence must remain pending and dispatch eligibility must remain blocked until independent review.

## 3. Partner invitation path — strong controls observed

`krim_create_driver_invitation(bigint,text)`:
- Requires authenticated caller and `partner.manage` permission for the target organization.
- Requires active, verified, compliant registered-business carrier organization and active verified transport capability.
- Limits invitations to 10 per inviter per organization per hour.
- Rejects an email already linked to an active driver in that organization.
- Generates 32 random bytes, stores only SHA-256 token hash, revokes older unused invite for same email/org, and expires the invitation after seven days.
- Writes an audit event.

`krim_accept_driver_invitation(text)`:
- Requires authenticated, email-confirmed user.
- Validates token format/hash, one-time use, expiry and revocation.
- Requires the authenticated email to exactly match the invited email.
- Rechecks carrier identity, lifecycle, compliance and transport capability.
- Creates active driver membership and a pending driver profile, or moves an existing eligible profile to the invited organization and resets it to pending.
- Writes an invitation-accepted audit event.

This is the stronger and better-aligned commercial driver onboarding path. The partner invitations page has local-only staging preview behavior; staging does not create real invitation tokens or send emails.

## 4. Driver profile and evidence controls

Positive controls observed:
- Driver profile RLS scopes SELECT to the user's own profile; INSERT requires matching `auth.uid()` and active driver membership in the same organization.
- Profile trigger forces new profiles to pending; prevents non-admin identity, organization, onboarding-mode and verification-status changes except the valid invitation-acceptance path.
- A driver changing licence number or expiry reopens accepted front/back licence evidence, resets profile verification to pending and writes an audit event.
- Driver verification document INSERT is own-user only, pending-only, reviewer fields must be null, storage path must be under the user's profile folder, the uploaded private object must be owned by the user, and the profile must belong to the same user/org and be pending or rejected.
- Driver verification bucket is private. Upload policy requires the existing profile and active driver membership; administrator reads require AAL2 and `admin.platform`.
- `krim_admin_review_driver_document` requires AAL2, platform-admin permission, pending document, reviewer different from submitter, correct user/profile storage path and storage-object ownership. Rejection requires a reason.
- `krim_admin_review_driver_verification` separately requires AAL2 platform admin, independent reviewer, future licence expiry, active driver membership, accepted front/back licence and identity evidence, and a verified/compliant registered carrier.

No evidence was uploaded, viewed, or reviewed in this audit.

## 5. Verification consistency gaps

### P1 — document-review auto-verification omits freshness checks

After accepting a document, `krim_admin_review_driver_document` can automatically set the profile to verified when it sees:
- licence number and future licence expiry;
- accepted front/back licence and identity documents;
- active registered-business organization with verified identity, active lifecycle and compliant status;
- active verified transport capability;
- active driver membership.

However, this auto-verification branch does not check capability `effective_from` / `effective_until` and does not call `private.krim_partner_compliance_is_current()`. The separate profile-review RPC does check capability effective dates. This creates two different definitions of driver verification freshness.

Downstream fleet binding and dispatch-readiness paths add stronger current capability/compliance checks, so this is not evidence of a demonstrated dispatch bypass. It is a status-integrity and reviewer-workflow inconsistency. Consolidate both review routes onto one canonical verification predicate.

### P1 — dispatchable-driver list is weaker than vehicle binding

`krim_list_dispatchable_drivers(bigint)` requires a verified profile, licence number and accepted front/back licence evidence, but does not require accepted identity-document evidence. `krim_vehicle_driver_bind()` does require accepted front/back licence and identity evidence, plus current partner compliance/capability and a verified active vehicle with approved, current required vehicle documents.

Result: the dispatchable-driver list may show a driver who cannot actually be bound to a vehicle. Align the list predicate with the binding predicate and use one canonical driver-eligibility helper.

## 6. Driver assignment acceptance — strong primary checks, retry inconsistency

`krim_driver_accept_assignment(uuid)` binds the assignment to `auth.uid()`, requires active driver membership, verified driver profile, current licence expiry, accepted front/back licence and identity evidence, active verified vehicle binding, required approved/unexpired vehicle documents, shipment payload fit, exact partner assignment/shipment/leg/organization linkage, assigned ROAD leg, current partner compliance, verified capability and approved service-area coverage.

**P1 retry gap:** the function's already-accepted idempotent branch returns after checking driver/profile/vehicle/document readiness and accepted metadata, but before rechecking the partner assignment, shipment, exact leg, route coverage and current partner compliance/service-area predicate. A retry can therefore return an old accepted assignment as successful even if the commercial/leg linkage has since become stale. It does not create a new assignment, but can mislead the driver client and weaken currentness semantics. Move exact identity/currentness checks before the idempotent return.

## 7. Vehicle registration and binding controls

- Vehicle registration requires authenticated active owner/manager membership in an active organization.
- Vehicle documents are registered through a SECURITY DEFINER function that verifies organization ownership, private object existence, uploader ownership, MIME/size consistency, document metadata and issue/expiry ordering.
- Vehicle tables deny direct anon/authenticated API writes; guarded functions mediate operations.
- Driver–vehicle binding requires partner dispatch permission, active verified/compliant registered-business carrier, current verified transport capability, verified active partner-owned vehicle, positive recognized payload unit, mandatory approved/unexpired vehicle documents, verified driver profile, active driver membership, accepted front/back licence and identity evidence, and no conflicting active vehicle/driver binding.
- Driver assignment acceptance rechecks vehicle and document state and payload fit.

These controls are strong static positives. There are no production vehicle/document/binding records in the snapshot, so real behavior remains untested.

## 8. Priority remediation plan

1. Resolve the partner-led versus independent-driver onboarding product decision.
2. Align public access/signup copy with actual account-provisioning behavior; avoid presenting an unlinked self-provisioned account as commercially dispatchable.
3. Build a complete authenticated driver profile and private document submission flow, or remove the unsupported self-registration promise. Profile and documents must start pending.
4. Consolidate profile/document approval onto one canonical helper that checks current carrier compliance, capability effective dates, licence validity, document completeness, reviewer separation and audit provenance.
5. Align dispatchable-driver list with the full driver-vehicle binding predicate, including identity evidence.
6. Revalidate exact partner assignment, shipment, leg and current eligibility before idempotent driver acceptance returns.
7. Run synthetic authenticated staging tests for invited email match, expired/revoked/reused invitation, wrong carrier, stale compliance/capability, missing/expired licence, missing identity document, cross-organization profile access, reviewer self-approval, vehicle mismatch, payload overflow, stale assignment retry and cross-partner IDOR.
8. Complete a real staging browser diagnostic and backend project-selection check before authenticated tests. Do not use production identities for test journeys.

## 9. Scope limitations

- Read-only production SQL/catalog/RLS/function inspection and static source review only.
- No Auth user creation, invitation creation/acceptance, document upload, signed URL, RPC invocation, JWT impersonation, storage access probe, driver assignment, vehicle binding, trip event or POD action.
- No concurrent or negative live-runtime tests.
- The one active driver membership is not proof of a verified driver profile or operational driver.
- Static function definitions do not replace staging integration tests or independent security review.

## Final status

**Driver onboarding/verification/dispatch: NO-GO for operational launch.** The invitation and verification authorization foundations are promising, but the self-signup/profile path is incomplete, and verification/dispatch-readiness predicates need alignment. Keep real driver workflows disabled until the above gates pass.


## 10. Vehicle evidence verification and expiry lifecycle — additional read-only review

### Positive controls

- `krim_vehicle_register` requires an authenticated active owner/manager membership in the active organization. Table constraints enforce valid country code, registration/category/type lengths, positive payload capacity when supplied, allowed ownership/status values and manufacture-year bounds.
- `krim_vehicle_document_register` checks the vehicle belongs to an active organization, uploader is an active owner/manager, storage path binds organization + uploader + vehicle, MIME type is PDF/JPEG/PNG, size is 1–10 MiB, private storage object exists and is owned by uploader, and registered MIME/size match object metadata.
- Vehicle tables deny direct anon/authenticated table writes. Guarded functions mediate registration, document review and binding.
- `krim_vehicle_review_document` requires AAL2 platform-admin permission, reviewer different from submitter, a valid decision/reason, non-final document state, unexpired evidence, exact private storage path, original uploader ownership, and object metadata consistency. It writes an audit event.
- `krim_vehicle_finalize_verification` requires AAL2 platform admin, reviewer different from vehicle registrant, at least one required document rule for the vehicle's country/category, every mandatory document approved and not expired, and no evidence submitted by the reviewer. It marks the vehicle verified/active and writes an audit event.
- `krim_vehicle_driver_bind` rechecks active verified/compliant registered carrier, current verified transport capability, verified active vehicle, payload and unit, mandatory approved/unexpired vehicle documents, verified driver profile, active driver membership, accepted front/back licence and identity evidence, and conflicting active bindings.
- The active `krim-vehicle-evidence-expiry` cron job runs every five minutes and calls private `krim_internal_refresh_vehicle_expiry()`. That system-only function marks expired approved documents as expired and suspends verified vehicles when a required document is no longer valid. The last 10 inspected cron executions all succeeded, including the 11:05 UTC run on 1 Dec 2026.

### Limitations

- No real vehicle or vehicle-document records existed in the production snapshot; therefore upload, independent review, finalization, expiry suspension and driver binding have not been exercised end-to-end.
- The expiry job's last 10 successful runs establish recent scheduler health only; they do not prove every future execution or alerting/incident response.
- Vehicle registration may create a pending vehicle before the organization is commercially eligible. This is acceptable only if every later verification/binding/dispatch consumer continues to enforce partner eligibility; current driver binding and dispatch-readiness paths do so.

## 11. Branch-preview detection correction

Static review of the partner-side driver/fleet pages found three staging-preview checks that recognized only the apex hostname `krim-staging.pages.dev`, not Cloudflare branch preview subdomains such as `fix-driver-staging-supabase.krim-staging.pages.dev`:
- `public/partner/driver-invitations.html`
- `app/partner/driver-vehicle-assignment.html`
- `app/partner/vehicle-registry.html`

On a branch preview these pages would miss their local-only preview path. Depending on the page, they could instead attempt authenticated Supabase reads against the Staging project or redirect to sign-in. They were updated to recognize both the apex and `*.krim-staging.pages.dev` subdomains, keeping sample invitation, binding and vehicle form operations local to the browser.

The initial new contract assertion was too strict and failed; it was corrected to check the exact suffix expression. The corrected contract run on the next commit must pass before the hostname fix is considered verified. This fix does not create real invitations, vehicles, bindings, uploads or database changes.


## 12. P0 — Production driver trip events skip current dispatch authorization for single-leg shipments

A deeper production-versus-staging function-definition comparison found a more serious release blocker.

### Production definition

Production `public.krim_driver_record_trip_event(uuid,text,text)` definition hash:

`05f98f8165c77a6e2dfa6c5db2d5631e`

The function calls `private.krim_leg_dispatch_authorization_is_current(...)` for pickup and in-transit events **only when an active multi-leg plan exists**. For a single-leg shipment, the function does not call the current exact-leg dispatch authorization predicate. It checks that:
- the authenticated driver owns the driver assignment and still has active driver membership;
- the linked partner assignment matches shipment, leg and organization and remains accepted/active;
- shipment and leg exist and are not terminal;
- pickup follows driver acceptance and shipment/leg status is compatible;
- in-transit follows pickup and shipment/leg status is compatible.

It does not recheck current partner compliance, current route capability/service-area, exact physical capacity reservation/binding, current dispatch authorization, or warehouse handover/custody for the single-leg pickup/transit path. Those may have been checked earlier at driver acceptance or dispatch, but they can become stale before the next event. The production RPC is SECURITY DEFINER, authenticated-executable and anon-denied.

### Staging definition

Staging `public.krim_driver_record_trip_event(uuid,text,text)` definition hash:

`46266b5fd91f130e69273908b8106827`

Staging requires ROAD transport and `private.krim_leg_dispatch_authorization_is_current(...)` for **every** pickup and in-transit event, regardless of whether the shipment is single-leg or multi-leg. The predicate is evaluated before event insertion/status transition.

Staging ledger includes the logical migration `phase00_require_dispatch_authorization_for_all_driver_trip_events` (version `20261126183316`), but exact source SQL lineage has not yet been recovered. The live staging function definition is direct evidence of the stricter behavior; the ledger row alone is not proof of the original migration body.

### Risk and disposition

This is a **P0 release blocker** for production driver pickup/transit. It creates environment drift in a security-critical lifecycle check. A previously accepted driver assignment can progress on a single-leg shipment without fresh canonical dispatch authorization and eligibility checks. There is no evidence that this path has been exploited; production had zero driver assignments at the inspected snapshot. The finding is based on static live function definitions, not a runtime exploit test.

**Required remediation:** reconcile and recover the exact staging source; review the predicate's single-leg semantics; then prepare a new, explicitly reviewed production migration if source recovery remains unavailable. Do not copy staging function blindly or apply it from this audit. Before release, test:
- single-leg pickup and in-transit with current authorization (allow);
- missing/revoked authorization (deny);
- partner organization suspended or compliance expired after driver acceptance (deny or route to a controlled safe-stop/incident workflow);
- capability/service-area expired;
- capacity binding/reservation absent, mismatched, expired or revoked;
- warehouse handover missing;
- cross-partner, cross-shipment and cross-leg IDs;
- multi-leg custody and subsequent-leg dispatch;
- repeated idempotent pickup/transit requests after eligibility changes.

Exception reporting should remain available for safety and incident escalation even when dispatch authorization is no longer current; do not block a driver from reporting a hazard or requesting help.

No production or staging function was modified or invoked in this comparison.


### 12.1 Helper-definition comparison confirms the staging single-leg support

The helper itself is also materially different:

- Production `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)` hash: `c7db4ab595ecb0f1100a7b94a8892617`.
- Staging hash: `924e95457628c02929718e44ba370c9d`.

Production helper joins an active route plan with `total_legs > 1` and an exact route-plan item. It has no single-leg fallback. It also does not include the staging helper's ROAD driver/vehicle binding and evidence predicate.

Staging helper supports either:
1. an exact active multi-leg route-plan item; or
2. a single-leg shipment with no active plan, exactly one non-cancelled leg, sequence 1, no plan-item ID, and origin/destination/transport mode matching the parent shipment.

For ROAD legs, staging additionally requires a matching accepted driver assignment, active driver membership, verified driver profile, future licence expiry, accepted front/back licence and identity documents, verified active vehicle, active driver–vehicle binding, and all required vehicle documents approved and current. Both helper versions check exact dispatch authorization, exact capacity binding/reservation, current partner compliance/capability, warehouse handover, and custody semantics where applicable.

This means the production gap is not just a missing conditional call in the trip-event RPC: the production predicate itself is a multi-leg-only implementation, while staging has a newer single-leg-capable and driver/vehicle-aware implementation. A safe production remediation must reconcile both the helper and its callers as one reviewed unit. Applying only the staging trip-event function against the production helper would block legitimate single-leg trips because the production helper cannot recognize the single-leg identity contract.

The helper comparison is read-only; no functions or grants were changed.
