# KRIM partner, customer and driver route audit triage — 2026-11-29

## Evidence and limits

Source: GitHub Actions run #6440, commit `fe7bfedfa824a843ba55bc5624acfdc500569e5f`, static audit artifact `krim-complete-static-audit` (artifact ID `15308872737`, SHA-256 `161e69fb20d4aec85be0e8035f6f8b0a873e9f91d202e03734ef3c44a887be48`).

The audit completed successfully. Across the repository it scanned 2,091 files and 1,017 HTML pages, finding:
- 0 unresolved local/root references;
- 0 exact duplicate-content groups;
- 0 placeholder/demo/TODO wording signals;
- 343 compatibility redirect routes;
- 524 noindex pages;
- 301 pages with direct Supabase/client signals;
- 339 pages with backend-related signals in linked local scripts;
- 194 operational-looking pages with at least one backend-related signal.

**Interpretation:** a passing static-link workflow means the literal local references resolved under the scanner. It does not prove that redirects preserve query/hash/state, that login/signup succeeds, that RPC calls authorize correctly, or that a journey completes in a browser. A missing Supabase text signal is a review candidate, not proof that a page is non-functional.

## Ecosystem triage counts

Counts are from route-name keyword groupings in the static report; ecosystem route sets overlap and should not be added together.

| Ecosystem | HTML routes matched | Compatibility redirects | Non-staging, non-redirect routes without visible Supabase signals | Direct backend-signal routes |
|---|---:|---:|---:|---:|
| Partner/carrier | 141 | 69 | 24 | 40 |
| Customer/shipper/booking/quote | 169 | 59 | 22 | 49 |
| Driver | 79 | 37 | 2 | 38 |

These are triage counts only, not completion rates.

## Priority 0 — validate critical redirect chain in a browser

The scanner recorded these critical compatibility paths:

### Partner
- `partner/partner-onboarding.html` → `public/partner/partner-onboarding.html`
- `partner/partner-workspace.html` → `app/partner/index.html`
- `public/partner/commercial-rates.html` → `public/partner/submit-quote.html`
- `public/partner/quote-history.html` → `public/partner/submit-quote.html`
- `public/partner/pod-submission.html` and `pod-upload.html` → `public/partner/documents-delivery-evidence.html`

### Customer
- `public/customer/onboarding.html` → `public/customer-os/customer-services/onboarding.html`
- `public/customer/booking-confirmation.html` → `public/customer-os/customer-services/booking-confirmation.html`
- `public/customer/quote-acceptance.html` → `public/customer-os/quotes-pricing/quote-acceptance.html`
- `public/customer/workspace.html` → `public/customer-os/customer-services/workspace.html`

### Driver
- `app/driver/index.html` → `app/driver/dashboard.html`
- `app/driver/module-01-assignment-inbox.html` → `app/driver/staging/page-02-assignment-inbox.html`
- `app/driver/module-05-pickup-collection.html` → `app/driver/staging/page-06-pickup-collection.html`
- `public/driver/assignment-details.html` → `app/driver/staging/page-03-assignment-details.html`
- `public/driver/pickup-checklist.html` → `app/driver/staging/page-06-pickup-collection.html`
- `public/driver/pod-submission.html` → `app/driver/staging/page-11-proof-of-delivery.html`

The route scanner found no unresolved local targets, but query strings, fragments, authenticated return paths, session state and destination page authorization still require browser checks.

## Priority 1 — backend integration review candidates

### Partner routes with no visible backend signal (24)
`domains/partners.html`, `partner-agreement.html`, `partner-standards.html`, `partner-with-us.html`, `public/analytics/carrier-scorecard.html`, `public/app/carrier/dashboard.html`, `public/freight/carrier-bookings.html`, `public/growth/partner-activation.html`, `public/growth/partner-intelligence.html`, `public/growth/partner-network.html`, `public/growth/partner-outreach.html`, `public/operations/partner-selection-assignment.html`, `public/partner/api-webhooks.html`, `public/partner/export-center.html`, `public/partner/integrations-automation.html`, `public/partner/notifications-support.html`, `public/partner/offboarding.html`, `public/partner/performance-quality.html`, `public/partner/security-audit.html`, `public/partner/settlements.html`, `public/partner/team-permissions.html`, `public/partners.html`, `public/support/partner-complaints.html`, `src/partner/workspace.html`.

