# P0-A customer authentication — controlled staging test plan

Date: 2026-12-04  
Target: KRIM Logistics Staging only (`qrpcivhdxobiaofppbkl`)  
Related work: PRs #291 and #293  
Status: preparation only — no migration, deployment, test account, or data write performed.

## Release prerequisites

1. Verify the committed canonical provisioning migration `20261204150057_secure_customer_workspace_provisioning.sql`, generated with Supabase CLI 3.4.0 in GitHub Actions run `47360049248`. Its filename and security markers were revalidated in run `47361332128`. Review the SQL against the current staging schema and trigger behavior before any application.
2. Review the generated migration against the current staging schema and trigger behavior. Preserve service-role-only execution and empty search_path.
3. Deploy `krim-auth-workspace-route` and `krim-provision-customer-workspace` to staging with JWT verification enabled. Both functions independently validate the caller; do not expose service-role credentials.
4. Verify the staging Auth settings: email confirmation mode, Site URL, and redirect allow-list. The callback URL must work on the staging host and GitHub Pages host as applicable.
5. Consent source checks now exist in the immediate-session signup, post-confirmation consent page, login recovery, and privileged provisioning Edge Function. The Edge Function independently requires a granted `terms_and_privacy` event for policy version `2026-11-15`; missing consent returns 403 and lookup errors return 503. Signup no longer stores consent flags in mutable Auth metadata. Still validate these paths with real staging Auth/RLS/browser integration tests; the combined Terms + Privacy event is not separate consent for each document and the legal pages remain subject to review.
6. Keep production untouched. Use isolated test identities and non-real business details only.

## 22 test cases and expected outcomes

| ID | Scenario | Expected result |
|---|---|---|
| A01 | New customer signup with email confirmation enabled | Auth account created; no workspace claimed before confirmation; clear email instruction shown. |
| A02 | Open valid confirmation link | PKCE/code exchange succeeds; callback routes to customer sign-in. |
| A03 | Sign in after confirmed email, no membership | Workspace function validates bearer token and provisions exactly one customer org, owner membership, role assignment and audit evidence. |
| A04 | Immediate-session signup, if confirmation is disabled in isolated test config | Workspace provisioning succeeds, then user is routed through authenticator enrollment. |
| A05 | Repeat provisioning call for same verified user | Same active customer organization returned; no duplicate organization or membership. |
| A06 | Two concurrent provisioning requests for same user | Per-user transaction lock results in one customer organization only. |
| A07 | Unconfirmed user invokes provisioning | HTTP 403; no organization, membership, role assignment or audit write. |
| A08 | Missing, malformed, expired or revoked bearer token | HTTP 401; no writes. |
| A09 | Browser sends forged user_id, role, organization_type or account_type fields | Fields ignored; only verified JWT subject is used. |
| A10 | Active platform admin/superadmin invokes customer provisioning | HTTP 403; no customer workspace created. |
| A11 | User has an active partner/driver/other non-customer membership and invokes provisioning | Conflict/rejection; no second workspace created. |
| A12 | User has more than one active customer/enterprise membership | Conflict/rejection; no arbitrary workspace selected. |
| A13 | Ordinary user calls workspace-route resolver | HTTP 200, `is_platform_admin=false`. |
| A14 | User metadata claims platform admin but no active platform role exists | Resolver returns false; login rejects privileged metadata routing; no admin access. |
| A15 | Active platform admin/superadmin role exists | Resolver returns true; login requires verified authenticator and AAL2; protected admin endpoint independently enforces AAL2. |
| A16 | Revoked/inactive platform role | Resolver returns false. |
| A17 | Role lookup or required server configuration fails | Fail closed with non-200 response; never silently route as an ordinary customer. |
| A18 | After provisioning, browser re-reads membership through RLS | Exactly the expected active membership is visible to that authenticated user; no service-role data is exposed. |
| A19 | Customer signs out and signs in again | Existing workspace is reused; correct customer route opens only after membership and MFA checks. |
| A20 | Customer attempts direct access to another workspace URL | Backend/RLS authorization denies unauthorized data/actions; route hiding alone is not considered security. |
| A21 | Confirmed user invokes customer provisioning Edge Function directly without a current accepted Terms + Privacy event | HTTP 403 `CURRENT_TERMS_AND_PRIVACY_ACCEPTANCE_REQUIRED`; no organization, membership, role assignment or provisioning audit write. |
| A22 | Existing active customer workspace has a non-owner membership role or lacks the active `organization_owner` role assignment | Provisioning returns HTTP 409 `ACCOUNT_WORKSPACE_CONFLICT`; it does not silently reuse or repair inconsistent access. |

## Evidence to capture for each successful case

- Test case ID and UTC timestamp.
- Synthetic Auth user ID (never password or access token).
- HTTP status and sanitized response body.
- Organization ID, membership role/status, role assignment active state.
- Audit event identifiers and event types.
- Browser route reached and MFA assurance level.
- Before/after row counts for the relevant staging tables.
- Confirmation that no production project was accessed.

