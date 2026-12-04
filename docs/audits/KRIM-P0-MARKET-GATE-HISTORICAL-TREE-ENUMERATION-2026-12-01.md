# KRIM P0 — Market Activation Gate Historical Tree Enumeration
Date: 2026-12-01
Historical ref inspected: `staging/phase00-env-isolation` at `88eb0a3c33ea6215d9650b76201141d3caa9da05`
Tree SHA: `c31e2f6d62d051875a86ecede9c180fe65be7879`
Status: Complete recursive tree enumeration for this ref; exact stricter staging gate source not found in this tree.

## 1. Method and scope

Enumerated the complete Git tree recursively (2,632 entries; GitHub reported not truncated) and filtered every `supabase/migrations/*.sql` path for market, country, operating-pack, regulatory, readiness and jurisdiction terms. This replaces the earlier guessed-path approach for this historical ref.

The tree contains the original country operating pack and market readiness lineage, including:
- `20261104205000_krim_global_market_readiness_registry.sql`
- `20261104213000_krim_regulatory_source_verification_workflow.sql`
- `20261104214500_krim_regulatory_source_review_transition_guard.sql`
- `20261104220000_krim_global_country_operating_pack_engine.sql`
- `20261104221500_krim_country_pack_status_approval_controls.sql`
- `20261104223000_krim_country_pack_admin_mobile_performance.sql`
- `20261104223000_krim_enforce_market_activation_on_shipment_creation.sql`
- `20261104224500_krim_market_activation_requires_professional_opinions.sql`
- `20261104230000_krim_unify_market_activation_booking_gate.sql`
- `20261104231500_krim_enforce_market_activation_shipment_trigger.sql`

It does NOT contain a migration path named for the staging ledger's `20261117240000_align_country_pack_readiness_gates` or an obvious later market-gate reviewer-independence/source-freshness replacement.

## 2. Original migration content examined

Fetched the exact blob for:
`20261104224500_krim_market_activation_requires_professional_opinions.sql`
Blob SHA: `228efb999c97e99df9b11b6fbd4694f9357e49c8`

It replaces `public.krim_internal_market_activation_gate(bigint)` and requires qualified legal/tax opinion records for specified high-risk regulatory categories. It checks reviewed status and evidence presence for the qualified opinion. It does NOT contain the full stricter staging predicates now observed for source effective dates, source creator/reviewer identity, jurisdiction provenance, and independent control reviewer. Therefore this is a recovered predecessor, not the missing stricter migration.

The original `20261104230000_krim_unify_market_activation_booking_gate.sql` is a separate downstream wrapper/market-country helper migration and is not the source of the staging-only provenance hardening.

## 3. Current conclusion

- The complete historical phase00 tree inspected does not contain the exact stricter staging gate migration.
- The original baseline and professional-opinion predecessor are recovered and their scope is now clear.
- The two staging migration ledger rows named `align_country_pack_readiness_gates` remain unresolved against exact source blobs.
- The stricter live staging function may have been applied from another branch/ref, embedded in a differently named migration outside this tree, modified after application, or changed out-of-band. Current evidence does not distinguish these possibilities.
- Do not label the professional-opinion predecessor as the stricter source; it is not.

## 4. Next recovery path

1. Enumerate the migration trees for every branch/ref known to have supplied staging, not only phase00.
2. Inspect the exact commits/PRs that changed the staging gate function, using blob history or commit diffs rather than message search alone.
3. Compare all candidate blobs by function body hash and exact SQL predicates against the live staging definition.
4. Resolve the duplicate logical migration ledger rows and identify the applied source blob for each.
5. If the source cannot be recovered, prepare a separately labelled reconstructed migration from verified live definitions and an approved governance policy; do not replay a guessed predecessor.

## Safety

This was Git history and read-only catalog research only. No RPC was invoked; no database records, migrations, functions, grants, RLS, triggers or market data changed. Booking remains paused; payment collection, refunds and partner settlement remain disabled.
