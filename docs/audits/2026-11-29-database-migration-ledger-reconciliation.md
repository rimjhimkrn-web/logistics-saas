# KRIM database migration-ledger reconciliation — 2026-11-29

## Repository inventory

The GitHub main-branch recursive Git tree contains 368 SQL files under supabase/migrations. This is the complete directory inventory returned by GitHub (tree response was not truncated).

## Live migration ledger snapshots

- Production: 561 rows.
- Staging: 163 rows.
- Exact version identifiers shared between environments: 0.

## Name-to-file reconciliation (separate from version matching)

Matching each ledger row's migration name to the suffix of a repository SQL filename, while ignoring the timestamp prefix:

- Production: 291 of 561 ledger names have a corresponding repository filename; 270 names do not.
- Staging: 3 of 163 ledger names have a corresponding repository filename; 160 names do not.
- Exact version-prefix matches are lower: 82 production rows and zero staging rows.

This proves the ledgers do not map cleanly to the current main-branch migration directory. It does NOT prove the unmatched SQL was never applied: the files may have been deleted, renamed, squashed, retained in another branch, or deployed from an external migration source. The timestamp differences also mean matching names must not be treated as matching migration versions.

## Runtime difference relevant to PR #249

Production's live public.krim_internal_finalize_partner_assignment(bigint) does not enforce confirmed physical capacity binding and reservation before finalization.

Staging's live definition requires a confirmed binding and reservation linked to the exact assignment shipment, shipment leg, partner and capacity availability. The PR #249 migration now includes those gates as well as quote/opportunity, logical commitment and exact-leg capability checks.

## Safe conclusion

There is no safe basis for automatic ledger replay or bulk db push. Do not copy staging ledger entries into production or production entries into staging. Do not mark migrations as applied merely to align counts.

## Required provenance recovery

1. Obtain the historical migration SQL artifacts or backups used to provision each project.
2. Inspect repository branches, tags, deployment workflow logs and Supabase migration history around the missing ledger names.
3. For each unmatched migration, classify it as deleted/renamed/squashed/external/baseline-only and map its effects to current live schema objects.
4. Compare live schema definitions, constraints, indexes, triggers, RLS policies, grants and function ACLs against a canonical baseline.
5. Build an isolated database from the verified baseline and test forward-only migrations there.
6. Run positive and negative behaviour tests for single-leg and multi-leg finalization, expired/released capacity, quote mismatch, capability mismatch, concurrency and idempotent retries.
7. Only then apply a reviewed migration to staging, run RPC and browser E2E, and schedule production promotion.

## No changes made to Supabase

This audit used read-only GitHub and Supabase metadata/catalog queries. No production or staging DDL/DML was executed.