### Customer routes with no visible backend signal (22)
`public/app/shipper/dashboard.html`, `public/customer/index.html`, `public/customer-os/INTEGRATION-MANIFEST.html`, `public/customer-os/customer-services/claims-register.html`, `public/customer-os/customer-services/epod-vault.html`, `public/customer-os/rates-coverage/currency-conversion-rates.html`, `public/customer-os/rates-coverage/price-audit-rates.html`, `public/customer-os/rates-coverage/rate-calculator.html`, `public/customer-os/rates-coverage/shipper-rate-calculator.html`, `public/freight/booking-management.html`, `public/freight/carrier-bookings.html`, `public/freight/container-bookings.html`, `public/freight/forwarding-quote.html`, `public/growth/customer-conversion.html`, `public/growth/customer-retention.html`, `public/quote-result.html`, `public/quote.html`, `public/quotes/surcharges.html`, `public/quotes/tax-estimation.html`, `public/shipper/active-shipments.html`, `public/shipper/payment-checkout.html`, `src/customer/workspace.html`.

### Driver routes with no visible backend signal (2)
- `auth/driver-access.html`
- `src/driver/app.html`

Do not add backend calls indiscriminately: some routes may be marketing/legal/redirect shells or intentionally read-only. Inspect each page's user action and intended source of truth first.

## Priority 2 — journey test gates

1. **Partner acquisition:** public partner page → onboarding form → validation → auth/signup → email confirmation → login/MFA if required → organization membership/selection → partner workspace → profile/evidence submission → admin review → verified/approved state → available loads → quote submission → acceptance/assignment → capacity readiness → dispatch.
2. **Customer acquisition:** customer landing → signup → email confirmation → login/MFA → customer organization/workspace → booking eligibility check → atomic booking RPC → quote/opportunity → quote comparison → quote acceptance → shipment tracking → POD/history → notification history.
3. **Driver acquisition and execution:** driver access/invitation → signup/confirmation → membership → profile/documents → identity/licence verification → vehicle binding/verification → assignment inbox → accept → readiness → pickup event → milestones → POD → delivery history → notifications.

For each transition, capture: source route, destination route, HTTP result, preserved query/hash, auth state, membership/org, required permission, RPC name, persisted row/state, user-visible confirmation, and back/refresh/idempotent retry result.

## Current known release blockers (do not bypass)

- Customer canonical booking creation is blocked by the mode-less legacy INSERT occurring before the compliance BEFORE INSERT trigger; remediation design is draft in PR #251.
- Customer quote acceptance exact-leg capability correction is draft in PR #250.
- Partner assignment finalizer integrity correction is draft in PR #249.
- Driver POD submission remains paused pending backend integrity remediation.
- Production route activation is not ready: activation controls blocked, corridors draft, compliance dossiers/regulatory sources absent, and mandatory country controls pending.
- Browser-based signup, MFA, redirect, quote, assignment and delivery E2E have not been demonstrated.

## Next safe implementation sequence

1. Run authenticated browser tests against a purpose-built isolated environment; use synthetic accounts only.
2. Test the P0 redirect chain with query/hash preservation and authenticated return-to behaviour.
3. Review the 46 non-staging, non-redirect partner/customer routes without visible backend signals; classify each as informational, redirect, read-only, or action-bearing.
4. Add or correct integrations only for action-bearing routes, with tenant-scoped RPCs and explicit permissions.
5. Build driver POD behavioural tests before reopening submission.
6. Re-run the static audit and compare artifacts after every code change.

## Safety decision

Static local-link audit **PASS** on PR #251 head. Partner/customer/driver end-to-end journey status remains **NOT VERIFIED**. This report makes no claim of successful browser execution, hosted deployment, shipment creation, partner activation or driver delivery.
