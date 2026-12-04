# `krim-auth-workspace-route` — implementation and verification notes

## Contract

The login page calls this Edge Function immediately after password authentication with an empty JSON body. It expects:
- HTTP 200 and `{ "ok": true, "is_platform_admin": false }` for a valid ordinary user.
- HTTP 200 and `{ "ok": true, "is_platform_admin": true }` only when the verified caller has an active `platform_admin` or `platform_superadmin` assignment.
- A non-200 response for missing/invalid authentication, role lookup failure, or server misconfiguration. Login must fail closed.

## Security properties implemented

- POST only, with CORS preflight support and no-store responses.
- Requires a Bearer token and independently validates it using `auth.getUser()` on a user-scoped client.
- Uses the verified `authData.user.id`; no user ID or role supplied by the browser is trusted.
- Reads active role assignments server-side using the service-role client only after token validation.
- Does not return role lists, organization data, user metadata, or privileged credentials.
- Does not enforce AAL2 in this resolver. The existing login UI performs authenticator enrollment/challenge; the protected admin control plane independently enforces AAL2.
- No writes, provisioning, membership creation, or consent recording.

## Staging verification checklist — not yet run

1. Confirm the function is deployed with JWT verification enabled.
2. Valid ordinary customer with no platform role → HTTP 200, `is_platform_admin=false`.
3. Valid customer with forged `user_metadata.krim_account_type=platform_admin`, but no active platform role → resolver returns false; existing login metadata guard must reject privileged routing.
4. Valid platform admin assignment → HTTP 200, true; login then enforces verified TOTP enrollment/AAL2 before admin destination.
5. Valid platform superadmin assignment → HTTP 200, true.
6. Inactive/revoked platform assignment → HTTP 200, false.
7. Missing, expired, malformed, or revoked bearer token → HTTP 401.
8. Role-table/query failure or missing server secrets → fail closed; never return false as if authorization were successfully checked.
9. Confirm the protected Global Control Centre and all admin actions still reject AAL1.
10. Test from the real login page with the configured Supabase client and confirm the function invocation carries the current access token.

## Release boundary

This is source code only. It has not been deployed or exercised against live test accounts. Do not merge/deploy until code review, CI/type checks, and isolated staging integration tests pass. This PR does not fix the separate customer organization provisioning and signup-trigger defects.
