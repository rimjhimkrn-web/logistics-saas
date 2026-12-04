# P0-A customer authentication and organization provisioning — verified contract

**Status:** investigation evidence only; no runtime code, database, deployment, or account changes.

## Scope inspected

- `auth/signup.html`
- `auth/login.html`
- `auth/auth-callback.html`
- `config.js`
- `supabase/migrations/20261115111500_harden_customer_and_partner_organization_provisioning.sql`
- `supabase/migrations/20261111190000_record_customer_signup_terms_consent.sql`
- `supabase/migrations/20261019020919_restrict_privileged_krim_rpc_to_authenticated.sql`

## Confirmed findings

1. **Signup has two different completion paths.** `auth/signup.html` calls Supabase `auth.signUp`. If email confirmation is required, it displays a success message and exits before creating the customer organization. If an immediate session is returned, it directly calls `krim_provision_customer_organization(p_legal_name)` from the browser. This means the path depends on the project's email-confirmation setting.
2. **The email callback does not provision the customer workspace.** `auth/auth-callback.html` exchanges the confirmation code, reads `user_metadata.krim_account_type`, and redirects customer users to `auth/login.html?role=customer`. It does not call a trusted provisioning service.
3. **Login depends on a missing route function in this branch.** `auth/login.html` invokes `krim-auth-workspace-route` before membership lookup. The corresponding `supabase/functions/krim-auth-workspace-route/index.ts` file is absent from the inspected staging branch. A failed invoke is treated as a hard sign-in failure.
4. **The fallback provisioning path is inconsistent with the intended security boundary.** When a customer has no active membership, login calls `krim_provision_customer_organization` directly from the browser. This must only remain if the deployed database ACL explicitly grants authenticated execution and the function's own `auth.uid()`, organization, and idempotency checks are verified. Do not solve a privilege error by granting the routine to `anon` or by exposing the service-role key.
5. **The existing provisioning routine is designed around caller identity.** The inspected SQL function derives `v_user_id := auth.uid()`, serializes per-user provisioning with an advisory transaction lock, reuses an existing active customer/enterprise organization, otherwise creates the organization, owner membership, role assignment, and audit event. A service-role-only Edge Function cannot simply call this routine with a service-role client and expect `auth.uid()` to identify the browser user.
6. **The consent/profile trigger function exists, but no trigger is attached in the live staging database.** The database contains `public.handle_new_customer()` and its body records one combined `terms_and_privacy` event when metadata `terms_accepted=true`; however, a read-only inspection of `pg_trigger` found no non-internal trigger on `auth.users` or the customer profile/consent tables. Therefore, do not assume this function runs on signup. If attached in a future release, it still does not create distinct `terms`, `privacy`, and `data_processing` consent events. Its policy-version fallback is `2026-11-11`.
7. **The inspected historical ACL migration is not proof of current ACL state.** It grants authenticated execution for `krim_provision_customer_organization(text)` and revokes anon/public, but live/staging database privileges may have changed in later migrations or manual operations. Re-read the current staging function privileges before modifying the frontend or writing an ACL migration.

## Safe implementation contract

- Keep all privileged secrets server-side. Never grant browser users service-role credentials or expose the service-role key.
- Resolve the signed-in caller from the verified bearer token, not from caller-supplied user IDs or metadata.
- Prefer a narrowly scoped authenticated provisioning RPC that uses `auth.uid()`, or a reviewed server-side design that securely preserves caller identity. Do not call the existing `auth.uid()`-dependent routine using a service-role client and assume it will work.
- Make provisioning idempotent and reject ambiguous active memberships. Re-fetch memberships after provisioning and route only from authoritative active membership plus organization status.
- Preserve the platform-admin separation and MFA/AAL2 checks in the existing login flow.
- Record the legally reviewed consent categories separately, with policy version, timestamp, actor/user, source, and evidence. Do not invent consent categories or retroactively claim consent.
- Confirmation callback should direct the user through the same verified post-confirmation flow; it must not trust `user_metadata` as authorization.
- Add staging tests for: email-confirmed signup; immediate-session signup if enabled; first login/no membership; repeated login/idempotent retry; one active membership; multiple active memberships; revoked/inactive membership; wrong requested workspace; unauthorized caller; and MFA enrollment/challenge.
- Add an explicit failure/recovery message so users are not instructed to register again after an auth account already exists.

## Blocking evidence still required before implementation

1. Current staging ACLs for `krim_provision_customer_organization(text)` and `krim-auth-workspace-route` deployment/configuration.
2. Current trigger attachment and full schema/constraints for `customer_profiles`, `krim_user_consent_events`, `krim_organization_members`, `krim_organizations`, `krim_user_role_assignments`, and `krim_audit_events`.
3. Current staging auth email-confirmation configuration and redirect allow-list.
4. Exact platform-admin resolution contract expected by the missing route Edge Function.

## Acceptance criteria

- New customer can register and confirm email once, without duplicate accounts.
- First post-confirmation sign-in provisions exactly one eligible customer organization and owner membership, or returns a safe actionable pending state.
- Repeated sign-in/provisioning does not create duplicate organizations, memberships, role assignments, or consent events.
- A revoked membership does not silently recreate access.
- Multiple active memberships require an explicit authorized workspace choice.
- No account enters a workspace from metadata or a URL parameter alone.
- Verified authenticator enrollment/challenge is completed before workspace access.
- All tests run against staging fixtures only; no production data or live customers are touched.

## Safety note

This report is not authorization to apply migrations, change Supabase ACLs, deploy Edge Functions, create artificial accounts, or modify shared staging data. Those actions remain separate release gates.

