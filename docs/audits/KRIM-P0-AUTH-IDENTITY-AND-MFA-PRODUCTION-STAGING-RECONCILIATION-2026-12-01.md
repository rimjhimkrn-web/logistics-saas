# KRIM P0 — Authentication, MFA and Identity Environment Reconciliation

Date: 2026-12-01

## Executive decision

**NO-GO for authentication lifecycle certification and unrestricted onboarding.**

This pass compares live Production and Staging Auth aggregate state, Auth schema shape, and the existing authentication implementation. It is read-only. No user identities, email addresses, password hashes, factor secrets, recovery codes, session tokens, provider credentials or raw Auth configuration were read.

Supabase's connected actions did not expose project-level Auth configuration (enabled providers, password policy, email/phone confirmation, SMTP, redirect allow-list, session lifetime, rate limits, CAPTCHA, OAuth credentials). The database's internal `auth.instances.raw_base_config` was deliberately not queried because it may contain sensitive configuration. Therefore these settings remain **UNKNOWN**, not assumed equal.

## 1. Live Auth aggregate snapshot

| Metric | Production | Staging |
|---|---:|---:|
| Auth users | 9 | 1 |
| Email-confirmed users | 9 | 1 |
| Unconfirmed users | 0 | 0 |
| Currently banned users | 0 | 0 |
| Deleted users | 0 | 0 |
| Auth session rows | 13 | 2 |
| Session rows AAL1 | 7 | 0 |
| Session rows AAL2 | 6 | 2 |
| Users with any MFA factor | 5 | 1 |
| Users with verified MFA factor | 4 | 1 |
| TOTP factors verified | 4 | 1 |
| TOTP factors unverified | 1 | 0 |
| WebAuthn credentials | 0 | 0 |
| Enabled custom OAuth providers | 0 | 0 |
| SSO providers/domains | 0 / 0 | 0 / 0 |

Counts are a point-in-time aggregate only. Auth session rows are not necessarily live browser sessions; a row count is not proof of current session validity. The earlier November snapshot differs (Production 16 sessions / 4 verified factors), illustrating that session and factor state changes over time. Do not infer MFA coverage for all users from these totals.

## 2. Auth schema and migration baseline

- The inspected Auth table/column inventory for MFA, WebAuthn, OAuth, SSO and instance metadata matched between Production and Staging.
- Latest Auth schema migration version is `20261116120000` in both environments.
- Both environments have the same observed MFA factor types and Auth schema shape.
- Auth schema parity does **not** prove project-level Auth settings parity. Provider enablement, redirect allow-list, email templates, SMTP, password policy, token/session lifetimes and abuse controls are managed project configuration and were not exposed through the available read-only connector.

No Auth schema or data changes were made.

## 3. Positive implementation controls from source review

- Canonical `auth/login.html` signs in through Supabase Auth and resolves workspace access from active organization membership rather than treating workspace selection as a permission.
- Canonical sign-in checks verified TOTP enrollment and invokes MFA challenge when Supabase reports AAL2 is required.
- `auth/mfa-challenge.html` checks a verified factor, performs challenge/verify, then checks current assurance is AAL2 before redirect.
- Password recovery uses Supabase's reset-password flow and neutral response copy.
- Driver invitations use a hashed high-entropy token, expiry, exact email binding and re-check eligibility at acceptance.
- Privileged admin workflows have separate AAL2 and server-side platform-admin checks in the reviewed paths.

These are source-level findings; no real login, invitation, recovery, MFA challenge or account mutation was run.

## 4. Confirmed implementation gaps carried forward

### P0 — Client-editable metadata remains in parallel authorization paths

The React `src/lib/auth/auth-context.tsx` derives role and tenant ID from `user_metadata`. Supabase user metadata is user-editable and must not be treated as authorization authority. The canonical HTML sign-in path is stronger, but all consumers of the React context and legacy localStorage guards must be inventoried and migrated to server-derived membership/RBAC.

### P1 — MFA enrollment page has a destructive initialization side effect

`auth/mfa-enroll.html` automatically unenrolls all pending/unverified TOTP factors before starting a new enrollment during page initialization. Merely opening or refreshing the page can discard a user's pending enrollment. Replace this with an explicit, confirmed restart action and a safe abandoned-factor lifecycle.

