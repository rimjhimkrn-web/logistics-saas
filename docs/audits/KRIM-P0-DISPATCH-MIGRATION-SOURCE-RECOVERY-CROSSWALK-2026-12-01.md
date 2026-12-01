# KRIM P0 Dispatch Migration Source Recovery — Production/Staging Crosswalk — 2026-12-01

## Scope

Read-only Git history/source retrieval and migration-ledger verification for the dispatch authorization lineage. No SQL was executed against either database except SELECT/catalog queries; no migration was applied and no schema or data was changed.

## 1. Exact production migration sources recovered

The following three GitHub migration files were recovered from their original commits and independently matched to rows in the live production migration ledger:

| Version | Ledger name | Git commit | Source file | Git blob SHA |
|---|---|---|---|---|
| `20261115144628` | `add_exact_leg_dispatch_authorization` | `6b0616081360a1760531765f80d785f6cfc42cf2` | `supabase/migrations/20261115144628_add_exact_leg_dispatch_authorization.sql` | `f3631c26354358067c0c228318d4ea2a8bed27b2` |
| `20261115144752` | `integrate_multileg_dispatch_authorization_with_driver_events` | `b2acafedce2eec6527f6c866cffa22ca81272ed4` | `supabase/migrations/20261115144752_integrate_multileg_dispatch_authorization_with_driver_events.sql` | `d160bb013e56360da40be5db0aa2f24b6a36bb79` |
| `20261115152002` | `reject_revoked_dispatch_authorization_replay` | `ac9e8f766dc46e86ab93e4ee00223581348f8c0a` | `supabase/migrations/20261115152002_reject_revoked_dispatch_authorization_replay.sql` | `e590ef4455e306cd0094133eadcc33ba3265c5b9` |

These are exact production ledger matches. Their recovery improves provenance for the initial dispatch authorization, driver trip-event integration, and revoked-authorization replay protection. It does not prove that later staging definitions are identical or that these files are sufficient to reconstruct the current schema.

## 2. Related historical source recovered, but not ledger-matched

- Commit `db74b5641b8bc8e8ac3d22570c20cd952c7fa186`, file `supabase/migrations/20261116028000_require_warehouse_handover_before_leg_dispatch.sql`, blob SHA `4027d7893a77199417549bc83ff91c8ea90b2f0d`.
- This migration defines the warehouse handover-currentness helper, a trigger guard on dispatch authorization, and the dispatch-currentness predicate extension.
- The live staging ledger has a later logical migration `20261117140527_require_warehouse_handover_before_single_leg_dispatch`; the recovered file has a different version/name and is not the exact staging ledger source.
- Production and staging currently have identical definition hashes for `private.krim_dispatch_handover_is_current` and `private.krim_guard_dispatch_authorization_handover`, but different hashes for `private.krim_leg_dispatch_authorization_is_current`.
- The recovered 20261116028000 migration version was not present in either live migration ledger query. Treat it as related historical source, not proof of deployment.

## 3. Staging ledger entries still requiring exact source recovery

The following staging migration records were confirmed live but their exact source files have not yet been recovered:

- `20261117140527` — `require_warehouse_handover_before_single_leg_dispatch`
- `20261117142302` — `restore_guarded_dispatch_rpc_access`
- `20261117142500` — `add_guarded_partner_single_leg_dispatch`
- `20261117144450` — `allow_leg_dispatch_authorization_event`
- `20261126182156` — `phase00_enforce_pod_partner_assignment_identity`
- `20261126182229` — `phase00_enforce_dispatch_capacity_identity`
- `20261126183113` — `phase00_support_single_leg_dispatch_authorization`
- `20261126183316` — `phase00_require_dispatch_authorization_for_all_driver_trip_events`
- `20261126185323` — `phase00_invalidate_pre_dispatch_partner_execution`
- `20261127050106` — `phase00_freeze_partner_assignment_identity`

Additional staging records from the previously identified lineage also remain to be recovered: `20261127042925` recheck email eligibility at dispatch; `20261127044332` skip empty workflow dispatches; `20261127045054` bounded workflow dispatch retries; `20261127064617` require identity evidence for road dispatch; `20261127064654` recheck live driver readiness for dispatch authorization; `20261127064941` revalidate dispatch before exception recovery; `20261127065025` keep dispatch currentness through driver trip states.

## 4. Current production/staging definition divergence

Read-only `pg_get_functiondef` MD5 comparison:

| Function | Production MD5 | Staging MD5 | Same? |
|---|---|---|---|
| `public.krim_authorize_leg_dispatch(bigint,text)` | `3b0f43e40a8840555e0ec45ba4841b89` | `f158070e793ab61c7f52252d2fdd0ee1` | No |
| `public.krim_driver_record_trip_event(uuid,text,text)` | `05f98f8165c77a6e2dfa6c5db2d5631e` | `46266b5fd91f130e69273908b8106827` | No |
| `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)` | `c7db4ab595ecb0f1100a7b94a8892617` | `924e95457628c02929718e44ba370c9d` | No |
| `private.krim_dispatch_handover_is_current(bigint,bigint,bigint)` | `9671d943290b7c66dfd36d0f3fcfd9c4` | `9671d943290b7c66dfd36d0f3fcfd9c4` | Yes |
| `private.krim_guard_dispatch_authorization_handover()` | `4fcca7b57c9bdc03098b9171812a6bf2` | `4fcca7b57c9bdc03098b9171812a6bf2` | Yes |
| `public.krim_partner_reserve_shipment_leg_capacity(...)` | `bf27ff73801d9199b5353e76ba328927` | `3aed60a66d71fa66e80f162141e2b54f` | No |
| `public.krim_respond_to_partner_assignment(bigint,boolean,text)` | `e3be9e6d3bd539e4f6c5fa15365bb361` | `1b7409ec80210819508ea5b41ff97079` | No |
| `public.krim_internal_finalize_partner_assignment(bigint)` | `1fd37e1164fcd2fbdafdc95449d00199` | `9f9e74d573e215797f8a6c92f1df907d` | No |

All reviewed public RPCs are SECURITY DEFINER, executable by authenticated and not by anon. The private helper functions are SECURITY DEFINER and not executable by authenticated or anon. Different definition hashes mean the two environments must be reconciled function-by-function; they do not, alone, prove which definition is correct.

## 5. Historical branch comparison limitation

`staging/phase00-env-isolation` compared with `main` is diverged (715 commits ahead, 19 behind). The compare endpoint returned a maximum 300-file list; that returned subset did not include migration paths. This is a response limit, not evidence that the branch contains no migration SQL. The branch remains a historical source only and must not be merged wholesale.

## 6. Next recovery steps

1. Recover exact staging SQL for each of the 17 listed migration records from branch tree/commit history or authenticated artifact sources.
2. For each recovered file, record commit SHA, file path, blob SHA, exact migration ledger match, and deployed function/constraint/trigger effects.
3. Compare source SQL against both live definitions and the relevant catalog objects; distinguish later replacement migrations from the original source.
4. If exact source cannot be recovered, reconstruct from live `pg_get_functiondef`/catalog metadata as a new reviewed migration with explicit provenance, never relabel it as original source.
5. Build a complete production/staging/repository crosswalk and run replay on a free disposable PostgreSQL environment before any staging deployment.

## Decision

**Exact production migration sources recovered: 3.**
**Related historical source recovered but not ledger-matched: 1.**
**Exact staging lineage sources recovered: 0 of 17.**
**Production/staging dispatch definitions: materially divergent.**
**Migration deployment: NO-GO.**

No schema, row data, RLS policy, grant, function, or deployment was changed.