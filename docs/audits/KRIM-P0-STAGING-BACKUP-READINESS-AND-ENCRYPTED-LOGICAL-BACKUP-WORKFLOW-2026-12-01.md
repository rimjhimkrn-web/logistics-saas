# KRIM P0 — Staging Backup Readiness and Encrypted Logical Backup Workflow

**Date:** 2026-12-01  
**Staging project:** `qrpcivhdxobiaofppbkl` — active healthy, PostgreSQL 17.11.0.018.  
**Supabase organization plan:** Free.

## 1. Backup readiness finding

Supabase's current Database Backups documentation states that automatic daily backups are provided for Pro, Team and Enterprise projects. Free-tier projects are advised to regularly export data using the Supabase CLI `db dump` command and maintain off-site backups. The KRIM staging project belongs to a Free-plan organization; therefore an automatic daily Supabase backup must not be assumed.

Supabase also documents that database backups do not include the bytes of objects stored through the Storage API. Storage object files and external Edge Function source/configuration require separate protection.

## 2. Manual encrypted backup workflow added

Added `.github/workflows/krim-staging-encrypted-logical-backup.yml`.

Safety design:
- `workflow_dispatch` only; no automatic execution on push or pull request.
- Requires repository secrets `KRIM_STAGING_DB_URL` and `KRIM_STAGING_BACKUP_PASSPHRASE` (minimum 24 characters).
- Validates that the PostgreSQL URI identifies the exact staging project ref `qrpcivhdxobiaofppbkl` before connecting; refuses a production URI.
- Uses PostgreSQL 17 `pg_dump` in custom archive format, `--no-owner`, `--no-acl`, compression, and enforced TLS.
- Uses GPG symmetric AES-256 with integrity protection; decrypts to a temporary file and byte-compares against the original dump before accepting the backup.
- Uploads only encrypted archive, SHA-256 checksum and a metadata-only manifest; artifact retention is 7 days.
- Temporary plaintext files are permission-restricted and removed by cleanup; no plaintext SQL/dump is uploaded or logged.

The backup contains the database contents, which may include personal or commercially sensitive records. Keep the passphrase private and store the downloaded encrypted artifact in an access-controlled location. Do not paste the URI, passphrase, decrypted dump or row data into chat/issues.

## 3. Limitations

- The workflow has been added but has **not** been run. No backup artifact exists yet.
- A successful dump and GPG round-trip verifies archive creation/integrity, not a full restore. A restore rehearsal into a separate disposable Supabase-compatible PostgreSQL environment is still required before a live staging migration.
- The logical database dump does not include Storage API object bytes, external Edge Function source files, provider secrets, GitHub secrets, or a guaranteed restorable set of custom-role passwords/ACLs.
- The artifact expires after 7 days. Download and retain the encrypted artifact securely before any approved migration; verify checksum after download.

## 4. Decision

**Backup prerequisite is not yet satisfied.** The workflow is prepared; the owner must configure the two repository secrets and manually run it. Then inspect the run, download the encrypted artifact, store it securely and arrange a restore test.

No database export was executed in this task. No staging or production data, schema, grants, RLS, sequences, market activation, bookings, payments, refunds or settlements were changed.