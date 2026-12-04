# KRIM P0 — Full-Scope Staging Market Baseline Contract Fixture

**Date:** 2026-12-01  
**Status:** Disposable PostgreSQL CI harness PASS — workflow run `46617267933` (run 50), job `postgres-contract` completed successfully on 2026-12-01.

## Why this additional fixture was added

The recovered seed DML test proves the original country-pack and readiness INSERT statements are idempotent in a small fixture. It did not model the complete target row-count baseline. This new synthetic contract fixture expands the expected baseline to the current staging/prod reconciliation scope.

## Expected baseline modeled

- 246 pre-existing staging country rows, including AE, GB, IN and US, plus 3 newly added country rows DE, SG and ZA = 249 countries.
- Six market catalogue rows: AE, DE, GB, IN, SG and US.
- ZA is a country catalogue row only, remains inactive, and must not be inserted as a market because config/markets.js lists ZA under plannedMarkets, not catalogMarkets.
- 249 country operating packs.
- 4,482 country-pack controls (249 × 18), all mandatory, applicability unknown, review_status pending, no source/evidence/reviewer.
- 22 readiness requirements: 12 global and 10 India-specific, all draft.
- 82 readiness assessments: 60 for the five non-India catalogue markets and 22 for India, all pending with no evidence/reviewer.
- Six market activation controls, all blocked, with no request/approval/suspension identities or timestamps.
- Zero regulatory sources.

## Schema and safety checks in the fixture

The fixture includes identity-backed country/market/pack/control/readiness/activation IDs, relevant primary/unique keys, market-country FK, pack-control FK, readiness assessment FKs and unique market/requirement pair, activation control market PK/FK, and the principal status checks. All inserts occur inside a transaction and the fixture ends with ROLLBACK.

This is a synthetic scope contract, not a full schema clone. It does not reproduce all live RLS policies, ACLs, all 23 country FKs, all 12 market FKs, event tables, every secondary index or all production/staging function bodies. The earlier exact recovered-DML test and exact captured market-gate test remain separate harness steps.

## Source alignment

- Market catalogue scope is aligned with `config/markets.js`: catalogMarkets = IN, AE, DE, GB, SG, US; plannedMarkets includes ZA; commerciallyEnabledMarkets is empty.
- The six market names/currencies/time zones mirror the read-only production catalogue cross-reference. They must still be treated as catalogue metadata, not operational permission.
- Country identity fields for DE/SG/ZA use UN M49-backed ISO alpha-2/alpha-3/numeric and region/subregion codes. Optional phone, currency, time-zone, capital, language and domain fields are intentionally omitted from the proposed sparse country inserts until independently sourced.

## CI status

Added `tests/market-baseline/staging-market-baseline-full-scope-contract.sql` and wired it into `.github/workflows/krim-market-baseline-contract-harness.yml` after the prior baseline, exact market-gate and recovered seed-DML tests. Workflow run `46617267933` succeeded. Its log confirms 246 existing + 3 added country rows, six markets, 249 packs, 4,482 controls, 22 requirements, 82 assessments, six blocked controls, ZA inactive/not a market, and transaction rollback.

## Decision

No live staging or production changes. No grants, RLS, functions, market activation, corridor activation, booking, payment, refund or settlement changes. Live staging baseline remains NO-GO pending successful CI run, complete full-schema clone/replay, source/metadata review, backup and tested rollback.