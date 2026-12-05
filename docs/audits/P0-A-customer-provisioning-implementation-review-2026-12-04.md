# Customer workspace provisioning — implementation review

Date: 2026-12-04  
Base: `staging/owner-admin-url-fix`

## Changes in this branch

1. Adds migration `20261204120000_secure_customer_workspace_provisioning.sql`.
   - Adds `public.krim_provision_customer_organization_for_user(uuid,text)`.
   - Uses an empty search path and schema-qualified objects.
   - Takes a per-user advisory transaction lock.
   - Reuses one active customer/enterprise organization, rejects multiple active customer workspaces, and rejects an active non-customer organization.
   - Creates organization, owner membership, organization-owner role assignment and audit event atomically.
   - Revokes execution from PUBLIC, anon and authenticated; grants only service_role.
2. Adds Edge Function `krim-provision-customer-workspace`.
   - Validates the bearer token independently with Auth `getUser()`.
   - Requires confirmed email.
   - Uses the verified Auth user ID, never a browser-supplied user ID.
   - Rejects active platform-admin/superadmin accounts using database role assignments.
   - Calls the service-only database primitive with the verified subject.
   - Returns only the resulting organization ID and provisioning state.
3. Updates `auth/signup.html` to use the Edge Function for immediate-session signup.
4. Updates `auth/login.html` to use the Edge Function for customer account recovery when no membership exists. Partner and driver flows are not changed.

## Important flow detail

When Supabase requires email confirmation, signup returns without a session and does not call provisioning. The confirmation callback routes the user to login; login then invokes this same Edge Function after successful authentication. If signup returns an immediate session but the email is not confirmed, the Edge Function refuses provisioning; the user can complete confirmation and retry through login.

## Review items before deployment

- The migration file in this draft was added directly through the GitHub contents API because the Supabase CLI is not available in this execution environment. Its timestamp/name is provisional: recreate it with `supabase migration new secure_customer_workspace_provisioning` in a proper local Supabase CLI environment, then move the reviewed SQL into the generated file and remove this provisional file before merging.
- The current login flow calls `krim-auth-workspace-route` before membership lookup. That function is not yet deployed in staging; the customer sign-in journey therefore also depends on the separate routing implementation in PR #291 being reviewed, deployed and verified.
- Confirm the deployed staging Auth configuration and email-confirmation behaviour.
- Run migration on an isolated staging clone first; verify all referenced columns, constraints, triggers and role names match the live schema.
- Confirm PostgREST exposes the function schema to service_role and that the grant is effective.
- Type-check Edge Function with the repository's pinned Deno/Supabase versions. This environment has Node/npm but no Deno or Supabase CLI, so no local Deno type-check or CLI-generated migration has been performed.
- Test valid verified customer, unverified user, invalid/expired token, platform admin, active partner membership, one existing customer membership, duplicate memberships, concurrent requests and database failure.
- Verify a successful response is followed by an RLS-scoped browser membership re-read and correct MFA enrollment/challenge.
- Confirm failed provisioning never creates a partial organization/membership/role/audit record.

## Not done

No migration has been applied, no Edge Function deployed, no auth setting changed, no test account created, and no staging/production data written. This branch is implementation code only and must not be treated as a live fix until CI and isolated staging integration tests pass.


## Additional read-only staging schema verification — 2026-12-04

Project: `qrpcivhdxobiaofppbkl` (KRIM Logistics Staging).

Read-only catalog checks confirmed:
- All referenced organization, membership, role-assignment and audit columns exist with compatible data types.
- The four primary IDs used by the inserts are identity-generated.
- `organization_type` permits `customer`; membership `role` permits `owner`; organization and membership `status` permit `active`.
- `krim_security_roles` contains the `organization_owner` role (role ID 3 in the current staging catalog).
- The audit source constraint permits `customer_onboarding`.
- The migration's target audit columns and role assignment columns exist.
- Existing organization-creation and membership-insertion triggers write their own generic audit events. The migration's explicit `customer.organization.provisioned` event is additional and preserves the verified user as `actor_user_id`; trigger-generated events use `auth.uid()`, which is not populated by the service-role-only invocation.

A count query found no active customer/enterprise owner memberships in staging at the time of inspection, so there were no existing owner assignments to use as a recovery test fixture.

These are catalog/data-count observations only. They do not prove the migration executes successfully or that the Edge Function works end to end. No test users or rows were created.

## Current verification status

- GitHub Actions Deno type-check for both customer-auth Edge Functions: passed (workflow run 47319033478).
- Live staging schema/catalog compatibility checks: passed for the columns, identity generation, role code and allowed values listed above.
- Migration application: not run.
- Edge Function deployment: not run.
- Signup, email confirmation, login, MFA and RLS integration tests: not run.
- Staging and production data: unchanged.


## Customer consent recording — source implementation update

The signup and login flow now records a durable combined `terms_and_privacy` event in `public.krim_user_consent_events`:
- Immediate-session signup inserts the event only after Supabase has returned the authenticated user session and after the required checkbox was checked.
- Email-confirmation signup does not treat `raw_user_meta_data.terms_accepted` as proof. After confirmation and sign-in, a dedicated consent page asks the user to review the Terms and Privacy Notice and affirmatively accept before workspace provisioning.
- The browser inserts only for the signed-in user's own `user_id`; the existing RLS INSERT policy enforces `user_id = auth.uid()`.
- The database supplies `created_at`; the required current policy version is `2026-11-15`.
- Login checks for a current granted event before invoking customer workspace provisioning and fails closed on lookup errors or missing consent.

Read-only staging inspection confirmed the consent table has `id`, `user_id`, `consent_type`, `granted`, `policy_version`, and database-defaulted `created_at`; its CHECK permits `terms_and_privacy`; and the authenticated INSERT policy is scoped to `auth.uid()`.

The event is intentionally combined because the current form has one combined Terms-and-Privacy checkbox and the existing constraint permits one combined event. This is not separate consent for distinct purposes and does not establish legal sufficiency. The published legal pages currently describe themselves as drafts requiring legal review. No consent flow has yet been browser-tested against staging.

The old `handle_new_customer()` function defined in migration `20261111190000` reads consent flags from mutable Auth user metadata. Read-only staging inspection found no attached trigger for it. The new browser flow does not rely on that function or metadata. Do not attach that old trigger without redesigning its consent behavior.