### P1 — Session management is not a reliable session inventory/revocation workflow

The account-security page reads `krim_auth_sessions`, which the earlier live snapshot found empty, while Supabase Auth maintains its own `auth.sessions` rows. Existing “sign out all” frontend flows do not consistently inspect returned errors. Local browser storage clearing is not proof that server-side refresh-token/session revocation succeeded.

### P1 — Generic organization invitation flow is incomplete

The organization invitation acceptance page is a placeholder and does not consume a server-validated token or create membership. The stronger driver-specific invitation path does not replace a generic organization invitation lifecycle.

### P1 — Membership and role revocation are not fully coordinated with session lifecycle

Backend helpers re-check active membership, which is a positive defense. However, membership/role state transition auditing and targeted session revocation coordination remain incomplete.

### P1 — Legacy driver self-provisioning relies on user-editable account metadata

The reviewed driver provisioning flow consults `raw_user_meta_data.krim_account_type`. This is user-editable and must not be a trust source for authorization or privileged account classification. Require a server-controlled signup intent/verified workflow and immutable audit.

## 5. Important scope distinction

The current live counts show five Production users with at least one MFA factor, four with a verified factor, and nine total users. This does not establish that all nine users must enroll MFA, nor does it prove that MFA is enforced consistently on every privileged backend route.

MFA must be enforced server-side by AAL and permission checks at sensitive RPCs/Edge Functions. Client redirects and hidden UI controls are not security boundaries.

## 6. Required operator-only project settings inventory

The following must be reviewed in Supabase Dashboard separately for Production and Staging. Record setting names and safe non-secret values only in the restricted operator register; never paste credentials or SMTP/provider secrets into chat or repository.

- Enabled sign-in providers (email/password, phone, OAuth, SSO) and provider-specific status.
- Email confirmation and phone confirmation requirements.
- Password minimum length and leaked-password protection.
- SMTP sender/domain configuration and email templates.
- Site URL and exact redirect allow-list (Production and Staging origins separated).
- Access-token expiry, refresh-token rotation and reuse interval, session timeouts.
- MFA policy: allowed factors, enrollment requirements, AAL2 policy, recovery process.
- Auth rate limits, CAPTCHA/bot protection and signup/invite throttles.
- OAuth callback URLs and provider-console redirect registration.
- User deletion/ban/session revocation behavior.
- Auth audit/log retention and alerting.

Do not enable providers, weaken confirmation, broaden redirect wildcards, or change session lifetime during this audit.

## 7. Remediation order

1. Remove all authorization dependence on `user_metadata` and legacy localStorage role/tenant state.
2. Fix MFA enrollment so page load never deletes pending factors.
3. Implement truthful server-backed session inventory and verified revocation.
4. Complete generic organization invitation create/accept/revoke with token hashing, exact email, expiry, role allowlist, idempotency and audit.
5. Coordinate membership/role revocation with session invalidation for high-risk operations.
6. Build a synthetic test matrix: unconfirmed user, wrong redirect, AAL1 vs AAL2, stale JWT, revoked membership, user-metadata role tampering, MFA pending-factor refresh, MFA recovery, invite replay, invite email mismatch, expired invitation, session revocation failure.
7. Obtain project-level Auth configuration inventory and compare exact settings manually before any environment promotion.

## 8. Change record and gate

- Read-only aggregate SQL queries on Production and Staging.
- Read-only Auth schema metadata comparison.
- Static source review of login, MFA enrollment/challenge, account actions and auth context.
- No login or MFA challenge/enrollment performed.
- No password reset, invite, user creation, user deletion, ban, session revocation or Auth settings changed.
- No raw Auth configuration, password hashes, factor secrets, tokens or user PII read.
- No migration or deployment.

**Decision: PARTIAL INVENTORY PASS / AUTHENTICATION CERTIFICATION NO-GO.** Live aggregate and schema parity were checked. Project-level Auth settings remain unknown; client-metadata authorization, MFA enrollment side effect, session revocation and invitation gaps remain open.
