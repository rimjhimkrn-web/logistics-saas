# KRIM P0 — Recovered Market Baseline Migration Semantics and Fixture Scope Correction

**Date:** 2026-12-01  
**Source branch:** main  
**Inspection:** GitHub source only plus read-only live staging catalogue inspection. No SQL was executed against KRIM.

## Recovered original source files

- Country operating-pack engine: `supabase/migrations/20261104220000_krim_global_country_operating_pack_engine.sql` (blob `2743b20afef35a0d603dd9af1b136092697de6be`).
- Market readiness registry: `supabase/migrations/20261104205000_krim_global_market_readiness_registry.sql` (blob `61de24932dc1a8397a38ae76ed68089ebb30dca7`).
- Unified activation/booking gate predecessor: `supabase/migrations/20261104230000_krim_unify_market_activation_booking_gate.sql` (blob `d6cb5acd2cc60622cb67b46bb88a29f66e5ed892`).
- Professional opinion gate predecessor: `supabase/migrations/20261104224500_krim_market_activation_requires_professional_opinions.sql` (blob `228efb999c97e99df9b11b6fbd4694f9357e49c8`).

These are recovered source files from the current main branch. They are not evidence that the exact files or bodies were applied to the current staging database.

## Exact baseline seed semantics recovered

### Country operating packs

The original migration:
- Inserts one pack per row in `krim_countries`, using `upper(code)` and `name`.
- Uses `ON CONFLICT (jurisdiction_code) DO NOTHING`.
- Creates 18 controls per pack with fixed control codes, domains, titles, and service scopes.
- Uses `ON CONFLICT (pack_id, control_code) DO NOTHING`.
- Defaults new packs to `research_pending`; controls default to mandatory=true, applicability=unknown, review_status=pending.
- Creates a separate append-only-style control-event table; baseline seed does not insert approval events.
- Enables and forces RLS on pack/control/event tables and revokes anon/authenticated table and sequence privileges.

Because staging already has 246 packs and 4,428 controls for its 246 countries, a scoped reconstruction for the three missing jurisdictions should create exactly three packs and 54 controls, not rebuild or update existing rows. The recovered migration's full-table seed statements are conflict-safe in source, but must not be run blindly until the exact live table shape and source dependencies are reconciled.

### Market readiness registry

The original migration:
- Defines the 22 requirements: 12 global and 10 India-specific.
- Inserts requirements by stable `requirement_code` with `ON CONFLICT (requirement_code) DO NOTHING`.
- Creates readiness assessment rows only by joining existing market catalogue rows to applicable requirements.
- Uses `ON CONFLICT (market_id, requirement_id) DO NOTHING`.
- Defaults new assessments to `pending` with no evidence, reviewer identity, review timestamp, or expiry.
- Creates separate readiness event rows only when an administrator later changes an assessment; the baseline seed creates no events.
- Enables and forces RLS and revokes anon/authenticated table and sequence privileges on these tables.

Thus six catalogue market rows with the current 12 global + 10 India-specific requirements should produce 82 assessments: 5 non-India markets ×12 plus India ×22. The seed itself does not approve anything.

## Fixture scope correction

The earlier eight-table live schema snapshot was not a complete governance fixture. The recovered migrations also create and depend on:

- `krim_country_pack_control_events`
- `krim_market_readiness_events`
- `krim_market_activation_events`
- `krim_market_activation_controls`
- `krim_market_regulatory_sources`
- `krim_audit_events` (written by readiness and activation administrative RPCs)

The live staging inspection confirmed the three event tables exist and each currently has zero rows. The previous eight-table inventory omitted them from its table-count summary. The fuller disposable fixture must include these event tables, all their FK constraints, relevant audit dependencies, the activation controls, and the exact live RPC bodies before it can be treated as a faithful governance-schema fixture.

## Gate and dependency findings

The live staging gate remains SECURITY DEFINER with `search_path=''` and definition MD5 `ca2eaa5e0d0e8555542442e5adab8f87`. The production definition MD5 is `98a7fdcca9c80696117a878f4f24c046`, so production and staging are not interchangeable.

PostgreSQL's catalog dependency view returned no direct `pg_depend` function references for the PL/pgSQL gate. This is expected for dependencies referenced inside PL/pgSQL source text and means the empty dependency result must not be interpreted as no dependencies. The function body itself identifies its table dependencies.

The captured staging gate and activation RPCs have fixed empty search_path. The gate is not directly executable by anon/authenticated in the reviewed grant state; administrative RPCs enforce AAL2 and platform-admin permission. No live RPC was invoked.

## Test integrity boundary

The PostgreSQL harness that passed on run 46614206506 is a disposable contract test. It does not constitute a full staging schema replay. The copied gate test file must be independently checked against the exact current `pg_get_functiondef` output before claiming byte-for-byte body equivalence. The MD5 recorded for the live function is the comparison target; do not infer exact equivalence from a passing business-rule test alone.

## Decision

**NO-GO for live staging migration remains in force.** The exact seed semantics are now recovered and the fixture scope is corrected. Next work is to reconcile every column/constraint/FK/privilege for the event and audit dependencies, verify the copied function body byte-for-byte against the live function, and build a disposable schema fixture. Do not activate markets or approve readiness.

No production or staging data, schema, grants, policies, RLS, functions, sequences, or operational states were changed.