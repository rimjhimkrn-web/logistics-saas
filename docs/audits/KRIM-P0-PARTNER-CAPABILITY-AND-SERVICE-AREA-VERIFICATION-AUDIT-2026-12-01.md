# KRIM P0 — Partner capability and service-area verification audit
**Date:** 2026-12-01  
**Environment:** Production live PostgreSQL function definitions, ACLs, RLS, triggers, and row counts  
**Change status:** Documentation only; no production or staging mutations.

## Executive result

The capability and service-area workflows have strong core controls: authenticated partner submission, organization permission checks, private evidence ownership, AAL2 platform review, submitter/reviewer separation, and country/mode/market catalogue validation. Capability approval also blocks standard approval for hazardous-goods and refrigerated capability until specialized controls exist.

However, the audit found important assurance gaps around evidence quality, service-area effective dates, and the consistency of scope checks across the different workflows. One capability is pending review; there are no approved capabilities or active service areas in production. No real partner service coverage is currently demonstrated.

## 1. Capability submission and approval

### Submission
`public.krim_partner_submit_service_capability(...)` and its V2 wrapper are SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

The submission function:
- derives the actor from `auth.uid()`;
- requires `partner.manage` for the supplied organization;
- requires active registered-business partner organization and current compliance;
- validates active transport mode and country;
- validates supported service types and positive bounded maximum weight;
- requires 1–5 unique evidence paths under the submitting user's organization capability folder;
- checks each file exists in the private partner-verification bucket and is owned by the submitter;
- creates the capability inactive and pending, records submitter/timestamp/evidence paths, and emits an audit event.

The V2 wrapper stores bounded equipment/operational details but delegates the core authorization to the base function.

### Review
`public.krim_admin_review_partner_capability(...)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

Approval requires AAL2, `admin.platform`, a pending request, a different reviewer from submitter, current partner compliance, active country and transport mode, 1–5 private evidence files owned by the submitter, and a review note of at least 10 characters. Rejection requires a reason. Hazardous-goods and refrigerated capabilities are explicitly blocked from standard approval until specialized evidence controls exist. The function validates capability validity and maximum-weight bounds, then updates verification/active state and writes an audit event.

### Important limitations
- Evidence is verified for path, storage existence and ownership, not issuer authenticity or registry validity.
- Evidence paths are not typed by document category; structured issuer, document number, issue/expiry dates, asset identity and independent verification results are not required.
- Capability approval records the review decision and rationale, but no structured per-document verification outcome.
- Capability effective_from can be future-dated; this is not necessarily unsafe because the capability coverage helper checks effective_from <= now before use, but the approval UI must clearly show that the approved capability is not yet operational.
- Capability scope includes country, optional free-text region, mode, service type and max weight. Free-text region matching in the shipment coverage helper is case-insensitive text matching, not a canonical region ID; spelling/alias variations can cause false negatives and inconsistent coverage interpretation.

## 2. Service-area submission and approval

### Submission
`public.krim_partner_submit_service_area(...)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

It derives the submitter from `auth.uid()`, requires `partner.manage`, active registered-business organization and current compliance. It accepts country, market or location scope, validates that the selected scope exists and is active, checks supported service type and optional active mode, rejects backdated start dates and invalid end-before-start dates, requires 1–5 private evidence files owned by the submitter, blocks duplicate pending requests, and inserts a draft/pending-review record with an audit event.

### Review
`public.krim_admin_review_partner_service_area(...)` requires AAL2, `admin.platform`, independent reviewer, reason, pending state, active registered-business partner/compliance, active country, approved current country operating pack, consistent active market/location, active mode where specified, private evidence owned by submitter, and an active verified capability matching organization, service type, country and transport mode. It records reviewer and reason and changes the row to active or closed.

### Date-control gap
The submission function validates the effective window, but the review function does not re-check that `effective_from <= now()` and `effective_until IS NULL OR effective_until > now()` at the moment of approval. A request can therefore be approved while its start date is still in the future or its end date has passed since submission. Downstream consumers may apply their own date filters, but the review RPC should reject expired windows and represent future-approved areas as scheduled rather than active.

### Scope semantics gap
A service area may be submitted at country, market or location level. Review validates country/market/location consistency, but the downstream use of the service-area record must consistently interpret the selected coverage_type and scope ID. Do not treat country-level approval as proof of every city, warehouse or lane's operational readiness.

## 3. Permissions and row-level access

Both `krim_partner_capabilities` and `krim_partner_service_areas`:
- have RLS enabled;
- deny anon table access;
- grant authenticated SELECT only, scoped to organization access;
- do not grant authenticated direct INSERT/UPDATE/DELETE;
- grant service_role full table privileges.

This is a sound baseline against partner self-editing verification state through direct table writes. Service-role access remains privileged and must be limited to audited backend workflows.

## 4. Route and shipment coverage logic

The private shipment capability helper checks:
- active origin/destination locations and countries;
- active requested transport mode;
- verified, active, currently effective capability for the same mode and both origin and destination countries;
- maximum weight;
- optional region string matching.

The leg-specific helper performs analogous checks using the leg's exact mode and origin/destination. These helpers are stronger than a simple country-only match, but they do not by themselves prove an active service-area approval or an actual operational lane/capacity reservation. The complete route gate must require all applicable layers independently: verified capability, active service area, active lane, resource approval, and exact capacity reservation.

## 5. Production data

| Dataset | Total | Active/verified | Pending |
|---|---:|---:|---:|
| Partner capabilities | 1 | 0 | 1 |
| Partner service areas | 0 | 0 | 0 |

No partner has an approved capability or active service-area record in production at this audit snapshot.

## 6. Remediation and release gates

1. Re-check service-area effective dates inside the approval transaction; future starts should become scheduled, not active; expired requests must be rejected or resubmitted.
2. Use canonical region identifiers instead of free-text region matching; maintain country/region alias normalization.
3. Require typed capability/service-area evidence and structured issuer, reference, issue/expiry, asset and verification fields.
4. Revalidate evidence expiry/revocation before resource publication, capacity reservation and dispatch.
5. Enforce exact scope semantics in every consumer: country, market, location, mode, service type and effective window.
6. Keep hazardous-goods and cold-chain approval blocked until jurisdiction-specific permits, equipment, temperature-range and calibration workflows are implemented and tested.
7. Add negative tests for foreign organization IDs, inactive membership, missing permission, expired country/market/mode, mismatched service type/mode/country, self-approval, AAL1 reviewer, invalid/missing evidence, future/expired windows, and country-level approval incorrectly used as a location/lane guarantee.
8. Trace all service_role callers and verify every privileged mutation creates immutable/auditable actor evidence.

## Limitations

Static inspection only. No live capability/service-area submissions, review actions, cross-tenant access tests, external issuer checks, or route execution tests were performed. No SQL, data, RLS, storage or deployment changes were made.
