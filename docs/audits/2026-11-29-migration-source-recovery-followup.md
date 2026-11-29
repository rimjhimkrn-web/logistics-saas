# KRIM migration-source recovery follow-up — 2026-11-29

## Purpose

Continue the migration-ledger recovery gate before compiling or deploying the draft database fixes in PRs #249, #250 and #251.

## Newly recovered repository evidence

Inspected retained audit branches and their source documents:

- `audit/migration-baseline-collision-inventory-2026-11-24`
- `audit/migration-collision-content-review-2026-11-24`

The historical audit documents establish:

1. The production migration ledger had 561 unique version rows at the 24 November inspection; the current main migration directory then had 368 SQL files and 353 unique versions.
2. Only 82 exact version IDs matched.
3. 209 unique migration names existed on both sides under different timestamps (211 repository-to-production version pairings).
4. Production versions without a same-version repository file: 479.
5. Repository versions absent from production ledger: 286.
6. The repository contains 13 duplicate-version groups, with 15 extra files beyond unique versions.
7. A content review of all 26 files in those groups found 13/13 groups contain distinct SQL bodies. None of the 26 is an exact byte-for-byte duplicate of its same-version peer. Blob identity is not semantic SQL equivalence.
8. An older 7 November recovery report inspected retained branches and found only partial historical migration directories; none was a complete bootstrap source.

These findings explain why timestamp renumbering or blind replay is unsafe. They do not identify a deterministic replay sequence.

## Historical encrypted schema export — availability status

A 16 November audit documented a schema-only production export from GitHub Actions:

- Workflow run: `43793099331`
- Artifact: `krim-schema-export-encrypted`
- Artifact ID: `14193475858`
- Recorded archive SHA-256: `345c4d8db112eb964203b845319aacd0e9fd5b95a6d8e032d2f06ad204a6326e`
- Recorded encrypted SQL SHA-256: `8d0ecc5e254341547b91cde78898e94e17cc14ab32d0d4b1adc0968efdcfd42d`

The earlier audit reported that the encrypted archive was downloaded and checksummed, but not decrypted; its passphrase was held in a GitHub Actions secret. A fresh GitHub Actions artifact lookup on 29 November returned no artifacts for that run. The artifact is therefore no longer available through the current run-artifact listing. The checksums are historical evidence only; they do not make the unavailable archive recoverable.

## Required recovery action

1. Re-run a controlled schema-only export from production using a trusted runner and a pinned PostgreSQL client version compatible with the server.
2. Encrypt the export before it leaves the runner; retain it in a private, access-controlled location with a suitable retention period.
3. Keep the decryption key in the secret manager; never put it in logs, repository source, command-line arguments visible to other processes, or chat.
4. Validate archive checksum and SQL checksum independently.
5. Scan decrypted SQL for row data, auth users, storage objects, Vault rows, credentials, tokens, webhook secrets and provider keys. Remove or exclude all such content.
6. Produce a sanitized catalog manifest for application-owned objects: schemas, extensions, types, tables, columns, defaults, constraints, indexes, sequences, functions (including owner, SECURITY DEFINER and search_path), triggers, views, RLS policies and grants.
7. Recover exact historical SQL from deployment artifacts/backups/source-control history for production-only migrations. Where exact SQL is unavailable, document the gap; do not infer SQL from the current schema alone.
8. Build a reviewed deterministic baseline in a disposable database and compare its catalog/security manifest to production.
9. Run the draft finalizer, customer quote acceptance and atomic booking migrations only after the baseline is repeatable and behavioural tests pass.

## Explicit prohibitions

- Do not run `supabase db push` against production or staging to reconcile history.
- Do not bulk-mark versions applied or rewrite the migration ledger to align counts.
- Do not replay the partial historical directories.
- Do not rename the 13 collision groups without semantic dependency review.
- Do not copy production rows, auth users, storage objects or secrets into staging.
- Do not weaken market, corridor, country-pack or compliance controls.
- Do not merge or deploy PRs #249–#251 while this recovery gate remains open.

## Current conclusion

Migration provenance is **not resolved**. The next prerequisite is a fresh, verified, encrypted schema-only export plus recovery of historical SQL sources. No production or staging database changes were made during this follow-up.
