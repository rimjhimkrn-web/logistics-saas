# KRIM P0 — Cross-Ref Market-Gate Source Search and Schema Compatibility
Date: 2026-12-01
Status: Exact stricter-gate migration source not recovered; schema compatibility checks completed read-only.

## 1. Historical refs searched

Enumerated recursive Git trees for:
- `main`
- `audit/migration-baseline-collision-inventory-2026-11-24`
- `audit/migration-collision-content-review-2026-11-24`
- `fix/source-governance-secured-registration`
- `promotion/phase-00-live-reconciliation`
- `krim/global-operations-audit`
- `audit/security-definer-delegated-guard-review-2026-11-24`
- previously enumerated `staging/phase00-env-isolation`

The complete trees inspected were not truncated. The market/country/regulatory/readiness migration paths across these refs resolve to the same recovered November 4–15 migration lineage. No path or blob matching the staging ledger's `align_country_pack_readiness_gates` migration was found. GitHub code search and PR search did not identify a corresponding migration source or PR. This is a bounded repository-history result, not proof that no source exists in inaccessible refs, deleted branches, local clones, or out-of-band deployment history.

The staging migration ledger still has two versions for the same logical readiness migration name:
- `20261117144642`
- `20261117144901`

The current main migration path has no file named `20261117240000_align_country_pack_readiness_gates.sql`; path-specific commit history returned no commits.

## 2. Recovered predecessor is not the stricter source

The exact blob for `20261104224500_krim_market_activation_requires_professional_opinions.sql` was inspected. It adds qualified legal/tax opinion evidence requirements but does not include the full staging-only source effective-date, jurisdiction, source creator/reviewer and independent country-pack control reviewer predicates. It must not be treated as the missing migration.

## 3. Schema compatibility matrix

Read-only `information_schema.columns` comparison for production and staging shows identical columns in:
- `krim_countries`
- `krim_country_operating_packs`
- `krim_country_pack_controls`
- `krim_market_regulatory_sources`
- `krim_market_readiness_requirements`
- `krim_market_readiness_assessments`

Both environments contain both `krim_countries.code` and `krim_countries.iso2_code`; the earlier concern that one environment lacked the column used by the other is not supported by the live schemas.

Data consistency query:
- Production: 249 country rows; 0 null `code`; 0 null `iso2_code`; 249/249 values equal.
- Staging: 246 country rows; 0 null `code`; 0 null `iso2_code`; 246/246 values equal.

Thus the function's choice of `code` in production versus `iso2_code` in staging does not currently produce different country identifiers in either snapshot. It remains unnecessary definition drift, but it is not a demonstrated data mismatch. Staging has three fewer country rows than production; whether any is relevant to activated markets must be separately reconciled before deployment.

## 4. Remaining substantive gate drift

The live staging definition still enforces additional source provenance/freshness and independent-review conditions. Those predicates are supported by columns present in both live environments. Therefore the basic column compatibility risk appears lower than initially suspected.

However, do not copy the staging function directly. Still required:
- exact source blob / commit recovery or formal reconstructed-source designation;
- full semantic review of each predicate and applicable jurisdiction policy;
- comparison of constraints, triggers, ACLs and RLS on source/assessment/control tables;
- identify and reconcile the two duplicate-name staging ledger entries;
- compare production/staging data completeness for source creator/reviewer and effective dates;
- run real-schema disposable tests before any migration proposal.

## 5. Safety

Only Git history and read-only information_schema/data consistency queries were used. No RPC was invoked. No database records, functions, grants, RLS, policies, triggers, migration ledger or country activation state changed. Booking remains paused; payments, refunds and partner settlement remain disabled.
