# KRIM P0 — Staging Backup Scope and Storage/Edge-Function Reconciliation

**Date:** 2026-12-01  
**Method:** read-only catalog/Storage metadata queries and Supabase project function inventory. No object bytes, secret values, customer content or database row payloads were retrieved.

## 1. Storage bucket inventory

Production has five private buckets; the metadata inventory reports zero objects and zero bytes in each:

| Production bucket | Public | Objects |
|---|---:|---:|
| `krim-driver-evidence` | No | 0 |
| `krim-driver-verification` | No | 0 |
| `krim-partner-verification` | No | 0 |
| `krim-warehouse-evidence` | No | 0 |
| `pod-documents` | No | 0 |

Staging currently has two private buckets, also zero objects/bytes:

| Staging bucket | Public | Objects |
|---|---:|---:|
| `krim-driver-evidence` | No | 0 |
| `krim-partner-verification` | No | 0 |

Staging therefore lacks three production bucket definitions: `krim-driver-verification`, `krim-warehouse-evidence` and `pod-documents`. This is environment drift, not a reason to copy them automatically. Their creation and policies must be separately reconciled with the desired staging environment.

Storage object bytes are not included in PostgreSQL logical backups. Although both environments currently report zero objects, this inventory must be repeated immediately before any migration because a new upload would change the backup requirement.

## 2. Staging Edge Function inventory

Six functions are deployed in staging:

| Function | Version | JWT verification |
|---|---:|---:|
| `krim-phase00-provision-test-organizations` | 3 | On |
| `krim-phase00-test-user-invites` | 4 | On |
| `owner-testing-authorize` | 6 | On |
| `global-admin-control` | 3 | On |
| `krim-public-contact-inquiry` | 1 | Off |
| `krim-resend-email-worker` | 2 | Off |

JWT verification disabled for public contact intake and the email worker is not, by itself, proof of unsafe exposure; each function must enforce its own consent/rate-limit or cron/admin authorization as applicable. Function source and configuration are not included in a PostgreSQL dump. The Git repository and deployed function versions must be reconciled separately. Provider secrets are not exportable as ordinary source and must be inventoried/rotated through the platform's secret-management process; never place their values in the backup artifact or Git.

## 3. Backup workflow scope correction

The manual encrypted logical backup workflow protects PostgreSQL database state only. It includes database metadata such as `storage.buckets`, `storage.objects` rows, policies and functions in database schemas as captured by `pg_dump`, but it does **not** include the actual bytes stored by the Storage API, deployed Edge Function bundles, Edge Function secrets, GitHub Actions secrets, or external provider credentials.

Because staging has zero Storage objects at this snapshot, there are currently no Storage object bytes to export. This is a point-in-time observation, not a standing guarantee.

## 4. Required pre-migration backup package

Before a live staging migration, the owner must have:

1. Encrypted PostgreSQL logical dump with checksum and successful integrity round-trip.
2. A restore rehearsal into a disposable compatible PostgreSQL/Supabase environment; archive listing alone is not a restore test.
3. Fresh Storage bucket/object inventory; if any objects exist, a separate authenticated export of object bytes plus metadata/ownership/policy manifest and checksum.
4. Source-controlled Edge Function source and a deployment inventory matching deployed function slugs/versions/hashes.
5. Separate inventory of required secret *names* and owners, without secret values; plan to re-enter secrets securely in the restored environment.
6. A verified copy stored outside the short-lived GitHub Actions artifact retention window.

## 5. Decision

Storage object inventory is zero in both environments at the inspection time. Staging is missing three production bucket definitions. Six staging Edge Functions are deployed and require source/version reconciliation.

**Backup workflow remains unrun; no backup artifact exists. Full recovery package is incomplete. Live staging migration remains NO-GO.** No buckets, policies, functions, secrets, database rows or schema objects were changed.