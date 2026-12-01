# KRIM P0 — Initial Market Seed Lineage and Production/Staging Catalogue Drift
Date: 2026-12-01
Status: Read-only source-lineage investigation. No seed or activation changes made.

## Executive finding

The six production `krim_markets` rows are legacy baseline records created on 2026-09-19, before the repository's tracked Supabase migration directory begins (first tracked file: 2026-10-16) and before the production migration ledger's first recorded version (2026-09-29). The current repository contains a frontend catalogue that names the same six markets, but that is not a database seed and explicitly says catalogue presence is not commercial activation.

No authoritative original SQL seed for those six database rows was recovered in the bounded repository/branch/commit review. Their original creation source remains **unrecovered**; do not invent a migration lineage or treat frontend config as provenance.

## 1. Production records

Production has six market rows, all with `status='active'` and `is_active=true`:
- AE — United Arab Emirates
- DE — Germany
- GB — United Kingdom
- IN — India
- SG — Singapore
- US — United States

Five records share `created_at=2026-09-19 06:50:45.800845+00`; India was created at `2026-09-19 06:06:09.571434+00`.

These timestamps establish the records predate the tracked migration source history. They do not establish who created them or which SQL was used.

The frontend `config/markets.js` lists the same six codes in `catalogMarkets`, but its comment says catalogue entries are not service availability and `commerciallyEnabledMarkets` is empty. It is configuration, not a database seed.

## 2. Country seed source recovery

The repository does contain two October 2026 country-catalogue seed migrations:
- `20261025161000_seed_inactive_global_country_catalogue_baseline.sql`
- `20261025162500_seed_complete_iso3166_alpha2_country_catalogue.sql`

Both are insert-only catalogue seeds that add missing countries as inactive. They do not create or seed `krim_markets`, and they do not activate markets.

Production has 249 country rows; staging has 246. The only production-only codes are DE, SG and ZA. The two missing active-market countries (DE, SG) are therefore also absent from staging's country catalogue. ZA is inactive in production and has no market row.

The production migration ledger records country seed versions under different version IDs/names:
- `20261025144225` — `seed_inactive_global_country_catalogue_baseline`
- `20261025144507` — `seed_complete_iso3166_alpha2_country_catalogue`

The current repository migration filenames use timestamps 16:10 and 16:25, demonstrating additional migration-version lineage divergence. Staging has no exact version overlap with the current main migration set, as established in the broader migration audit.

## 3. Staging market baseline

The staging `krim_markets` table has zero rows in the inspected snapshot. Staging also has no active country rows for the six production markets; its India country row is inactive.

This is not a faithful production market-catalogue copy. The difference predates any current gate-function comparison and must be reconciled as an explicit, reviewed environment-baseline decision.

## 4. What the October/November migrations do — and do not do

The recovered November market-readiness registry migration:
- creates readiness requirements and assessment tables;
- inserts 22 global/India readiness requirements;
- creates assessment rows by joining existing `krim_markets` to countries.

It does not seed `krim_markets`. Consequently, when staging has zero market rows, this migration's assessment seed query naturally creates zero market assessments there. This explains the staging zero-assessment count; it is not evidence that the requirements migration failed.

The November country-pack engine similarly operates on existing market rows and country packs; it is not the source of the six September market rows.

## 5. Activation semantics

A market catalogue row with `status='active'` and `is_active=true` is not commercially operational. Existing server-side market controls and country/corridor gates remain authoritative. Prior audits found:
- all six production market activation controls blocked;
- all country operating packs research-pending;
- zero approved country-pack controls;
- zero approved readiness assessments;
- zero active corridors;
- zero verified active partner capabilities.

Do not equate catalogue status with launch readiness.

## 6. Recommended reconciliation plan

1. Keep production and staging unchanged.
2. Recover the original September 19 market seed source from historical Supabase backups, SQL editor exports, archived branches/commits, or the operator who created the records. The current repository does not establish this lineage.
3. Confirm whether staging should mirror all six catalogue rows or deliberately maintain a separate reduced catalogue; document that decision.
4. If a seed migration is needed, create a new, explicitly reconstructed and reviewed migration with stable country-code identity, conflict-safe inserts, no implicit activation changes, and a separate environment seed parity test. Do not label it as recovered original SQL.
5. Reconcile country-catalogue seed version IDs and the missing DE/SG/ZA records separately; do not blindly replay migrations with divergent version IDs.
6. Keep operational market activation blocked until independent legal/regulatory evidence, country-pack approvals, verified service coverage, corridor approval and end-to-end tests are complete.

## Safety

Read-only inspection only. No data rows, migrations, functions, triggers, RLS, grants, market controls, country packs, corridors or deployment settings were changed. No market seed was applied. Customer booking remains paused; payments, refunds and partner settlement remain disabled.

## 7. Market-table schema, RLS and grant comparison

A second read-only comparison covered `krim_countries`, `krim_markets`, `krim_market_activation_controls`, `krim_market_readiness_requirements`, `krim_market_readiness_assessments`, `krim_country_operating_packs`, `krim_country_pack_controls`, and `krim_market_regulatory_sources`.

- Constraint counts and definitions match across all eight tables.
- Index counts and definitions match across all eight tables.
- Trigger counts are zero in both environments for all eight tables.
- RLS enabled / FORCE RLS flags match across all eight tables.
- Policies on `krim_countries` and `krim_markets` are SELECT-only for authenticated, with a true row predicate, and match by displayed policy definition.
- **Grant difference:** production grants authenticated SELECT on `krim_countries` and `krim_markets`; staging does not. Service-role and postgres grants match. Therefore the matching SELECT policies do not provide staging clients access by themselves: the table-level SELECT grant is absent in staging.
- Other six governance tables have no policies in either environment, are RLS-enabled and FORCE RLS, and their grant fingerprints match.

This may be intentional staging hardening, but it is an application-readiness difference. Before any future staging UI verification, trace whether the admin/customer market screens use direct authenticated table reads or privileged RPCs. Do not add grants merely to make the UI work; use a reviewed, narrowly scoped access contract.
