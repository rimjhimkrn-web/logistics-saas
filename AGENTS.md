# KRIM Logistics — AI Agent and Developer Instructions

## Mission
Build and operate KRIM Logistics as a globally ready, trustworthy, resilient logistics operating system. Preserve the long-term mission: lasting user value, reliability, fairness, accessibility, responsible growth, and positive global impact. India is the first market activation, not the product boundary. Never claim a route, country, service, provider, integration, or capability is operational until evidence verifies it.

## Source of truth
- Repository: this repository; default branch: `main`.
- Product and brand reference: https://rimjhimkrn-web.github.io/logistics-saas/
- Staging: https://krim-staging.pages.dev/
- Existing architecture and systems must be inspected before proposing replacements.
- Do not create a parallel/duplicate KRIM product in another platform.

## Non-negotiable brand rules
- Brand: KRIM LOGISTICS.
- Meaning: KNOWLEDGE · RELIABILITY · INTEGRATION · MOVEMENT.
- Positioning: Global Logistics Operating System.
- Do not introduce VAYNEX references.
- Use the homepage's blue-and-white visual identity; dark blue is acceptable for footer surfaces. Do not use orange or black hero/footer treatments. Use green/amber/red only for genuine status communication.
- Preserve official logo and homepage identity. Do not invent alternate logos or duplicate hero headings.
- Build responsive, accessible interfaces for mobile, desktop, foldable and wide screens; respect touch targets, safe areas and reduced-motion preferences.

## Global product rules
- Design for multiple countries, languages, time zones, currencies, measurement systems, legal jurisdictions and regional operating rules from day one.
- Separate global platform capability from market activation. Each market/service must have explicit readiness evidence.
- Model localised data with stable identifiers, ISO country/currency/language codes where appropriate, UTC timestamps plus source timezone, and explicit units.
- Do not hard-code India-only assumptions into global domain logic.

## Business and payments guardrails
- Current intended India launch model is a referral/marketing/coordination marketplace subject to CA/legal confirmation.
- Customers contract with and pay service partners directly under the proposed initial model.
- Do not enable KRIM collection/holding of freight funds, partner settlements, split payouts, escrow-like flows, or partner freight invoicing without explicit legal, banking, product and owner approval.
- Cashfree is not an approved active payment path for the current model. Do not create or reactivate payment flows without a separately approved decision.
- Never represent tax, GST, licensing, insurance or regulatory compliance as confirmed without documented professional/authority evidence.

## Security and data protection
- Treat production data, credentials, personal data, shipment data, identity documents, financial data and location data as sensitive.
- Never put secrets, tokens, credentials, real personal data or customer/partner documents in source, issues, logs, screenshots or test fixtures.
- Use synthetic test identities and data.
- Preserve RLS, organisation/tenant isolation, least privilege, MFA and audit logging.
- Never weaken auth, RLS, storage policies, database triggers, webhook verification or privileged functions to make a test pass.
- Do not use production data for testing.
- Never run destructive SQL, reset projects, alter migration ledgers, push migrations, change production auth/storage, or deploy to production without explicit owner approval and a documented backup/rollback plan.
- SECURITY DEFINER changes require review of identity/permission checks, fixed search_path, object qualification and executable grants.

## Engineering workflow
1. Inspect current code, shared scripts, schema contracts, workflows and tests before editing.
2. State assumptions and identify affected ecosystems, routes, tables, functions, APIs and permissions.
3. Work only on a dedicated feature/docs branch. Never commit directly to `main`.
4. Keep each change narrow, reviewable and reversible.
5. Add/update tests for changed behavior. Do not claim tests passed unless they were actually run and results recorded.
6. Open a pull request with purpose, scope, risks, test evidence, screenshots where useful, deployment impact and rollback steps.
7. Do not merge, publish or deploy without explicit owner approval.
8. Report exact files changed, commit/PR references, checks run, failures, and remaining risks.

## Agent task boundaries
- Agents may inspect and propose changes freely within assigned scope.
- Agents may edit application code on isolated branches when explicitly tasked.
- Agents must not independently change production database/security/payment/identity settings, secrets, billing, DNS, domains, legal claims, or production deployment controls.
- If a task crosses a sensitive boundary, stop and request owner approval with a precise impact statement.
- Do not spawn overlapping agents on the same files or shared database objects.

## Quality gates
- Correctness and data integrity.
- Tenant/organisation isolation and role permissions.
- Accessibility and responsive behavior.
- Global localisation and timezone correctness.
- Security/privacy and safe error handling.
- Performance, observability and recoverability.
- Clear user-facing empty, loading, error and success states.
- Essential service/security notifications must not be silently disabled; marketing preferences must remain separate.

## Truthful status language
Use only: Not inspected, Inspected, Implemented on branch, Automated checks passed, Staging deployed, Staging verified, Approved for release, Production deployed, Production verified. These are distinct states. Static analysis is not runtime verification. A successful CI run is not proof of a live deployment or secure transaction.
