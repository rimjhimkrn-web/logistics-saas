# Partner verification storage and submission remediation — 2026-11-29

Status: **pending controlled database remediation; no database changes applied**

Scope: `krim-partner-verification` bucket, partner onboarding browser flow, storage RLS, and `krim_submit_partner_onboarding_global_multi_v1` / `krim_submit_partner_onboarding_global_v2`.

## Read-only live inspection

The same read-only SQL inspection was run against staging (`qrpcivhdxobiaofppbkl`) and production (`ebltviniygljwwseplph`).

Both projects report:
- Bucket `krim-partner-verification` exists and is private (`public=false`).
- Bucket-level maximum size is 10 MiB.
- Allowed MIME types are `application/pdf`, `image/jpeg`, and `image/png`.
- The frontend's 10 MiB and MIME allow-list matches the bucket configuration.
- Uploads use random object names, the `{organization_id}/{auth.uid()}/{uuid}.{extension}` folder convention, and `upsert:false`.

### Confirmed policy gaps

1. **Staging AAL2 upload policy is not conjunctive.** Staging has two permissive INSERT policies: one checks organization membership and folder ownership; the other checks AAL2 only. PostgreSQL permissive policies are OR-combined, so the second policy does not add an AAL2 requirement to the first. A user who passes the membership policy may still pass the combined INSERT policy at AAL1.
2. **Production lacks the separate AAL2 INSERT policy entirely.** Production's partner verification INSERT policy checks organization membership and folder path but not AAL2.
3. **No DELETE policy was found for the onboarding path** `{organization_id}/{auth.uid()}/{uuid}.{extension}` in either environment. The existing DELETE policies target other workflows (customs, claims, capacity evidence, and service-area evidence). Browser-side cleanup of failed onboarding uploads is therefore not currently supported by the inspected policies.
4. **Partner type matching is inconsistent.** The browser can test the two organization-type fields independently, while the database submission function and storage policies use `lower(coalesce(organization_type_code, organization_type))`. This can cause the page to consider an organization eligible while the server rejects it when the non-null type code is not recognized.
5. **Server-side path validation is split across two functions.** The multi-category wrapper validates the first document path, then delegates to the v2 function. The v2 function validates one or two paths, requires the expected organization/user folder pattern and checks that each object exists in the private bucket. Preserve this validation and add explicit storage-object owner validation in a reviewed database change.

## Frontend handling in this PR

- Client-side validation remains a usability guard only; bucket limits and RLS remain authoritative.
- If the database submission fails after upload, the page now tells the partner that files remain private and unsubmitted, records their object paths in session storage for the current browser session, and permits retry instead of trapping the user behind a DELETE policy that does not exist.
- It does **not** claim the files were deleted or submitted.
- Unsubmitted files require a privileged, audited cleanup process until a narrowly scoped DELETE policy or server-side cleanup workflow is reviewed and deployed.

## Required database remediation (do not apply until migration provenance is reconciled)

1. Replace the staging/production partner upload INSERT policy with a **single conjunctive policy** (or a carefully designed restrictive policy) that requires all of:
   - bucket id is `krim-partner-verification`;
   - path first segment is the member's active partner organization id;
   - path second segment is `auth.uid()`;
   - organization is active and of an accepted partner type;
   - JWT AAL is `aal2`;
   - the organization membership and any required permission are valid.
2. Make organization-type matching consistent across browser, wrapper RPC, delegated RPC, and storage SELECT/INSERT policies. Prefer a canonical field or explicitly validated fallback; contradictory non-null fields should fail closed rather than be accepted inconsistently.
3. Add a narrowly scoped cleanup mechanism for unsubmitted onboarding uploads only. It must require the authenticated owner, exact organization membership, AAL2, expected path shape, and proof that the object path is not referenced by any submitted verification case or organization metadata. Do not grant broad bucket DELETE.
4. Add server-side verification that each referenced storage object is owned by the authenticated user, belongs to the same organization, is in the expected folder, and has an allowed MIME type/size. Keep the existing 1–2 document limit and private-bucket requirement.
5. Confirm function EXECUTE grants and SECURITY DEFINER authorization checks; retain an empty/locked search_path and explicit `auth.uid()` checks.
6. Test with synthetic accounts: AAL1 upload denied, AAL2 active partner upload accepted, inactive membership denied, non-partner organization denied, cross-organization path denied, cross-user path denied, wrong MIME/oversize denied, submitted-file deletion denied, and unreferenced owned temporary-file cleanup allowed.
7. Verify both environments independently before any production rollout.

## Release restrictions

- No storage policy, bucket, function, table, or database changes were made by this inspection.
- Do not run `supabase db push`, apply ad-hoc DDL, rewrite migration history, or bypass the migration-provenance reconciliation.
- Keep PR #253 draft. The successful GitHub smoke/static checks are not proof of authenticated storage or RLS behavior.
