# P0-B2o — Public customer, partner and driver journey readiness audit
**Date:** 2026-12-04  
**Source baseline:** `staging/owner-admin-url-fix` (not the unmerged feature PR branches).  
**Scope:** Static source inspection of customer, partner and driver entry points and workflow pages. No login, form submission, upload, RPC mutation, email, live booking or database write was performed.

## Executive conclusion
KRIM has some real authenticated customer and driver data paths, but the public-facing experience is not yet a complete operational marketplace. The customer can submit a shipment request through a server RPC when market/corridor controls permit. The quote comparison page has a live customer-side read/acceptance path, but partner offer submission is still a clearly labeled local preview. The driver workspace reads real assignments and profiles, but critical milestone and proof-of-delivery submission actions are intentionally paused. The partner gateway checks membership and account mode, but that does not prove the partner can receive opportunities or submit quotes through the public partner quote screens.

## Journey matrix

| Role / step | Source evidence | Current classification |
|---|---|---|
| Customer account registration | `auth/signup.html` calls Supabase Auth; on immediate session, source branch calls legacy `krim_provision_customer_organization`. Email-confirmation path tells user to verify email and continue. | Auth path exists; secure provisioning/consent implementation is in unmerged PR #293, so current base source is not yet the reviewed secure flow. |
| Customer login | `auth/login.html` authenticates, checks active memberships and routes by account role; it contains legacy driver/customer provisioning RPC paths. | Real authentication path, but release must include and validate the pending secure routing/provisioning changes. |
| Customer shipment request | `public/shipper/booking-request.html` validates authenticated customer organization membership, active origin/destination markets and invokes `krim_create_global_shipment_idempotent`. It preserves an idempotency key in sessionStorage and routes to rate calculator on success. | Real backend submission path, gated by activated markets/corridors and database guards. No live submission was made in this audit. |
| Customer quote request list | `public/customer/quote-request.html` reads the signed-in customer's shipments and related quotes under active organization scope. It explicitly displays no demo data. | Live read-only record view; it does not itself initiate quote orchestration or source partners. |
| Customer quote comparison | `public/shipper/quote-comparison.html` has an explicit `?preview=1` mode with fictional sample quotes, and a separate live mode that reads partner quotes, customer quotes and assignments. Live actions call `krim_customer_prepare_partner_quote` and `krim_accept_global_quote`. | Mixed: preview is illustrative; live customer offer selection/acceptance is implemented in source but depends on actual partner quotes, backend eligibility and consistent lineage. |
| Customer payment | `public/shipper/payment-checkout.html` is a payment guidance page. It says customer contracts with and pays the selected provider directly; it does not collect payment details or launch a gateway. | Informational partner-direct payment handoff, not KRIM checkout. |
| Partner sign-in / workspace gateway | `app/partner/index.html` authenticates, checks active organization membership/type/status and partner account mode, then routes to a partner workspace. | Real access gateway; it does not itself create opportunities, accept assignments or submit quotes. |
| Partner quote submission | `public/partner/submit-quote.html` uses fictional opportunity cards and browser-only interactions; it states it does not access Supabase, authenticate, submit a quote or create an opportunity. | Preview only; no live partner quote submission. |
| Partner quote history | `public/partner/quote-history.html` displays hard-coded preview quote records and explicitly describes the register as examples. | Preview only; not a live commercial quote register. |
| Driver workspace | `app/driver/index.html` authenticates, requires active driver membership, reads driver profile, assignments, trip events and delivery evidence. Profile and verification-document functions use real database/storage calls. | Real authenticated profile/assignment read and some onboarding/document paths. |
| Driver trip milestones | The milestone click handler returns immediately with a warning that exact-leg dispatch authorization and physical capacity-reservation binding are missing. The intended RPC code below the return is unreachable. | Explicitly paused; no milestone can be recorded from this UI. |
| Driver proof of delivery | The POD submit handler returns immediately with a warning that exact assignment, partner assignment, shipment-leg and evidence-object ownership enforcement is missing. Upload code below the return is unreachable. | Explicitly paused; no POD upload can be submitted from this UI. |

## Important implementation detail
Some source pages have live-looking interfaces while their actual behavior differs materially:
- Partner quote submission and quote history are local previews, not merely empty live pages.
- Quote comparison has a separate preview query flag. The preview disables acceptance and checkout; live use requires a real authorized shipment and actual partner offers.
- Driver profile/document upload functions are not the same as operational POD evidence. The POD handler is deliberately blocked.
- A customer shipment request can be created only after market preflight passes; a successful request does not itself mean a priced quote, partner assignment, confirmed booking or collected revenue.
- The customer payment page is a provider-direct information handoff, not an active KRIM payment gateway.

## Priority fixes to make the journeys real
1. **Release-gate customer auth:** reconcile and test the secure customer provisioning, consent and role-routing changes in PRs #291 and #293. The base branch still contains legacy direct provisioning RPC calls. Do not expose sign-up as production-ready until email confirmation, consent, MFA, membership provisioning and recovery are verified end-to-end.
2. **Activate only evidenced routes:** seed/approve markets, locations, corridors, transport modes and rate cards through a controlled reviewed process. Verify customer shipment request RPC and rate calculator on synthetic staging accounts. Do not make unsupported global coverage claims.
3. **Build partner opportunity inbox:** replace preview-only opportunities with server-authorized, organization-scoped invitations/opportunities, eligibility and expiry checks, then connect quote submission to a verified backend RPC with immutable audit history and idempotency.
4. **Build live partner quote history:** read only the authenticated partner organization's actual quote records, with row-level access tests and no hard-coded examples in the operational route.
5. **Repair typed quote lifecycle:** finish P0-B2f through P0-B2i lineage design before relying on customer quote preparation, partner acceptance, shipment conversion or payment associations.
6. **Unpause driver milestones only after dispatch controls:** implement exact assignment-to-shipment-leg authorization and physical capacity reservation binding for single- and multi-leg trips; test unauthorized cross-assignment access and duplicate submissions.
7. **Unpause POD only after server-side ownership checks:** bind uploaded object path to authenticated driver, assignment, partner assignment and exact shipment leg; validate evidence metadata and review/verification status; test cleanup and retry behavior.
8. **Preserve provider-direct payment boundary:** keep KRIM freight collection and partner payouts disabled until contract, quote/payment lineage, tax, invoice, reconciliation and ledger gates in PR #311 are satisfied.
9. **Run controlled end-to-end acceptance:** synthetic customer → request → partner opportunity → partner quote → customer offer → provider acceptance → customer acceptance → driver assignment → milestone → POD review → delivery → provider invoice/direct payment → separately contracted KRIM fee invoice and reconciliation. Each transition must have durable evidence and explicit stop conditions.

## Release readiness verdict
- **Customer:** partial live path; not launch-ready end-to-end.
- **Partner:** authentication gateway exists; commercial opportunity/quote submission screens remain preview-only.
- **Driver:** live account/assignment workspace exists; critical trip milestone and POD actions are paused.
- **Payments:** provider-direct informational path only; no KRIM freight checkout.
- **Global operations:** global-facing UI is not proof of activated route coverage or globally available carriers. Enable routes progressively after verification.

## Safety and limitations
- Source inspection only, based on the staging base branch. Unmerged PRs #291/#293 are not treated as deployed or active.
- No browser session, live account, live shipment, form submission, file upload, mutation RPC, email, payment, provider API or production data write was performed.
- Static source inspection does not prove deployed UI matches source, backend functions are deployed, or live RLS/market controls permit a transaction.
