# KRIM P0 — Partner capacity resource registration and independent review audit
**Date:** 2026-12-01  
**Environment:** Production Supabase live function definitions, RLS/grants, storage policies, triggers, constraints and aggregate counts  
**Change status:** Documentation only. No database, permissions, data or deployment changes.

## Executive assessment

The resource registration and approval workflow has a meaningful separation of duties and is materially safer than direct partner table writes:
- partner registration derives the submitter from `auth.uid()`, checks active organization membership, `partner.manage`, current compliance and an individually verified capability;
- evidence must be uploaded by that user to the private partner-verification bucket under the partner/user path;
- resources are created in `pending_review` and availability in `unavailable`;
- direct authenticated table INSERT/UPDATE/DELETE is not granted;
- an AAL2 platform administrator with `admin.platform` must approve/reject and cannot approve their own submission;
- publication trigger independently checks the active lane, origin, mode, approved capability, current compliance and active approved service area.

No resource or availability records currently exist in production.

The main remaining issue is evidentiary quality: the system verifies that one or more private files exist at expected paths and are owned by the submitter, but the database workflow does not itself establish that the uploaded evidence is genuine, current, relevant to the specific physical asset, or independently checked against an issuer/registry. Human review may perform those checks, but the workflow does not enforce structured evidence types or record issuer-validation results.

## 1. Partner resource registration

`public.krim_partner_register_capacity_resource(...)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

The function:
- requires `auth.uid()`;
- verifies an active organization membership and `partner.manage`;
- limits organization types to partner/carrier/forwarder/logistics provider/warehouse roles;
- requires current partner compliance;
- limits resource types to vehicle, equipment, warehouse, handling, container or other;
- validates positive finite capacity, unit, active transport mode/location and future availability window;
- requires an active individually verified capability for the selected mode and location country;
- requires 1–5 unique supporting document paths;
- checks each document path follows the organization/user/capacity UUID filename convention, exists in `krim-partner-verification`, and is owned by the authenticated submitter;
- inserts resource as `pending_review` and availability as `unavailable`.

The lane-specific wrapper also checks the lane is active and matches the resource origin and transport mode, then attaches the lane to the new availability record.

The base registration function permits an availability without a lane, but the later publication trigger rejects any attempt to make it available until an active matching lane is attached. This is fail-closed, although the public workflow should prefer the lane-specific registration path to avoid submissions that cannot be approved as-is.

## 2. Independent review and publication

`public.krim_admin_review_capacity_resource(bigint,text,text)` is SECURITY DEFINER; authenticated and service_role can execute; anon cannot.

It enforces:
- authenticated actor;
- AAL2 MFA;
- `admin.platform` permission;
- explicit approved/rejected decision and 5–1000 character reason;
- row locks on resource, organization and associated availability;
- pending-review state only;
- at least one associated availability row;
- for approval, a non-null submitter different from reviewer;
- current partner compliance and eligible organization type;
- separately verified active capability for the resource transport mode;
- at least one future availability window;
- one or more evidence paths in resource metadata;
- each evidence path matches the organization/submitter capacity-file convention, exists in the private bucket and is owned by the submitter.

Approval marks the resource available/verified and updates its associated availability rows. Rejection marks the resource rejected and availability unavailable. Both outcomes create an audit event with previous and new state and reviewer reason.

A BEFORE trigger independently blocks a resource becoming available/verified unless metadata includes distinct submitter and reviewer UUIDs. Another BEFORE trigger blocks availability publication unless the resource is approved, the lane is active, origin/mode match, and the partner has a current verified capability plus an active approved service area.

## 3. Table access and storage protections

For both `krim_capacity_resources` and `krim_partner_capacity_availability`:
- RLS is enabled.
- anon has no SELECT/INSERT/UPDATE/DELETE grants.
- authenticated has SELECT only, scoped by organization access.
- authenticated has no direct INSERT/UPDATE/DELETE grants.
- service_role has full table privileges (expected privileged server role; must remain confined to trusted backend paths).

The `krim-partner-verification` bucket is private, has a 10 MiB file-size limit and permits PDF, JPEG and PNG. Storage policies scope partner upload/read to the partner organization and submitter path; AAL2 platform administrators can read partner verification evidence. An unlinked-capacity-evidence cleanup policy is limited to the authenticated user's own user-path and files not referenced by resource/organization metadata.

These policies were statically inspected; no signed URL or cross-tenant access tests were executed.

## 4. Remaining assurance gaps

1. **Evidence is not independently validated by the database.** Presence, path and ownership do not prove authenticity, issuer validity, current validity or that the document belongs to the actual vehicle/equipment/warehouse asset.
2. **Evidence is untyped.** Registration accepts 1–5 files without requiring document categories such as registration/ownership, insurance, fitness, inspection, equipment certificate, warehouse licence or calibration.
3. **No structured evidence expiry/issuer fields are required.** A reviewer reason is recorded, but the workflow does not require per-document issuer, document number, issue/expiry dates, verification method or verification outcome.
4. **Base registration without a lane is a dead-end until lane attachment.** The lane-aware path should be the standard user-facing path.
5. **Service-role direct write remains powerful.** No public-facing route should expose service-role writes; trace the backend caller chain and keep audit trails mandatory.
6. **No live records exist.** End-to-end reviewer experience, document viewing, reviewer separation and storage access have not been exercised against actual submissions.

## 5. P0/P1 remediation and test gates

- Keep the submitter/reviewer separation, AAL2 and admin permission checks.
- Require typed evidence categories by resource type and transport mode.
- Store structured evidence metadata: issuer, document reference, issue date, expiry date, owner/asset identity, review method, reviewer outcome and verification timestamp.
- Add explicit expiry/revocation rechecks before publication and again before capacity reservation/dispatch.
- Provide a lane-aware registration workflow as the only normal partner UI path; make the base function internal or require lane ID.
- Validate resource/availability capacity and unit equality at publication, not only later at reservation time.
- Restrict service-role resource writes to audited backend services and monitor them.
- Add negative tests: self-approval, AAL1 review, missing/foreign organization membership, missing capability, expired capability, inactive organization, wrong lane/mode/origin, unowned evidence, wrong bucket/path, absent file, rejected resource publication, stale documents, and cross-organization reads.
- Perform a real reviewer usability test and storage access test before onboarding partners.

## 6. Current production data

| Table | Total | Approved/available | Pending/unavailable |
|---|---:|---:|---:|
| `krim_capacity_resources` | 0 | 0 | 0 |
| `krim_partner_capacity_availability` | 0 | 0 | 0 |

No live capacity inventory has been verified or published.

## Limitations

- Static SQL/catalog and storage-policy review only.
- No live partner submission, admin review, signed URL or RLS penetration test.
- No external issuer/registry verification performed.
- No database, RLS, storage, data or deployment changes made.
