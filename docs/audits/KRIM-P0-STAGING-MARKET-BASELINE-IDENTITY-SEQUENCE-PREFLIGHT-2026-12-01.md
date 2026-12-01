# KRIM P0 — Staging Market Baseline Identity Sequence Preflight

**Date:** 2026-12-01  
**Environment:** KRIM staging, read-only.

## Live row counts and maximum generated IDs

| Table | Rows | MAX(id) | Sequence last_value |
|---|---:|---:|---:|
| krim_countries | 246 | 246 | 246 |
| krim_markets | 0 | — | NULL / not yet called |
| krim_country_operating_packs | 246 | 491 | 491 |
| krim_country_pack_controls | 4,428 | 8,838 | 8,838 |
| krim_market_readiness_requirements | 22 | 22 | 22 |
| krim_market_readiness_assessments | 0 | — | NULL / not yet called |
| krim_market_regulatory_sources | 0 | — | NULL / not yet called |
| krim_market_activation_events | 0 | — | NULL / not yet called |
| krim_market_readiness_events | 0 | — | NULL / not yet called |
| krim_country_pack_control_events | 0 | — | NULL / not yet called |

## Interpretation

- Every sequence with a non-null last_value is at or above the current table MAX(id). No current sequence-behind-table condition was observed.
- Pack and control sequence values are higher than their table MAX values because sequences are non-transactional and may advance across rolled-back or otherwise unused allocations. The exact reason for the gaps is not established by this query.
- The market, readiness-assessment, source and event sequences have not yet been called in the current staging database snapshot.
- Do not reset, reseed or copy production identity values. New rows must omit generated identity IDs and use target-environment sequences.
- A future migration preflight should re-check sequence state immediately before insertion, because concurrent activity can change it after this snapshot.

## Decision

Identity-sequence state is currently consistent with safe generated-ID insertion, subject to a fresh preflight at execution time. This is not permission to apply the market baseline migration. No sequence values or rows were changed.