## Live staging verification addendum — 2026-12-04

Read-only checks were run directly against project `qrpcivhdxobiaofppbkl` (KRIM Logistics Staging, `ACTIVE_HEALTHY`, PostgreSQL 17.11). No rows were inserted or updated.

### Additional confirmed blockers

1. **Current database ACL contradicts the historical migration.** Live staging reports `krim_provision_customer_organization(text)` as SECURITY DEFINER with ACL `postgres=X/postgres, service_role=X/postgres`. The `authenticated` role has no EXECUTE grant. This exactly explains why the browser's direct RPC call is denied. Do not restore the old authenticated grant without a fresh security review.
2. **The alternate registration RPC is also service-role-only.** `krim_register_customer_account(text,text,bigint,bigint,text,text,text)` is SECURITY DEFINER and its current ACL is likewise postgres/service_role only. Its implementation derives `auth.uid()`, creates acquisition/workspace/identity records in pending state, and returns `next_step=grant_required_consents_then_activate`. A service-role client call without a forwarded verified user JWT will not satisfy its `auth.uid()` identity contract.
3. **The customer trigger is not attached.** The live database has the `handle_new_customer()` function, but the read-only trigger catalogue query returned no non-internal trigger on `auth.users` or the relevant customer profile/consent tables. This means the migration's intended automatic profile/consent creation is not currently demonstrated in staging.
4. **The workspace-routing Edge Function is absent from the deployed staging function list.** The live function list contains six active functions; none is `krim-auth-workspace-route`. The function is also absent from the inspected repository branch.
5. **Staging migration history is behind the repository's recent code activity.** The latest migration recorded in the live staging project is `20261127093019` (`phase00_restore_rls_scoped_route_plan_reads`). Do not assume later repository migrations or PRs are deployed to staging.

### Existing schema evidence

The following relevant tables exist and have RLS enabled: `customer_profiles`, `krim_user_consent_events`, `krim_organization_members`, `krim_organizations`, `krim_user_role_assignments`, and `krim_audit_events`. This is only table-level RLS status; it does not certify that their policies are correct.

### Revised implementation decision

Do **not** create a quick service-role Edge Function that calls either existing `auth.uid()`-dependent RPC using an admin client. Do **not** simply re-grant EXECUTE to `authenticated` as a shortcut. First design one coherent caller-bound flow that verifies the bearer token, retains caller identity for authorization, handles the pending identity/workspace activation sequence, and creates consent evidence only for choices the user actually made. Reconcile the missing auth trigger and the missing route function as separate explicit changes. Then validate the complete flow in an isolated staging test environment before any shared staging writes.

### Remaining unknowns

- Auth dashboard settings for email confirmation, site URL and redirect allow-list were not exposed by the available read-only project tools; these still need owner-side confirmation or a documented config export.
- Exact MFA/AAL2 route contract for platform administrators still needs inspection.
- Full RLS policy expressions and relevant uniqueness/check constraints need a separate targeted read-only review before implementation.

### RLS and constraint verification addendum

A second read-only inspection reviewed the current RLS policies and constraints for the customer identity, organization, consent and audit tables.

- `customer_profiles`: RLS enabled; authenticated users can SELECT and UPDATE only their own row. No authenticated INSERT policy was found.
- `krim_organization_members`: RLS enabled; authenticated users can SELECT only their own membership rows. No authenticated INSERT policy was found. A unique constraint prevents duplicate membership for the same organization/user pair.
- `krim_organizations`: RLS enabled; SELECT is scoped to active membership, with a separate platform-admin AAL2 branch. No authenticated INSERT policy was found.
- `krim_user_role_assignments`: RLS enabled; users can SELECT their own assignments. No authenticated INSERT policy was found. Unique key is (user_id, organization_id, role_id).
- `krim_user_consent_events`: RLS enabled; users can INSERT and SELECT their own consent rows. Current CHECK constraint permits only `marketing_email`, `product_analytics`, `personalization`, and `terms_and_privacy`.
- `krim_audit_events`: RLS enabled; authenticated SELECT is limited to events where the caller is the actor. No authenticated INSERT policy was found.

**Design implication:** a secure customer-registration routine must remain a narrowly scoped privileged transaction, but it must bind all writes to the verified caller identity and validate the requested account type and input. It must not rely on browser-side direct inserts into organization or membership tables. Separate consent categories cannot be introduced by application code alone while the current database CHECK constraint rejects them; schema and consent policy design must be reviewed together.

### Platform-admin route contract inspection

The deployed `global-admin-control` Edge Function (active, JWT verification enabled) provides a current pattern for privileged identity checks:

- Requires a Bearer token and independently calls `auth.getUser()` using a user-scoped client.
- Uses a server-side service-role client only after the caller identity has been verified.
- Resolves active platform roles from `krim_user_role_assignments` joined to `krim_security_roles`.
- The protected admin control plane separately requires AAL2 and verifies `platform_admin` / `platform_superadmin` roles.

The missing `krim-auth-workspace-route` should be a narrow read-only resolver, not an admin action endpoint. To preserve the existing login contract it must return a successful, non-sensitive result for ordinary authenticated users (for example, `{ok:true,is_platform_admin:false}`), and identify platform admins only from active backend role assignments—not user-editable metadata. It must not require AAL2 before the login page has a chance to route admins through authenticator enrollment/challenge. The final admin page and every admin operation must continue to enforce AAL2 independently.

This resolves the design for the missing route check, but it does not fix customer organization provisioning or the absent signup trigger.
