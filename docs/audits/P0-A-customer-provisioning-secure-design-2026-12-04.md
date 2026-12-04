# P0-A customer provisioning — secure implementation decision

Date: 2026-12-04  
Environment inspected: KRIM Logistics Staging (`qrpcivhdxobiaofppbkl`)  
Scope: source inspection and read-only database/security-advisor inspection only.

## Verified failure

The current customer signup and login paths both call:

`public.krim_provision_customer_organization(p_legal_name text)`

The function is `SECURITY DEFINER`, validates `auth.uid()`, takes a per-user advisory transaction lock, and creates the customer organization, owner membership, role assignment and audit event. However, the live staging ACL grants EXECUTE only to `postgres` and `service_role`; `authenticated` has no EXECUTE privilege. The browser's signed-in Supabase client therefore cannot invoke it.

The signup page calls this RPC immediately when signup returns a session. The login page calls it again for a customer account with no active membership. Both paths fail at the same permission boundary.

When email confirmation is required, signup does not provision an organization; the callback confirms the email and routes to login. Login then reaches the same blocked RPC.

## Security decision — do not grant the current function to all authenticated users as a quick fix

The staging Database Security Advisor currently reports 55 public SECURITY DEFINER functions executable by authenticated users. It also reports 31 RLS-enabled tables with no policies. These findings need individual review; the advisor output is not proof that every finding is exploitable. However, adding another broad authenticated SECURITY DEFINER entry point without a deliberate threat review would increase an already material attack surface.

The existing customer function is narrowly caller-bound through `auth.uid()`, but the safer implementation for this release is a server-mediated provisioning path with a service-only database primitive.

## Recommended architecture

1. The customer browser calls a dedicated authenticated Edge Function, `krim-provision-customer-workspace`, after a valid session exists.
2. The Edge Function independently validates the Bearer token using Supabase Auth `getUser()`. It must not trust a browser-supplied user ID, email, role, or account type.
3. Require a verified email before creating an active customer workspace. If email is not verified, return a clear pending-confirmation response without writing organization data.
4. Reject callers with active platform-admin/superadmin assignments. Do not grant platform privileges or use user-editable `user_metadata` for authorization.
5. Use the verified `auth.users.id` from `getUser()` to call a new service-role-only database function, `krim_provision_customer_organization_for_user(p_user_id uuid, p_legal_name text)`.
6. The database function must:
   - Be executable only by `service_role` (revoke from `PUBLIC`, `anon`, and `authenticated`).
   - Use an empty search path and schema-qualify every object.
   - Validate user ID and organization name.
   - Be transactionally idempotent with a per-user advisory lock.
   - Reuse only a single active customer/enterprise membership; reject ambiguous or conflicting active partner/driver membership rather than silently choosing.
   - Create only a customer organization, owner membership, organization-owner assignment and audit event for the supplied user.
   - Never accept role codes, organization type, verification state, partner status, or arbitrary table names from the caller.
7. Return only a minimal result (organization ID and state) to the Edge Function. The browser then re-queries membership through its own RLS-scoped client before routing.
8. Update both signup and login paths to call the Edge Function, not the service-only RPC. Keep the function idempotent so interrupted signup can safely retry.
9. Do not mark the account operationally active until membership and organization state have been re-read and verified.

## Consent and profile findings

- The live staging database has a `handle_new_customer()` trigger function, but read-only catalog inspection found no trigger attached to `auth.users` or the inspected customer profile/consent tables.
- The existing trigger function reads `terms_accepted` and `terms_version` from user-editable Auth metadata. Metadata is not an authorization source and should not be treated as sufficient proof of a separately scoped legal consent record.
- The current `krim_user_consent_events` CHECK constraint supports only `marketing_email`, `product_analytics`, `personalization`, and `terms_and_privacy`. The signup UI presents one combined Terms + Privacy checkbox. It does not capture separate data-processing consent.
- Do not attach the existing trigger or claim that separate Terms, Privacy, and data-processing consent are already recorded. Design the consent event schema and capture contract separately, including policy version, timestamp, source, user ID, and withdrawal path where applicable. Non-essential marketing consent must remain optional and separate from required terms acceptance.

## Required implementation and acceptance tests

- New unverified account: no active customer workspace is created before email confirmation.
- Verified customer account: first provisioning call creates exactly one customer organization, one active owner membership, one organization-owner assignment and one audit event.
- Retry same account: returns the same organization; creates no duplicates.
- Concurrent requests: exactly one organization is created.
- Forged user ID in request body: ignored; verified JWT subject is used.
- Forged `user_metadata.krim_account_type` or admin claims: cannot create admin access or bypass active backend role checks.
- Existing partner/driver membership: no accidental customer workspace creation; return a conflict/support outcome.
- Existing customer membership: idempotently returns the existing customer organization.
- Missing/expired JWT: 401; unverified email: pending-confirmation response; DB failure: fail closed.
- Browser re-reads membership with RLS after success and never trusts the returned organization ID alone as authorization.
- Security Advisor confirms the new database primitive is not executable by `anon` or `authenticated`.
- Browser tests cover both immediate-session and email-confirmation signup configurations.

## Release boundary

No code was deployed, no migration was applied, and no staging data was written during this audit. The Supabase CLI is not installed in the available execution environment, so a migration was deliberately not fabricated; create it with the Supabase CLI migration workflow in the repository environment before implementation. Do not merge/deploy until the migration, Edge Function, UI integration, advisor review and isolated staging tests are complete.
