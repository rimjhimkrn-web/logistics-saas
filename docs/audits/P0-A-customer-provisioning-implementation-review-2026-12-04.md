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

- Confirm the deployed staging Auth configuration and email-confirmation behaviour.
- Run migration on an isolated staging clone first; verify all referenced columns, constraints, triggers and role names match the live schema.
- Confirm PostgREST exposes the function schema to service_role and that the grant is effective.
- Type-check Edge Function with the repository's pinned Deno/Supabase versions.
- Test valid verified customer, unverified user, invalid/expired token, platform admin, active partner membership, one existing customer membership, duplicate memberships, concurrent requests and database failure.
- Verify a successful response is followed by an RLS-scoped browser membership re-read and correct MFA enrollment/challenge.
- Confirm failed provisioning never creates a partial organization/membership/role/audit record.

## Not done

No migration has been applied, no Edge Function deployed, no auth setting changed, no test account created, and no staging/production data written. This branch is implementation code only and must not be treated as a live fix until CI and isolated staging integration tests pass.
