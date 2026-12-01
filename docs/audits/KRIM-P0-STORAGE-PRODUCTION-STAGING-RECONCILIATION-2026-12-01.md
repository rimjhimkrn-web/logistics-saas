# KRIM P0 — Production/Staging Storage and Evidence Reconciliation

Date: 2026-12-01

## Executive result

**Storage recovery certification: NO-GO.** The live inventory is complete for bucket metadata, object counts, Storage RLS policy definitions and the relevant migration-ledger entries. No object data was accessed and no storage configuration was changed.

| Item | Production | Staging |
|---|---:|---:|
| Private buckets | 5 | 2 |
| Public buckets | 0 | 0 |
| Objects | 0 | 0 |
| Storage objects bytes | 0 | 0 |
| storage.objects RLS | enabled | enabled |
| storage.objects FORCE RLS | no | no |
| storage.objects policies | 26 | 5 |

All bucket and object counts were read from live Storage metadata. No filenames, object contents, signed URLs, or user evidence were retrieved.

## 1. Bucket inventory

All buckets are private.

| Bucket | Production | Staging | Production configuration |
|---|---|---|---|
| `krim-driver-evidence` | Present | Present | 10 MiB; JPEG, PNG, WebP, PDF |
| `krim-driver-verification` | Present | Missing | 10 MiB; JPEG, PNG, WebP, PDF |
| `krim-partner-verification` | Present | Present | 10 MiB; PDF, JPEG, PNG |
| `krim-warehouse-evidence` | Present | Missing | 10 MiB; JPEG, PNG, PDF |
| `pod-documents` | Present | Missing | No bucket-level size or MIME restriction |

The two shared buckets have matching privacy, size and MIME configuration. Production-only buckets are not automatically defects: they correspond to separate verification/evidence workflows. But staging cannot fully exercise those workflows without their intended bucket configuration.

Object count is zero in every Production and Staging bucket. This is consistent with the earlier inventory and means there is no live object corpus to migrate or restore in this pass.

## 2. Policy comparison

- Production has 26 authenticated Storage object policies; Staging has 5.
- No anon-specific Storage object policy was found in either environment.
- Both environments enable RLS on `storage.objects` and `storage.buckets`; neither forces RLS.
- Production `pod-documents` has no bucket-specific policy. It is private and empty.
- Production has detailed driver verification, warehouse, customs, claims, partner, driver evidence and verified-POD customer-read policies.
- Staging has a smaller, newer set of policies for driver evidence and partner verification.

### Confirmed policy-strength difference: partner verification uploads

Staging has an additional restrictive policy:
`krim_partner_verification_upload_require_aal2`.

The live `pg_policy.polpermissive` value is false, so this is a restrictive policy and combines with the permissive upload policy to require AAL2 for partner-verification object uploads.

Production does not have this restrictive AAL2 upload policy. Its partner-verification upload policy checks uploader identity, active organization membership/status and allowed organization type, but the storage policy itself does not require AAL2.

This is a **confirmed Production/Staging policy difference**, not proof of an exploitable incident. It is a P1 hardening candidate that needs an explicit decision on whether AAL2 is required for partner document upload. Do not copy the staging policy blindly: validate all partner upload clients, MFA enrollment/readiness, service-role workflows and intended user experience first.

### Other policy differences

- Staging driver-evidence upload policy additionally binds the driver assignment to the exact accepted/active partner assignment, shipment and leg. Production's corresponding policy binds to the driver assignment/user and active membership but does not include the same explicit partner-assignment identity join in the storage policy. The canonical POD RPC separately performs stronger identity checks. Reconcile this defense-in-depth difference before promotion.
- Staging driver-evidence read policy includes AAL2 platform-admin access in the same policy expression; Production uses a separate AAL2 admin-preview policy. These are structurally different but may be behaviorally equivalent for the reviewed path.
- Production contains additional customs, claims, warehouse, driver-verification and customer-verified-POD policies because it has corresponding bucket/workflow scope. Staging lacks those buckets and policies; this is not a reason to delete production controls.

## 3. Legacy POD bucket

Production `pod-documents` is private, empty, has no bucket-level size/MIME limits, and currently has no bucket-specific Storage policies.

The main-branch migration source includes:
- `20261105071000_retire_legacy_pod_documents_bucket_policies.sql`: removes three legacy policies on `storage.objects`.
- `20261105072000_retire_legacy_shipment_pod_document_policies.sql`: removes legacy table policies and revokes anon/authenticated privileges on the legacy `shipment_pod_documents` table.

