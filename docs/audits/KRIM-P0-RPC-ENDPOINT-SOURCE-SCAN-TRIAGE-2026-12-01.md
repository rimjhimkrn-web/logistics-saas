# KRIM P0 RPC and Endpoint Source Dependency Scan Triage — 2026-12-01

## Execution

- Workflow: `KRIM RPC and Endpoint Source Dependency Scan`
- Run ID: `46582937732`
- Commit scanned: `aab3ecbf5e0621e024c1d8422f9fbb4d4ad940b2`
- Result: success
- Source files scanned: 1,548
- Textual findings: 769
- Artifact ID: `15455826020`
- Artifact digest: `sha256:ec6423bef70dab7414da3c092a33c26821a889ce5095f1bda8c4d02ea207cc69`

The artifact contains file paths, line numbers and categories, not source-line contents. It explicitly warns that textual matches are leads, not proof of runtime calls; dynamic names, generated code, external repositories, deployed bundles not in the repository and remote configuration may be missed.

## Category totals

| Category | Matches | Interpretation |
|---|---:|---|
| `supabase_rpc_call` | 240 | Candidate RPC call sites in 127 unique files; needs function-name-to-grant/caller mapping. |
| `supabase_functions_invoke` | 34 | Candidate Edge Function call sites in 32 unique files; needs deployed-function and auth-mode mapping. |
| `high_risk_helper` | 142 | Mostly migrations, smoke-test assertions, docs and the scanner itself; only one additional SQL test file appeared outside those groups. No direct UI/helper call was identified in this bounded textual scan. |
| `legacy_dispatch_or_delivery` | 9 | Matches were in migration/workflow/smoke-test sources; no direct frontend legacy dispatch/delivery call site identified by this scan. |
| `legacy_payment_provider` | 340 | Concentrated in Razorpay/Cashfree Edge Functions, smoke checks, historical migrations and payment-related UI/docs. These are references, not proof checkout is active. |
| `refund_execution` | 4 | Matches in refund Edge Function, smoke-test assertions and scanner patterns. |

## Targeted source review

### Payment and refund endpoints

- `create-global-razorpay-order` source contains an explicit partner-direct launch-model gate requiring deliberate server-side freight-collection enablement and additional payment capability checks.
- Live Razorpay mode has additional merchant eligibility, presentment, settlement, refund and FX checks.
- `verify-razorpay-payment` requires authenticated user context and a supplied Razorpay order/payment/signature; this source review did not execute the function or test provider reconciliation.
- `razorpay-webhook` requires webhook signature and event ID and has supported-event filtering; source presence is not evidence of successful live reconciliation.
- `execute-razorpay-refund` checks explicit environment flags and a versioned approval marker before continuing. The deployed environment values were not read or verified in this source scan.
- Cashfree order/webhook endpoints return HTTP 410 retirement responses. Historical references in UI/docs and migrations are not proof of active Cashfree checkout.
- Existing database review still finds payment activation NO-GO and partner settlement disabled. No payment or refund was initiated.

### Legacy dispatch and POD

The textual scan did not identify direct frontend references to the legacy `shipment_dispatches` or `shipment_requests` delivery path. This does not eliminate the previously confirmed live database RLS/trigger vulnerabilities: authenticated legacy table permissions and triggers remain a database-level issue requiring controlled remediation. Canonical dispatch and POD RPCs remain in the UI and must be mapped to exact authenticated grants and live implementation tests.

### High-risk helper functions

The four boolean helper names appeared largely in historical migrations, the production smoke test, documentation, scanner patterns and one SQL contract test. No direct UI call was identified in the bounded scan. This reduces evidence of direct client use but does not prove the private schema is unreachable or that no dynamic/external caller exists. Preserve the planned schema-exposure verification and selective EXECUTE revocation after complete caller mapping.

## Priority next steps

1. Convert the 240 candidate RPC matches into a unique RPC-name inventory by file, ecosystem, and role.
2. Map every RPC to live function signature, SECURITY DEFINER status, EXECUTE grants, RLS/table access and caller identity.
3. Convert 34 Edge Function invoke sites into an allowlist with JWT mode, caller role, secrets/cron/provider verification, and deployed status.
4. Confirm all checkout/refund feature flags and capability rows from approved non-secret configuration without exposing secret values.
5. Retire legacy delivery UI/actions only after event, audit, notification and support dependencies are mapped.
6. Keep production/staging permission changes blocked until exact caller and disposable runtime tests are complete.

## Decision

**Source dependency scan: PASS (read-only scan completed).**  
**Runtime caller coverage: PARTIAL.**  
**Live authorization and payment activation: NOT CERTIFIED / NO-GO.**

No production or existing staging database was modified. No payment, refund, dispatch or settlement was executed.
