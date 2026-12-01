# KRIM P0 — Partner organization identity and compliance lifecycle audit
**Date:** 2026-12-01  
**Environment:** Production live PostgreSQL functions, triggers, RLS/grants and aggregate record counts  
**Change status:** Documentation only. No production or staging mutations.

## Executive result

The partner onboarding lifecycle has several valuable safeguards: AAL2 platform-admin review, private document storage, independent compliance reviewer checks, typed baseline compliance evidence, time-bounded compliance clearance, and a central helper that requires the latest compliance review to remain valid.

The audit also identified a high-priority verification-review consistency issue and important evidence/expiry gaps. Production currently contains 14 organizations, one open partner verification case, zero compliance evidence rows and zero compliance reviews. No organization is currently verified, compliant or approved/active as a partner in the inspected snapshot.

## 1. Business identity verification

`public.krim_admin_review_partner_verification(bigint,text,text)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot. It requires:
- authenticated user, AAL2 and `admin.platform`;
- a case in open/in_review/pending_information state;
- registered-business account mode and eligible logistics organization type;
- active organization;
- required business identity metadata: authority ID, country, operating country, operational category, registered address and city;
- at least one document path;
- every document path to follow the organization/submitter path pattern, exist in the private partner-verification bucket and be owned by the original submitter.

Approval marks the case approved and organization verified/approved, but deliberately sets compliance to pending and onboarding to submitted. Rejection restricts the organization, marks verification rejected and compliance non-compliant. This separation is appropriate: identity approval alone does not clear compliance or activate commercial operations.

### Review separation finding — needs remediation

A BEFORE UPDATE trigger on `krim_partner_verification_cases` blocks the case submitter from changing the decision/status themselves. However, the review RPC obtains the submitter UUID from `organizations.partner_metadata.submitted_by` but does not compare that UUID directly with the reviewer. The trigger instead checks `verification_cases.submitted_by`.

If these two submitter fields ever diverge, the function's organization-level submitter identity and the trigger's case-level submitter identity can disagree. This is a consistency gap, not evidence that it has been exploited. Remediation: enforce one canonical submitter identity and explicitly reject reviewer = case.submitter OR organization.metadata.submitter; preferably remove the duplicated identity source after safe reconciliation.

The function locks the verification case row but not the organization row in its initial joined SELECT. It later updates the organization. Review concurrency and concurrent organization state changes should be tested; lock the organization row consistently with the review transaction.

## 2. Compliance evidence submission

`public.krim_partner_submit_compliance_evidence(bigint,jsonb,text)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

It requires:
- active, registered-business, identity-verified partner organization;
- active partner manager permission;
- exactly four unique baseline categories: business registration, tax registration, operating authority, insurance liability;
- each uploaded file to use a category-specific organization/user path;
- file to exist in private storage and match owner, MIME type and size;
- PDF/JPEG/PNG, 1–10 MiB;
- a declaration of at least 30 characters.

It supports a not-applicable declaration with a substantial rationale and no file. New submission marks previous evidence rows non-current and records new evidence plus an audit event.

The compliance reviewer has a BEFORE INSERT trigger requiring the recorded reviewer to match auth.uid() and forbidding a reviewer who submitted any current evidence for that organization. This is a meaningful independent-review safeguard.

## 3. Compliance review and expiry

`public.krim_admin_review_partner_compliance(...)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

It requires AAL2 and `admin.platform`, a reviewer rationale, exactly four distinct baseline checks, a valid approval expiry within the next 365 days, an active registered-business organization already identity-verified, and the four evidence categories. For verified checks, it matches the evidence record to the storage object, owner, MIME type, size and exact category path. Approval cannot proceed with pending/rejected checks; not-applicable decisions need rationale.

The private helper `krim_partner_compliance_is_current(org_id)` checks the latest review only and returns true only when:
- organization is active, registered business, identity verified;
- compliance status is compliant;
- lifecycle is approved/active;
- latest review status is approved;
- latest review has a non-null valid_until in the future.

This is a strong centralized expiry gate. It means an expired latest approval fails closed even if an older approval remains valid.

### Remaining compliance gaps

- The evidence table records category, path, file name, MIME, size, submitter and declaration, but does not provide first-class issuer, registration/reference number, issue date, expiry date, asset/holder identity or independent registry verification fields.
- The compliance review expiry is a single review-level date; it does not automatically derive from the earliest expiry among individual licences, insurance or authority documents. Reviewers must ensure the review validity never exceeds any underlying document expiry.
- The review function requires a current evidence record and matching storage object, but file presence does not prove issuer authenticity or continuing legal validity.
- Service-role has full write access to organization and compliance tables; those calls must remain restricted to trusted backend code and preserve actor/reason/audit provenance.

## 4. RLS and grants

For `krim_organizations` and `krim_compliance_checks`:
- RLS is enabled.
- anon has no table privileges.
- authenticated has SELECT only; organization reads are scoped to active members or AAL2 platform admins.
- service_role has full privileges.

The compliance evidence/review and verification-case tables have dedicated independent-review trigger guards. Their full grants and RLS policies should be included in the next focused table-by-table ACL review before production onboarding. No direct authenticated organization writes were found in the inspected grants.

## 5. Production inventory

| Dataset | Total | Relevant status |
|---|---:|---:|
| Organizations | 14 | 0 verified; 0 compliant; 0 approved/active partners |
| Partner verification cases | 1 | 1 open; 0 approved; 0 rejected |
| Compliance evidence | 0 | No submissions |
| Compliance reviews | 0 | No reviews |

Counts are aggregate only; no personal or business document contents were accessed.

## 6. P0/P1 remediation and release gates

1. Make case-level `submitted_by` the canonical submitter identity; explicitly compare reviewer against both case and organization submitter before any decision.
2. Lock both verification case and organization rows in a consistent order; test concurrent state changes and double review.
3. Add structured document issuer/reference/issue/expiry/holder fields and a recorded independent verification method/outcome.
4. Cap compliance review `valid_until` at the earliest underlying mandatory document expiry; schedule reminders and automatic suspension/review when evidence expires or is revoked.
5. Revalidate organization status, latest verification case and current compliance immediately before capability approval, service-area approval, resource approval, reservation and dispatch.
6. Require auditable actor identity for all service-role mutations; no public client may possess service-role credentials.
7. Negative tests: case submitter self-approval; organization metadata submitter mismatch; reviewer mismatch; AAL1; missing/foreign organization; inactive organization; missing authority fields; missing/foreign/removed evidence; wrong MIME/size; duplicate/missing check categories; expired review; future expiry beyond 365 days; stale evidence after replacement; concurrent review and organization suspension.
8. Run an end-to-end partner onboarding test using synthetic test documents and a separate reviewer account before real partner onboarding.

## Limitations

Static catalog/function/trigger/RLS/grant inspection and aggregate counts only. No partner case was reviewed or changed, no document bytes were read, no external registry was queried, and no dynamic authorization or concurrency tests were executed. No production or staging changes were made.
