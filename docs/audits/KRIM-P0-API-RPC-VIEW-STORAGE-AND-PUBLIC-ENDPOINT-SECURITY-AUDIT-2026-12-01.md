# KRIM P0 API, RPC, View, Storage and Public Endpoint Security Audit
**Date:** 2026-12-01  
**Environment:** Production Supabase project (read-only inspection)  
**Disposition:** Static audit only; no production or staging mutation, no test messages, no payment actions, no storage uploads, no real-user JWT impersonation.

## Executive result
The review found several sound controls, but also material items that must be closed before broad public activation. This is not a penetration test and does not prove exploitability. No data changes or external messages were made.

### Confirmed positive controls
- The only public-schema view found is `public.partner_rating_summary`. It is configured with `security_invoker=true`; it exposes partner name/ID and rating aggregates, not shipment details. Its base tables (`partners`, `shipment_requests`, `shipment_ratings`) do not grant anon SELECT, so the view's anon SELECT grant does not bypass underlying privileges. Authenticated access remains subject to underlying table RLS.
- No public-schema materialized views were found in the inspected schemas.
- All five storage buckets are private: `krim-driver-evidence`, `krim-driver-verification`, `krim-partner-verification`, `krim-warehouse-evidence`, and `pod-documents`. Four operational evidence buckets have explicit object policies scoped to owner, organization, assignment, verified POD, or AAL2 platform administrator. No broad public bucket was found.
- Driver evidence read policy grants customers access only to evidence referenced by a verified POD; driver reads are scoped to their own assignment; platform preview requires AAL2 plus admin.platform.
- Partner verification documents have organization-scoped reads, uploader ownership on uploads, and AAL2 platform-admin review access. Warehouse evidence requires eligible organization membership and partner.manage, with AAL2 admin access.
- Public Razorpay webhook has `verify_jwt=false` appropriately for provider callbacks, but validates the raw-body HMAC signature and provider event ID, records idempotency, and returns retryable errors for concurrent/unprocessed duplicates. Payment activation remains separately NO-GO.
- Cashfree webhook is a retirement endpoint returning HTTP 410; do not reactivate it.
- Public contact inquiry endpoint has field validation, privacy-consent requirement, honeypot, Cloudflare-IP throttling (10 per 10-minute window), email-based limit (3 per hour), and stores inquiry via a narrowly scoped RPC. If Cloudflare client IP is absent, the IP limiter is skipped; email limiter remains.
- Public tracking Edge Function uses a 32-hex-character secure tracking token, queries canonical shipment by that token, suppresses GPS unless explicit server-side legal launch flags match, requires active assignment/membership/verified driver/consent for GPS, excludes GPS points from the ordinary event list, and stops GPS for terminal shipments.

## Findings and required actions

### P0 — Public tracking endpoint needs abuse controls and data-minimisation review
- `public-shipment-tracking` is active with `verify_jwt=false` and uses the service-role key internally. This is appropriate only because it is intentionally public, but it makes the endpoint's own checks the entire authorization boundary.
- The tracking token format is 32 hexadecimal characters (128 bits if generated uniformly); no rate limiter, request budget, or abuse telemetry was identified in the inspected handler. Add edge-level per-IP/token throttling, anomaly alerts, bounded response size, and token rotation/revocation support. Avoid logging tokens.
- The response returns shipment number, status, origin/destination/current city, created/estimated/delivered timestamps and up to 10 non-GPS events. Confirm each field is explicitly approved for unauthenticated disclosure and remove any field not required by the customer-facing tracking promise.
- The handler queries active tracking sessions and performs repeated authorization lookups. Keep the explicit legal launch gate fail-closed and test that no stale GPS can leak after consent withdrawal, assignment termination, organization suspension, shipment terminal state, or flag removal.
- The Edge Function source was statically reviewed; no endpoint was invoked and no tracking token was tested.

### P1 — Private `pod-documents` bucket has no explicit object policies in the inspected policy inventory
- The bucket is private, but no `storage.objects` SELECT/INSERT/UPDATE/DELETE policy was associated with `pod-documents` in the current policy inventory.
- This is fail-closed for authenticated direct storage access, but may break intended POD document upload/download if the app expects authenticated direct access. Verify whether this bucket is legacy/unused or accessed exclusively through service-role code. If used, implement narrowly scoped driver-upload and verified-customer/partner-read policies tied to canonical assignment and POD records; do not make it public.

