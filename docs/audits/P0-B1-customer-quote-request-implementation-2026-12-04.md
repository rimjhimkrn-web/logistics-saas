# P0-B1 — Secure customer quote-request boundary

**Status:** Source implementation proposal; not deployed.  
**Branch:** `fix/p0-b-customer-quote-request-edge-2026-12-04`  
**Environment evidence:** staging project `qrpcivhdxobiaofppbkl`, read-only audit on 2026-12-04.

## Files

- `supabase/functions/krim-customer-quote-request/index.ts`: Edge Function that validates the caller's bearer token with Supabase Auth, requires confirmed email, accepts only a positive service-request ID, and calls a service-role-only database primitive with the Auth-verified user ID.
- `supabase/migrations/20261204150000_secure_customer_quote_request.sql`: provisional migration defining `krim_internal_request_customer_quote(bigint,uuid)`, which checks service-role JWT context, confirmed Auth identity, customer identity/workspace/membership, rejects platform admins, locks the request, requires a qualified quote/shipment request and qualified case, and idempotently creates an orchestration run plus audit event.
- The original `krim_request_quote_for_service_request(bigint)` remains unchanged. It uses `auth.uid()` and is not executable by authenticated users in staging; calling it with a service-role JWT would not preserve the end-user `auth.uid()` contract.

## Security decisions

1. The request body never supplies a user ID, organization ID, role or profile ID.
2. The Edge Function obtains the user ID only from `auth.getUser(verifiedBearerToken)`.
3. Email confirmation is checked before any database operation.
4. The database primitive is executable only by `service_role`; no browser role receives EXECUTE.
5. The database independently checks `auth.role() = service_role`, Auth email confirmation, exactly one verified customer identity, matching active workspace organization, active organization membership, and absence of active platform-admin/superadmin role.
6. Request ownership is enforced by the locked request's `customer_profile_id`; the linked qualification case must belong to the same profile and be qualified.
7. A row lock serializes duplicate submissions. Existing queued/running/completed runs are returned instead of creating another run.
8. The response explicitly says queueing is not a confirmed price or booking.

## Important implementation review notes

- The migration is **provisional** because Supabase CLI is unavailable in the current execution environment. Before merge, recreate it using `supabase migration new secure_customer_quote_request` in a proper Supabase CLI environment and move the reviewed SQL into the generated migration file. Do not apply this provisional file directly.
- The Edge Function CORS allowlist currently includes the KRIM staging Pages origin and GitHub Pages origin. Add any separately verified production/custom origin only after confirming the exact public origin.
- Unapproved origins are rejected before OPTIONS handling and receive no permissive allow-origin header. The request handler bounds the actual streamed body to 4 KiB (not just the caller-supplied Content-Length), requires JSON content type, and sanitizes caller-provided request trace IDs.
- A successful response means an orchestration record was recorded only; no price, provider match or booking is generated. No quote worker is activated by this PR.
- The Edge Function and SQL are source-only. The new RPC and function are not deployed. No staging records were created and no test users were used.
- The database function assumes the staging-verified columns and role code table shape. Re-run schema diff against the intended migration target before deployment.
- The customer consent/legal publication gate from P0-A remains independent and blocking for public customer registration and launch.

## Required tests before deployment

1. Missing bearer token → 401.
2. Invalid/expired token → 401.
3. Unconfirmed email → 403; no DB mutation.
4. Body-supplied `user_id`, `organization_id` or role is ignored.
5. Non-customer account with no verified customer identity → generic unavailable response; no mutation.
6. Multiple verified customer identities → reject; no mutation.
7. Suspended/revoked identity → reject.
8. Inactive workspace or membership → reject.
9. Platform admin/superadmin → reject.
10. Request owned by another customer → reject without disclosing whether it exists.
11. General request type → reject.
12. Unqualified request or unqualified/mismatched case → reject.
13. Qualified request → exactly one queued orchestration run and audit event.
14. Concurrent duplicate requests → one logical active run.
15. Repeat after queued/running/completed → return existing run.
16. Failed/cancelled prior run → documented retry policy; verify whether a new run is allowed.
17. Direct browser invocation of internal RPC → denied.
18. Unexpected database error → generic 503; no sensitive SQL details returned.
19. CORS rejects unapproved browser origins.
20. Response clearly distinguishes quote queue from price, partner acceptance and booking.
21. OPTIONS from an unapproved origin → 403 and no `Access-Control-Allow-Origin` header.
22. Missing or non-JSON content type → 415.
23. Streamed request body over 4 KiB (including absent or misleading Content-Length) → 413 without buffering the full body.
24. Malformed JSON → 400; unexpected runtime or service failure → generic 503.
25. Oversized or malformed `x-request-id` is replaced with a generated safe trace ID.

## Not included

No quote worker, pricing activation, partner invitation, customer quote presentment, email delivery, booking, payment or revenue capture is implemented in this step. Those remain separate P0-B milestones.
