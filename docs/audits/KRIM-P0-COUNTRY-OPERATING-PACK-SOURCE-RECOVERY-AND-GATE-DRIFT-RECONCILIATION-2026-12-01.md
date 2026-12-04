# KRIM P0 — Country Operating Pack Source Recovery and Gate Drift Reconciliation
Date: 2026-12-01
Status: Partial source recovery; read-only production/staging verification.

## 1. Historical source recovered

Recovered the original country operating pack engine migration from Git history:
- Commit: `59c955bf809b9aaceffae590a3544416c734456b`
- File: `supabase/migrations/20261104220000_krim_global_country_operating_pack_engine.sql`

This migration creates country operating packs, pack controls and control events; enables/forces RLS; revokes direct anon/authenticated table access; defines AAL2 platform-admin review RPCs; and creates the initial market activation gate.

Recovered the follow-on market activation booking-gate migration:
- Commit: `32af527b87a869c5144e9697d5d4011c8ef213f7`
- File: `supabase/migrations/20261104230000_krim_unify_market_activation_booking_gate.sql`

This migration introduces `private.krim_market_country_operational` and replaces the seven-argument place creator to call the place-creation chain, then set route type. It therefore provides historical evidence for the existing trigger-order defect: the mode and route type are applied downstream of the underlying insert.

## 2. Important correction to previous drift report

The previous report noted production selects a country pack without ordering while staging selects highest `pack_version`. A fresh constraints check confirms BOTH production and staging have a UNIQUE constraint on `krim_country_operating_packs(jurisdiction_code)`.

Therefore, under the current verified schema, multiple country-pack rows for the same jurisdiction cannot coexist. The ORDER BY difference is not presently a demonstrated selection ambiguity. It is redundant in staging under this uniqueness invariant. Do not treat pack-version selection as an active production defect unless that uniqueness constraint is intentionally changed in a future schema.

## 3. Confirmed remaining production/staging gate differences

The two live definitions of `public.krim_internal_market_activation_gate(bigint)` are materially different (definition hashes differ).

Staging adds stronger requirements than production for:
- country-pack control reviewer identity being present;
- regulatory-source jurisdiction matching the country or wildcard;
- source effective-from and effective-until dates being current;
- source creator and reviewer being present and distinct;
- country-pack control reviewer being independent from source creator and reviewer;
- source records used for mandatory readiness requirements having current effective dates and independent creator/reviewer identities;
- qualified legal/tax opinion records having provenance and reviewer separation.

Production's current function omits several of these provenance, freshness and separation checks. This is confirmed code-definition drift. Whether each omitted check is required by the approved governance policy must be reconciled against the originating migration and control specification before changing production.

The shipment corridor and market BEFORE-trigger helper functions, market-country boolean helper and initial-leg trigger were definition-identical between environments in the compared snapshot.

## 4. Source-recovery status

The initial country-pack engine and first unified booking-gate migrations are recovered. GitHub commit search did not identify the later migration that introduced the stricter staging-only market gate definition. The exact source of the stricter staging definition remains unresolved. Do not infer its migration filename or replay SQL from a function snapshot.

## 5. Next technical work

- Inspect staging migration ledger and historical branch/PR contents for the exact stricter-gate migration.
- Diff its full migration SQL against the original country-pack engine and current live definition.
- Validate column semantics for `krim_countries.code` versus `iso2_code`; do not assume interchangeable fields.
- Build a disposable schema replay with the recovered migrations and exact required predecessor objects.
- Add regression tests for missing reviewer identity, same-person source creator/reviewer, same-person control reviewer/source author, future/expired source, jurisdiction mismatch, and mandatory legal opinion provenance.
- Only after source and tests reconcile should a reconstructed migration proposal be prepared.

## Safety

No live function was invoked, no records changed, no migration was applied, and no grants/RLS/policies were modified. This is not market activation approval. Customer booking remains paused; payment collection and partner settlement remain disabled.