### P1 — Review RPC execute surface is large and needs a permission matrix
- Production catalog contains 333 public SECURITY DEFINER functions; 151 are executable by authenticated. The `private` schema has 53 SECURITY DEFINER functions, 23 executable by authenticated. `krim_internal` has 82 SECURITY DEFINER functions, none executable by authenticated or anon. No anon-executable SECURITY DEFINER function was found in these schemas.
- This count is not itself a vulnerability. The audit sample shows many public admin RPCs explicitly require AAL2 and admin.platform; customer/partner RPCs often derive `auth.uid()` and validate membership/permission. However, a full per-function IDOR/tenant-isolation review of all 174 authenticated-executable SECURITY DEFINER functions is not complete.
- Some `private` functions have authenticated EXECUTE grants even though the schema is intended to be private. Verify schema USAGE grants and API exposure configuration, revoke unnecessary direct EXECUTE grants, and expose only reviewed public wrappers. Keep service-role-only/internal functions inaccessible to client roles.
- Prior audit findings remain relevant: partner assignment retry/finalization paths can skip fresh compliance/capacity checks; legacy dispatch and shipment status paths can bypass canonical POD; partner discovery trust fields are self-writable. This review does not close those earlier findings.

### P1 — Public rating view is structurally safe from anon privilege escalation, but its intended visibility should be explicit
- `partner_rating_summary` is security-invoker, but the view itself grants anon SELECT while base tables do not. This should not expose rows to anon under invoker semantics. Remove anon grant unless public ratings are an intentional product feature; if public, create a dedicated sanitized public projection rather than widening legacy tables.

### P2 — Public endpoint operational hardening
- `krim-public-contact-inquiry` allows wildcard CORS (acceptable for a public form), but the request-size check relies on Content-Length; enforce a streaming/body-size limit as well because Content-Length may be absent.
- Ensure inquiry source_page remains allowlisted and do not send personal details to founder Telegram except where the privacy notice and internal handling policy expressly permit. The inspected function currently sends name, email and organization to the configured Telegram chat.
- `krim-notification-retry-worker` is intentionally `verify_jwt=false`, but independently validates a high-entropy cron secret or a verified user session plus admin.platform. Keep secret rotation, request logging without secret values, and cron invocation monitoring.
- The public `generate_tracking_number()` function is a trigger function, not a public tracking-data RPC; its anon EXECUTE grant is not itself a data-exposure route. Review and revoke unnecessary EXECUTE grants for trigger-only functions as hygiene.

## Storage inventory
| Bucket | Public | Object policy posture |
|---|---:|---|
| krim-driver-evidence | No | Driver own assignment upload/read; customer verified-POD read; AAL2 admin preview |
| krim-driver-verification | No | Driver own profile upload; AAL2 admin read; own unregistered-upload cleanup |
| krim-partner-verification | No | Org/uploader-scoped upload/read; claim/customs scopes; AAL2 admin review |
| krim-warehouse-evidence | No | Eligible org + partner.manage upload/read; AAL2 admin read |
| pod-documents | No | No explicit object policy found; verify use and add scoped policy only if required |

## Edge Function configuration sampled
- `public-shipment-tracking`: active, JWT verification disabled by design; service-role-backed, token-authorized public handler.
- `razorpay-webhook`: active, JWT verification disabled by design; raw-body HMAC and event-ID verification.
- `cashfree-payment-webhook`: active, JWT verification disabled; retired HTTP 410 response.
- `krim-public-contact-inquiry`: active, JWT verification disabled; consent, validation, honeypot, throttling and narrow RPC.
- `krim-notification-retry-worker`: active, JWT verification disabled; independent cron-secret or authenticated admin gate.
- Other Edge Functions were enumerated but not exhaustively source-reviewed in this pass. Any `verify_jwt=false` function must be individually justified and must enforce its own provider signature, cron secret, or equivalent narrow authorization.

## Required P0 closure sequence
1. Add abuse controls and field-by-field disclosure approval to public tracking; test token entropy, invalid-token throttling, revocation, terminal state and GPS consent withdrawal in staging.
2. Determine whether `pod-documents` is live; either formally retire it or add narrowly scoped object policies and tests.
3. Build a complete RPC inventory with schema USAGE, EXECUTE grants, SECURITY DEFINER, owner, search_path, caller identity, organization/tenant checks, and exact object ownership checks; prioritize authenticated-executable functions in `private`.
4. Run cross-tenant IDOR tests with two disposable organizations and test identities in staging only. Do not use production customer/partner accounts.
5. Inventory every Edge Function with `verify_jwt=false`; classify provider webhook, public endpoint, or cron worker and test signature/secret/identity enforcement.
6. Add automated storage tests for cross-organization reads, guessed paths, unregistered uploads, signed URL issuance/expiry and verified-POD access.
7. Revoke unnecessary anon grants on legacy view/trigger functions after confirming application dependencies.

## Scope limitations
- Static catalog and source inspection only. No authenticated test JWTs, tenant-crossing probes, storage uploads/downloads, signed URL requests, provider webhook requests, public tracking calls, or rate-limit stress tests were performed.
- Edge Function source review was sampled, not exhaustive.
- No database, bucket, function, deployment, RLS, permission or secret setting was changed.
- P0.1 migration reconciliation remains NO-GO; partner activation, dispatch, payments and payouts remain NO-GO pending prior audit remediations and verification.
