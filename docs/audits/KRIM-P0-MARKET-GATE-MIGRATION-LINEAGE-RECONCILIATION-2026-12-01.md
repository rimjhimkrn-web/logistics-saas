# KRIM P0 — Market-Gate Migration Lineage Reconciliation
Date: 2026-12-01
Status: Read-only investigation; exact stricter staging migration source remains unrecovered.

## Evidence collected

The staging migration ledger contains these country/market-related entries:
- `20261117143400` — `20261117190000_grant_country_pack_admin_review_rpcs`
- `20261117143847` — `seed_country_governance_catalogue`
- `20261117143951` — `add_india_country_governance_pack`
- `20261117144642` — `20261117240000_align_country_pack_readiness_gates.sql`
- `20261117144901` — `20261117240000_align_country_pack_readiness_gates`

The last two ledger rows have different migration version IDs but the same logical migration name (one with a trailing `.sql`). This is a migration-history collision requiring source and applied-state reconciliation. Neither ledger row by itself proves which SQL body is represented by the current live function.

The later staging ledger snapshot (latest version `20261127093019`) contains no migration name explicitly identifying a market activation gate, country operating pack reviewer-independence, or regulatory-source freshness change. This does not prove such a change was never applied: it may be embedded in a differently named migration, an edited migration, or an out-of-band change.

GitHub commit search for reviewer-independence and market-gate terms did not identify the exact stricter-gate migration. Attempts to retrieve guessed migration paths from the historical phase00 branch returned 404; those failed path guesses are not evidence that the source does not exist.

## Current conclusions

1. The production and staging `public.krim_internal_market_activation_gate(bigint)` definitions remain materially different.
2. Staging applies stronger source freshness, jurisdiction matching, reviewer identity and reviewer-separation checks.
3. The exact migration that introduced these stricter staging predicates has not yet been identified.
4. The staging ledger contains two differently versioned entries with the same country-pack readiness migration name; this collision must be reconciled before replay.
5. Both environments have UNIQUE(`jurisdiction_code`) on `krim_country_operating_packs`; the previously raised arbitrary-pack-selection concern is not a demonstrated current issue under this invariant.

## Required next source-recovery actions

- Enumerate all files in the historical phase00 migration directory using the repository tree API or a complete local clone, rather than guessed paths.
- Match every staging migration ledger name/version to an exact source blob and commit.
- Inspect the two `align_country_pack_readiness_gates` source blobs independently and compare them with the applied staging function.
- Identify any later migration whose body replaces `krim_internal_market_activation_gate`, regardless of filename.
- Compare that migration with production's live function and the original country-pack engine.
- If no original source can be recovered, create a clearly labelled reconstructed migration only after the exact live dependencies and intended governance policy are approved.

## Safety

No database functions were invoked. No rows, functions, grants, RLS policies, triggers, country packs or migration ledgers were changed. No migrations were applied. Shipment booking remains paused; payment collection, refunds and partner settlement remain disabled.