The current Production migration ledger records the first policy-retirement migration as version `20261105062612`, with a different timestamp from the current main filename. The second migration is not listed under the storage-related Production ledger results. The live state and source/ledger mismatch require migration crosswalk reconciliation; do not infer that the exact current main files were applied.

The canonical delivery path uses `krim-driver-evidence` plus `krim_pod_records`. The legacy bucket should remain private and unused while dependencies are traced. Do not delete it or recreate its old policies.

## 4. Migration lineage drift

Production ledger includes storage-related versions such as:
- `20261105062612` `retire_legacy_pod_documents_bucket_policies`
- `20261105063932` `harden_warehouse_evidence_registration`
- `20261105063941` `harden_warehouse_evidence_ownership_and_cleanup`
- `20261105151615` `align_partner_evidence_storage_org_types`
- `20261106062414` `require_active_org_for_verification_storage`
- `20261106062511` `tighten_driver_evidence_storage_membership`
- `20261115092520` `restrict_partner_verification_case_mutations_to_aal2_rpc`
- `20261115092612` `bind_partner_verification_approval_to_evidence_owner`
- `20261115092858` `harden_driver_verification_evidence_ownership`

Staging ledger instead includes:
- `20261126182447` `phase00_provision_private_driver_evidence_storage`
- `20261127050628` `phase00_make_partner_storage_mfa_policy_restrictive`
- `20261127051703` `phase00_restrict_partner_verification_document_reads`
- `20261127064338` `phase00_harden_partner_verification_admin_read_rpc`

The exact version sets and migration names diverge. Staging contains policy hardening absent from Production, while Production has additional buckets and policy families absent from Staging. Do not replay either ledger's SQL into the other environment without recovering exact applied source and validating dependencies.

## 5. Repository and workflow dependency review

Main contains source migrations for driver verification, partner verification, warehouse evidence and retirement of legacy POD storage. The live Production state is consistent with the presence of these workflow families.

A historical Storage security review dated 2026-11-16 records that explicit signed-URL helper searches did not find direct SDK helpers, but it correctly treats this as incomplete evidence: dynamically invoked SDK paths, Edge Functions and privileged service-role code may still issue signed URLs.

This pass did not test signed URL creation, expiry, revocation, cache headers, CDN behavior, download endpoints or service-role access. Those remain unverified.

## 6. Risks and required remediation

### P1 — AAL2 partner upload policy not present in Production
Decide and document whether partner-verification uploads require AAL2. If yes, prepare a reviewed Production migration that adds a restrictive policy only after staging tests confirm legitimate partner uploads and admin/service-role behavior. Do not apply it during this audit.

### P1 — Driver evidence storage policy identity parity
Compare the live Production upload policy with Staging's exact partner-assignment/shipment/leg join and test all canonical driver upload flows. Preserve the canonical POD RPC checks. Do not change policies until migration lineage and client behavior are reconciled.

### P1 — Staging missing three Production buckets
Before calling Staging a faithful rehearsal environment, decide which workflows need:
- `krim-driver-verification`
- `krim-warehouse-evidence`
- `pod-documents` (likely retired legacy; do not recreate without a live consumer)

For the first two, reconstruct intended bucket definitions from source and current production metadata, then create a staging-only proposal and tests. Never copy production object data. The legacy bucket should remain absent from staging unless a verified dependency proves otherwise.

### P1 — Signed URL lifecycle unverified
Inventory all browser, Edge Function and server-side evidence download/preview routes. Confirm authorization before URL issuance, shortest practical expiry, no URL persistence/logging, private/no-store cache behavior, and denial after expiry or cross-tenant access.

### P2 — Storage SQL privilege review
Review `storage.objects` and `storage.buckets` grants with Supabase's supported Storage API behavior. Do not revoke provider-managed grants ad hoc; row policies currently supply the primary access boundary.

### P2 — End-to-end evidence tests
Create synthetic staging-only identities and test anonymous, wrong-tenant, wrong-user, wrong-assignment, stale-membership, AAL1/AAL2, expired URL, orphan cleanup, linked-file replacement, MIME/size and revoked access scenarios. No such runtime tests were run in this pass.

## 7. Change record and gate

- Read-only SQL catalog and metadata queries in both environments.
- No storage objects read, uploaded, downloaded, signed, overwritten or deleted.
- No bucket, policy, grant, RLS, function or database changes.
- No production-to-staging object copy.
- No deployment or migration application.

**Decision: NO-GO for Storage/evidence certification and Staging restore rehearsal.** The metadata inventory is complete, but bucket parity, policy parity, AAL2 upload enforcement, driver assignment identity parity, signed-link behavior and actual access tests remain open.
