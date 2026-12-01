# KRIM P0 — Encrypted staging logical-backup workflow review
Date: 2026-12-01

## Scope
Read-only source review of `.github/workflows/krim-staging-encrypted-logical-backup.yml` on the active PR branch. No workflow dispatch, secret access, database connection, backup creation, restore, or live change was performed.

## Result: NOT YET CERTIFIED AS A RECOVERY BACKUP

The workflow has useful safeguards:
- Manual-only `workflow_dispatch`.
- Read-only GitHub contents permission.
- Required staging database URL and passphrase; passphrase minimum length 24.
- URI format and staging project-reference check before connection.
- PostgreSQL 17 client, SSL required.
- Custom-format `pg_dump`, encrypted with GPG AES-256.
- Decrypt-and-byte-compare verification before artifact upload.
- Plaintext dump removed before artifact upload; artifact retention seven days.
- Manifest explicitly states that Storage object bytes and Edge Function source/secrets are excluded.

However, the following recovery gaps must be closed before calling this a verified full recovery package:

1. **No restore rehearsal.** The workflow verifies that GPG can decrypt the archive byte-for-byte; it does not prove PostgreSQL can restore it. A separate isolated restore job is required.
2. **Roles and grants are omitted.** `pg_dump` is database-scoped; `--no-owner --no-acl` intentionally omits ownership and ACL restoration. Supabase-managed roles/platform grants must be inventoried and a documented recovery strategy supplied. Do not claim this archive alone restores the complete Supabase project security model.
3. **Extensions and platform dependencies.** A vanilla PostgreSQL target may lack Supabase extensions, roles, schemas, and platform-managed objects. The restore rehearsal must provision compatible prerequisites and explicitly classify unsupported platform-managed objects; it must not silently ignore restore errors.
4. **Backup consistency and completeness.** Add a post-dump inventory check against expected KRIM schema counts and critical object classes (schemas, tables, functions, policies, triggers, indexes, sequences). The current threshold of 100 TOC lines is only a weak minimum.
5. **Connection compatibility.** Confirm that the secret uses a direct database connection suitable for `pg_dump` (not a transaction pooler). Keep SSL required and never print the URI.
6. **Artifact recoverability.** Document who holds the passphrase, secure off-repository retention, artifact expiry, and a tested retrieval/decryption procedure. Seven-day GitHub artifact retention is temporary transport, not durable backup retention.
7. **No external runtime backup.** The database archive does not capture Storage object bytes, Edge Function bundles, function secrets, Auth provider configuration, project settings, or DNS. These require separate inventory/export and recovery procedures.

## Required gates
- Run the manual workflow only after the owner configures the two repository secrets privately.
- Inspect the run result and encrypted artifact metadata without exposing secrets or plaintext.
- Retrieve the encrypted artifact into a controlled environment and verify checksum/decryption.
- Restore into an isolated compatible PostgreSQL/Supabase environment; record every warning and error.
- Compare restored object inventory and critical invariants to the source inventory.
- Test a documented recovery of roles/ACLs and external runtime components, or explicitly mark them as separate manual recovery tasks.
- Keep live staging migration NO-GO until all required recovery gates pass.

## Safety conclusion
The workflow is a promising encrypted database-export mechanism, not yet a proven restore-ready backup system. No live database, storage, Edge Function, permission, or deployment was changed.