## Stop conditions

Stop the test and do not proceed if:
- Any request creates a workspace for an unverified user.
- Any browser-supplied identity/role field influences the provisioned user or role.
- Duplicate organizations/memberships are created on retry or concurrency.
- A non-customer membership is overwritten or silently converted.
- A platform role is incorrectly routed to a customer workspace or reaches admin without AAL2.
- RLS does not expose the new membership to its owner.
- Consent is represented as captured when no durable consent event exists.
- Any test points at the production project.

## Current evidence status

- Deno type-check for both Edge Functions, including the latest customer-provisioning CORS change: passed in GitHub Actions run `47361332128`.
- Canonical migration filename/security-marker validation and artifact upload: passed in run `47361332128`.
- Staging schema/catalog compatibility checks: passed for referenced columns, generated IDs, allowed values, owner role and audit source.
- Migration execution: not run; the canonical CLI-generated file is committed to the draft PR branch but remains unapplied.
- Edge Function deployment: not run.
- Auth dashboard settings: not verified.
- End-to-end tests: not run.
- Durable consent event from signup: browser records it under the authenticated user's own RLS scope; the provisioning Edge Function now independently requires a current event at its privileged boundary. Browser/RLS integration remains untested.
- Staging and production data: unchanged by this test-plan preparation.


## Consent evidence implementation — source review update

The customer signup/login branch now:
- Writes the combined `terms_and_privacy` event from the authenticated signup session using the existing own-user RLS INSERT policy.
- For email-confirmation signup, routes a customer without the required current consent event to `auth/customer-consent.html` after sign-in. The page requires a fresh affirmative checkbox action and records the event using the authenticated user's own RLS scope.
- Uses policy version `2026-11-15`, matching the visible update date on the current Terms and Privacy pages.
- Checks for the current granted event before customer workspace provisioning and fails closed if the lookup or insert fails.
- Does not rely on mutable Auth user metadata as consent evidence.

The event is deliberately a combined Terms-and-Privacy acceptance because the current UI presents one combined checkbox and the existing consent-event CHECK constraint permits `terms_and_privacy`. This does not create separate legal consent records for Terms and Privacy. The event's database timestamp is generated by the table default. It is an authenticated user action recorded under the own-user RLS policy, not a cryptographic proof of what text the user saw.

### Updated consent tests

| ID | Scenario | Expected result |
|---|---|---|
| C01 | Immediate-session customer signup with checked consent | One current-version granted `terms_and_privacy` event is recorded before workspace provisioning. |
| C02 | Email-confirmation signup | No consent is claimed from mutable signup metadata; after confirmed sign-in, the consent page is required before provisioning. |
| C03 | Customer declines or leaves checkbox unchecked | No consent event and no customer workspace provisioning. |
| C04 | Consent insert is denied or fails | Login/signup fails closed; no customer workspace is provisioned. |
| C05 | Existing current-version granted event | Consent page is skipped; customer provisioning may continue. |
| C06 | Old-version or revoked consent only | Current-version consent is requested again. |
| C07 | User attempts to write consent for another user | Own-user RLS policy denies the insert. |

### Remaining consent limitations

- This records one combined Terms-and-Privacy event; separate consent types are not represented.
- The policy version is tied to the currently visible page update date, but the legal documents still carry a draft/review caveat. Legal review and a controlled policy-versioning process remain required before paid/live operations.
- Browser-level tests against staging RLS and actual email confirmation are still pending. Source parsing is not an integration test.


## Mandatory legal publication gate

The current `terms.html` explicitly labels itself a structured business-terms draft for operational review, and `privacy.html` says its live data flows, processors, retention periods, privacy contact and cross-border transfers still require verification. Therefore:
- The new consent page and consent-event implementation are staging/source preparation only.
- Do not present the current documents as final contractual terms or a completed privacy-compliance programme.
- Do not enable public customer registration, paid bookings, or live onboarding based solely on this technical consent implementation.
- Before a production release, obtain legal review, finalize the legal operator/contracting-party language and applicable jurisdiction, verify actual data processors and cross-border transfers, publish controlled final document versions, and align the stored policy version with those approved documents.
- Re-run consent tests against the final version and preserve evidence of the exact policy version accepted.

This is a release blocker, not merely a documentation suggestion.


## Existing workspace consistency hardening — source update

The provisioning SQL now validates the complete owner-access invariant before reusing an existing customer/enterprise workspace:
- The active membership must have membership role `owner`.
- The same user and organization must have an active `organization_owner` role assignment.
- If either invariant is missing, provisioning raises a fail-closed authorization error rather than returning the organization ID or silently repairing permissions.
- The owner role configuration is checked before both the reuse and new-provisioning paths.

This is a source-only change in the draft PR. The updated migration source has not been regenerated by Supabase CLI after this edit. Its filename/security invariants and the Edge Function's conflict mapping are covered by CI; it has not been applied or exercised against staging data. A22 is pending staging execution.
