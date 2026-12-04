# KRIM P0 Capacity and Custody RPC Concurrency Integration Plan

Date: 2026-12-03  
Status: design/fixture prerequisites only; no runtime change proposed.

## Verified baseline

The two-session lock-primitive fixture at commit `e56a064a102d0fc1f33d59f7511b18c95acc1a95` passed in the disposable PostgreSQL 17 workflow. It proves PostgreSQL row-lock/`SKIP LOCKED` and transaction advisory-lock behavior in isolation. It does **not** execute the complete KRIM RPC bodies.

Relevant inspected migration behavior:

- Capacity reservation RPC: `public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)`.
- Candidate selection is changed to `FOR UPDATE OF r, a SKIP LOCKED` by `20261115173500_lock_resource_during_capacity_selection.sql`.
- The capacity guard locks the resource and availability rows and sums active reservations; the future-window migration also calculates resource-wide overlapping reservations.
- Global reservation idempotency is enforced by the partial unique index `uq_krim_capacity_reservations_idempotency_key` on non-null `idempotency_key`.
- Custody creation RPC: `public.krim_create_leg_custody_transfer(bigint,bigint,jsonb,text,text,text,text,text)`. It locks both legs, validates route/assignment/capacity/cargo/evidence, then takes an advisory transaction lock keyed by releasing organization plus idempotency key before lookup/insert.
- Custody response RPC: `public.krim_respond_to_leg_custody_transfer(bigint,boolean,text)`. It locks the transfer row, verifies receiving-partner permission, then locks/revalidates the receiving leg and its assignment/capacity before acceptance.

## Required disposable integration fixture

The next integration fixture must run the real reviewed function definitions and their relevant triggers/indexes in a disposable PostgreSQL 17 database. It must not replace the RPCs with simplified lookalikes.

### Capacity reservation races

1. **Same idempotency key, simultaneous calls:** launch two independent sessions with identical partner/leg/window/key. Assert exactly one reservation row and one stable logical reservation result; the second call must be an idempotent replay or a documented unique-conflict response, never a duplicate reservation.
2. **Different keys, same constrained resource/window:** race two requests whose combined requested capacity exceeds verified capacity. Assert committed active reservation total never exceeds both availability and resource capacity.
3. **Overlapping versus non-overlapping windows:** overlapping claims must compete; disjoint time windows may reserve independently if the actual RPC's contract permits it.
4. **Different availability rows for one resource:** race claims through separate availability rows attached to the same resource. Assert resource-wide overlapping capacity is respected.
5. **Rollback/retry:** force one transaction to fail after candidate selection and confirm its locks/reservation effects release; a later valid request can reserve the freed capacity.
6. **Expired holds:** verify expired holds do not consume capacity while live held/confirmed reservations do.

For each race, capture both session exit codes, returned identifiers/statuses, and post-race aggregate queries. Use barriers or explicit lock coordination so the interleaving is reproducible rather than relying only on scheduler timing.

### Custody creation and response races

1. **Same organization/key, identical payload:** concurrent create calls produce one transfer; the other returns the existing transfer as replay.
2. **Same organization/key, different payload:** one transfer may commit; the competing call must fail closed with the idempotency mismatch error; never create a second row.
3. **Different releasing organizations, same textual key:** ensure the lock namespace and unique constraint permit independent keys when the business contract allows it.
4. **Concurrent accept/reject on one transfer:** exactly one terminal response commits; the other observes terminal state and is rejected or replayed only for the same response.
5. **Acceptance versus receiving assignment/capacity revocation:** acceptance must revalidate the receiving assignment and confirmed capacity under the intended row-lock/transaction semantics. Assert no accepted transfer survives invalidated prerequisites.
6. **Duplicate acceptance:** same receiving actor's repeated acceptance returns replay without duplicate transfer-event rows.
7. **Adjacent-leg/manifest/evidence invariants:** all calls must use real FK, trigger, cargo, Storage ownership and permission dependencies, with synthetic fixtures only.

## Fixture safety and acceptance criteria

- PostgreSQL 17 only; synthetic identities and data; never Production or Staging credentials.
- Install the exact reviewed migrations/function bodies and only the minimum prerequisite migrations needed. Record every migration SHA and dependency.
- If dependency closure cannot be resolved safely because of the repository/Production migration-ledger divergence, stop and report the missing dependencies; do not replay the full migrations folder.
- Use two or more independent database connections per race; no single-session sequential simulation counted as concurrency.
- Test both expected success and expected failure branches. Verify final rows, totals, event counts and uniqueness constraints after each race.
- Roll back or drop the disposable database after the run. No live database writes, grants, migrations, deployments or merge.
- A passing test certifies only the exact disposable schema/migration set recorded by the artifact. It is not live Supabase/JWT/RLS/Storage certification.

## Current result

The lock-primitive contract passed, and the separate exact-driver SQL fixture's pickup/revocation race passed. The actual capacity reservation and custody RPC concurrency scenarios above remain **not yet tested**. No claim of end-to-end capacity/custody race safety is made.

## Source migration chain reviewed — 2026-12-03

The repository branch was inspected directly. The following exact source files and blob SHAs were identified for the RPC evolution (the SHA is the Git blob SHA at the reviewed branch):

| Migration | Blob SHA | Purpose |
|---|---|---|
| `20261104102236_partner_assignment_capacity_reservation.sql` | `b2cb1dd611fb3976aca9dcb99931b40cf8fbd621` | Initial capacity reservation RPC and assignment-terminal release trigger. |
| `20261104102345_capacity_reservation_authorization_and_idempotency_guards.sql` | `623a98eb6bb664b7886351f9bd150ff4e1b46aed` | Hardens partner eligibility, assignment authorization and idempotent reuse. |
| `20261104102714_capacity_reservation_lifecycle_release_guards.sql` | reviewed | Active-binding reuse guard and shipment-terminal release trigger. |
| `20261115141945_leg_to_leg_custody_transfer_and_acceptance_gate.sql` | `b477f954d95c604686a6270c266cdc7fea9dbfbb` | Creates custody transfer/event tables, create/response RPCs and next-leg custody trigger. |
| `20261115151811_correct_custody_transfer_response_audit_fields.sql` | `e22afb75c7ec456185ae8d858dd2dc5c8b680186` | Final response RPC audit fields (`responded_by`, `responded_at`). |
| `20261115160000_enforce_global_capacity_reservation_idempotency.sql` | `5005b59e1e36403b636523f597003c57977b244f` | Global partial unique idempotency index. |
| `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql` | `2eb0b032c6c2a93ecb3b5c467f3f76208a61bc6c` | Rewrites capacity overbooking trigger and reservation window accounting. |
| `20261115173500_lock_resource_during_capacity_selection.sql` | `8d4933e4c4511533c81bbec8697873f303b7aac3` | Changes candidate locking to lock both resource and availability rows with `SKIP LOCKED`. |
| `20261116003500_use_exact_leg_capability_for_capacity_reservation.sql` | `7afde7fe4e582a64158fea46e0efe18eeae21525` | Switches capability check from shipment-wide to exact leg. |
| `20261116015000_require_exact_route_lane_for_capacity_reservation.sql` | `3d1c7a9511e2635702d161e8f049c18f5314dfee` | Requires active exact origin/destination/mode network lane and resource mode match. |

### Dependency closure is not yet complete — fixture must not be built from guesses

The latest reservation RPC is not self-contained. It calls `auth.uid()`, `private.krim_has_permission`, and `private.krim_partner_capability_covers_shipment_leg`; it reads and locks the assignment, organization, shipment, leg, capacity resource, availability, reservation and binding rows; it writes reservation/binding event rows and audit events; and it relies on a capacity-resource overbooking trigger. The future-window migration obtains the trigger definition dynamically by exact regprocedure name and performs guarded text replacements. Therefore the trigger function's exact source definition and its creating migration are mandatory inputs, not optional fixture stubs.

The custody RPC additionally calls `private.krim_has_permission`, reads shipment cargo and `storage.objects`, and writes custody transfer/event rows. Its table DDL is included in the custody migration, but the referenced shipment/leg/plan/assignment/capacity/cargo tables and auth/storage platform objects must be represented with the exact columns and types used by the function bodies.

**Stop condition:** the current repository inspection has not yet established a complete, hash-pinned DDL and function dependency closure for the capacity trigger, exact-leg capability helper, network lane schema, all audit/event triggers, and auth/permission primitives. No disposable RPC integration test is claimed or added in this step. Do not use always-true business-rule stubs or manually approximate missing columns. Continue source discovery until every referenced function, trigger and column has a reviewed source; otherwise report the exact unresolved dependency and keep the fixture blocked.


## Deeper RPC and lock-path source review — 2026-12-03

Additional exact migration definitions were inspected:

- `20261104102236_partner_assignment_capacity_reservation.sql` — initial reservation RPC and assignment-terminal release trigger (blob `b2cb1dd611fb3976aca9dcb99931b40cf8fbd621`).
- `20261104102345_capacity_reservation_authorization_and_idempotency_guards.sql` — hardened reservation RPC (blob `623a98eb6bb664b7886351f9bd150ff4e1b46aed`).
- `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql` — dynamically rewrites `private.krim_guard_capacity_resource_overbooking()` and the reservation RPC to count only overlapping planned windows at both availability and shared-resource levels (blob `2eb0b032c6c2a93ecb3b5c467f3f76208a61bc6c`).
- `20261115173500_lock_resource_during_capacity_selection.sql` — changes candidate locking from `FOR UPDATE OF a SKIP LOCKED` to `FOR UPDATE OF r, a SKIP LOCKED`, so concurrent requests using different availability rows for one physical resource contend on the shared resource row (blob `8d4933e4c4511533c81bbec8697873f303b7aac3`).
- `20261115160000_enforce_global_capacity_reservation_idempotency.sql` — partial unique index on non-null reservation idempotency keys (blob `5005b59e1e36403b636523f597003c57977b244f`).
- `20261116003000_add_leg_specific_partner_capability_evaluator.sql` and `20261116003500_use_exact_leg_capability_for_capacity_reservation.sql` — exact-leg capability evaluator and RPC replacement (blob `ecdbcebe06b4c09f6f4b364128205b07f0f2e18a` and `7afde7fe4e582a64158fea46e0efe18eeae21525`).
- `20261116015000_require_exact_route_lane_for_capacity_reservation.sql` — adds exact active network-lane, origin, destination and mode join, plus resource transport-mode match (blob `3d1c7a9511e2635702d161e8f049c18f5314dfee`).
- `20261105084623_require_active_membership_for_permission_checks.sql` — permission helper requires active membership and active organization (blob `79aa651a9924941e89ee5e62907b6013b1925b9c`).

### Concurrency observations to preserve in integration tests

1. The reservation candidate query now locks both the availability row and the parent resource row. Test two separate availability records referencing the same resource; a test with only one availability row would miss the reason for the later locking migration.
2. The reservation RPC's global unique idempotency index is a second line of defence after its lookup. The concurrent same-key test must assert one committed reservation and record the losing RPC's exact behavior (replay or unique violation), not assume the loser will return a replay.
3. The future-window overbooking trigger counts active reservations for the same resource only when their planned intervals overlap, and locks the resource/availability rows. Test overlapping, touching-boundary and disjoint windows, and cross-availability rows.
4. The custody create RPC locks both leg rows and then takes an advisory transaction lock scoped to releasing organization plus idempotency key. The response RPC locks the transfer row and receiving leg.
5. **Potential race requiring proof:** custody create and response functions check receiving assignment and confirmed binding/reservation using `EXISTS` reads without explicitly locking those prerequisite rows. Concurrent assignment cancellation or capacity release may therefore interleave with custody creation/acceptance unless another trigger/constraint or lock path serializes it. Do not call this a confirmed vulnerability yet; build a two-session test that races the exact RPC with the actual terminal-release path and inspect final transfer, assignment, binding and reservation states.

### Still-unresolved exact source dependencies

- The original definition and creation migration for `private.krim_guard_capacity_resource_overbooking()` (the future-window migration uses `pg_get_functiondef` on it but does not create it).
- DDL for `public.krim_network_lanes` and the `lane_id` column/constraints on `krim_partner_capacity_availability`.
- Canonical CREATE TABLE definitions for capacity resources, availability, reservations, leg bindings and their event tables, including all triggers and indexes.
- Canonical shipment/leg/assignment/plan/cargo schemas and their triggers needed by custody RPCs.
- Exact `private.krim_has_permission` dependency tables and the deployed auth function environment; the permission helper migration inspected is a replacement function only, not the full dependency schema.
- Storage objects schema/ownership semantics and relevant bucket fixture. A simple hand-written table would not certify Supabase Storage behavior.
- The exact audit-event schema and any triggers attached to all touched rows.

The repository migration listing does not expose obvious migration filenames for several of these base tables/functions; the future-window migration's dependency on a pre-existing trigger is direct evidence that a prior definition exists outside the reviewed subset. Continue locating those exact source definitions or obtain a sanitized schema-only export for the disposable fixture. Do not invent them.



## Repository-wide migration inventory check — 2026-12-03

The current branch tree was inspected recursively at commit `0d726cad45f5ff43e68d56810239bae6efabf665` (2,310 tree entries; 364 files under `supabase/migrations`). This narrows the dependency search:

- The migration inventory contains no filename explicitly identifying the creation of `krim_network_lanes`, a capacity-resource overbooking guard, or the base capacity table DDL.
- `20261116015000_require_exact_route_lane_for_capacity_reservation.sql` (blob `3d1c7a9511e2635702d161e8f049c18f5314dfee`) proves the reservation RPC now joins `public.krim_network_lanes` through `a.lane_id`, matching exact origin, destination, mode and active lane status. It is a guarded function rewrite only; it does not create the lane table or `lane_id` column.
- `20261116003000_add_leg_specific_partner_capability_evaluator.sql` (blob `ecdbcebe06b4c09f6f4b364128205b07f0f2e18a`) creates the exact-leg capability helper. The later reservation migration rewrites the reservation RPC to call this helper. Its body depends on shipment/leg, locations, countries, transport modes and partner-capability tables.
- `20261104101527_partner_capacity_resource_registration.sql` (blob `08acb046b03b56dd84cc8e6e441a1ef82e9f9c3d`) confirms resource registration inserts into both `krim_capacity_resources` and `krim_partner_capacity_availability`, but does not define either table.
- `20261104102236_partner_assignment_capacity_reservation.sql` (blob `b2cb1dd611fb3976aca9dcb99931b40cf8fbd621`) creates the assignment-terminal release trigger function `krim_internal.release_capacity_on_assignment_terminal()`. `20261104102714_capacity_reservation_lifecycle_release_guards.sql` creates the shipment-terminal release trigger function. Neither is the separate `private.krim_guard_capacity_resource_overbooking()` required by the future-window rewrite.
- The recursive repository tree contains schema-review/export workflow and historical audit documents, but no checked-in plain-text schema baseline identified in this search. The 9 November export report says its encrypted artifact expired on 10 November 2026; it is not a presently usable source of DDL in this repository.

### Updated dependency conclusion

This is now a concrete repository-search gap, not merely an uninspected filename. The source chain for the latest reservation RPC's lane join and exact-leg helper is known, but the required base table/trigger definitions are still absent from the checked-in migration inventory and reviewed text artifacts. The next safe source is a fresh sanitized schema-only catalog/export from the authorized database owner, with exact definitions and dependency metadata. Because Production/Staging migration ledgers are divergent, do not use either live database as a fixture source until a read-only export is explicitly obtained and reviewed; do not apply anything back to either environment.

No RPC-level concurrency fixture has been built or run. The fixture remains blocked on the exact base DDL and trigger/function closure.


## Latest documentation-commit validation — 2026-12-03

- Documentation/source-discovery commit: `21eb0b52f69f1577f3263cab0244465ef831a7b7`.
- PR #283 remains open and draft; no merge or deployment.
- All 8 pull-request workflows associated with this commit completed successfully: static link audit, Driver Trip Event SQL Proposal Structure, driver HTML Supabase dependency audit, Driver Assignment Identity PostgreSQL Fixture, Driver Trip Event Contract Harness, driver staging Supabase isolation contract, actual dispatch helper disposable PostgreSQL fixture, and Exact Driver SQL Disposable PostgreSQL Fixture.
- These checks validate the PR's existing driver/dispatch test scope and static checks. They do not run the capacity reservation or custody RPC integration races described in this document.
- The current schema export workflow is manually dispatchable and encrypts a schema-only dump, but its reviewed configuration exports `public,private,krim_internal,graphql_public`; it does not export Supabase-managed `auth` or `storage` schemas. Therefore, even a fresh artifact from this workflow would not by itself reproduce the full auth/Storage environment required to certify the custody RPC. The fixture plan must explicitly document the platform dependencies and keep any local emulation claims separate from real Supabase Auth/Storage certification.
- No workflow was manually dispatched and no production credentials were used in this step.


## Read-only Production catalog recovery — 2026-12-03

A read-only Supabase catalog inspection was performed against Production project `ebltviniygljwwseplph`. No application rows were selected, no DDL/grants/policies/functions were changed, and no migrations or deployments were run. The inspection used table metadata, `pg_get_functiondef`, trigger metadata and index metadata only.

### Missing source definitions recovered from the live catalog

The catalog confirms that the previously missing objects exist and exposes their current live definitions:

- `public.krim_capacity_resources`, `public.krim_partner_capacity_availability`, `public.krim_network_lanes`, `public.krim_capacity_reservations`, `public.krim_capacity_leg_bindings`, `public.krim_capacity_reservation_events`, and `public.krim_capacity_leg_binding_events`.
- `private.krim_guard_capacity_resource_overbooking()` and its live trigger `trg_krim_guard_capacity_resource_overbooking` on `public.krim_capacity_reservations`.
- `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)`, `private.krim_has_permission(uuid,bigint,text)`, and the live capacity/custody RPC definitions.
- The live capacity trigger locks the matching resource and availability rows, checks resource ownership/approval/window/unit, and sums overlapping active reservations across every availability row attached to the resource. Expired holds are excluded. This confirms the shared-resource protection logic in the current live function body.
- Live index metadata confirms both the global partial unique reservation idempotency index and the leg-binding uniqueness/idempotency indexes. It also shows a second organization-scoped reservation idempotency index; fixture construction must preserve all live indexes, not just the one introduced by the reviewed migration.
- Custody create/response definitions and the custody transfer/event table metadata are available from the live catalog. The create RPC validates uploader-owned objects in `storage.objects`; this remains a Supabase Storage integration dependency, not merely a PostgreSQL table dependency.

This closes the earlier *discovery* gap for these objects, but does not yet make a complete replayable baseline: the exact full catalog DDL, all transitive helper functions, grants, policies, bucket configuration and platform behavior still need a sanitized, hash-pinned export and review. The repository migration ledger remains divergent. Do not turn live catalog snippets into a hand-built approximation or replay them into any live environment.

### Separate critical Production security advisory surfaced during the same read-only inspection

Supabase's table inspection returned a **critical RLS-disabled advisory** for `private.krim_driver_invitations`. The tool reports this table as exposed to the `anon` and `authenticated` roles through client libraries because RLS is disabled. This is separate from the capacity/custody fixture blocker and needs an owner-led security review.

The tool-provided minimal RLS enablement statement is:

```sql
ALTER TABLE "private"."krim_driver_invitations" ENABLE ROW LEVEL SECURITY;
```

**Do not run this statement blindly.** Enabling RLS without appropriate policies can break legitimate driver-invitation workflows. First review effective grants, all callers and intended service-role-only access, then design least-privilege policies. No remediation was applied in this audit.

### Current status

- Read-only live catalog discovery: completed for the objects above.
- Exact, complete sanitized schema/platform export and source hash manifest: still required.
- Reproducible disposable capacity/custody RPC concurrency fixture: not yet built or run.
- Production changes: none.


## Follow-up verification: driver invitation RLS advisory adjudication — 2026-12-03

The initial table-inspection advisory described `private.krim_driver_invitations` as exposed to `anon` and `authenticated` because RLS is disabled. A separate read-only PostgreSQL privilege audit was performed before considering any remediation.

### Effective direct-access result

- `relrowsecurity=false`, `relforcerowsecurity=false`.
- The table ACL contains only the `postgres` owner grant; there are no direct table grants to `anon`, `authenticated`, or `service_role`.
- Effective privilege checks confirm:
  - `anon`: no `private` schema USAGE and no SELECT/INSERT/UPDATE/DELETE on the table.
  - `authenticated`: schema USAGE exists, but no SELECT/INSERT/UPDATE/DELETE on the table.
  - `service_role`: schema USAGE exists, but no SELECT/INSERT/UPDATE/DELETE on the table.
- The `anon` role cannot execute the four invitation RPCs inspected.
- Authenticated execution is granted only to the intended invitation RPC signatures: accept, create(bigint,text), list(bigint), and revoke. The legacy create(text) overload is service-role-only.
- These RPCs are SECURITY DEFINER with an empty search_path and enforce authenticated identity, organization permission/eligibility, confirmed email, token validation, invitation state, and audit logging as applicable.

### Adjudication

**No direct table exposure was demonstrated by the effective privilege checks.** The earlier automated RLS-disabled advisory was overbroad for this private table: RLS is disabled, but direct client roles lack table privileges, and the anonymous role also lacks private-schema USAGE. The inspected client-facing path is through narrowly granted SECURITY DEFINER RPCs.

Do not enable RLS solely to silence the advisory. Enabling it without a reviewed policy could break the RPCs' owner-context access depending on ownership/force-RLS configuration. No SQL remediation was applied. Retain this as a hardening review item: verify default privileges and future grants remain closed, inspect every SECURITY DEFINER caller when the function inventory is complete, and add an automated regression assertion for effective role privileges.

### Scope and CI

The latest documentation commit `2daaadd9e0dae2b76c1135ad49e366bc8f3b672e` subsequently completed all eight PR workflows successfully. This confirms the PR's automated checks for that commit; it does not certify Production runtime behavior or the still-pending full capacity/custody RPC concurrency fixture.


## Read-only Production ↔ Staging capacity/custody function fingerprint comparison — 2026-12-03

A metadata-only comparison was run against the Production project `ebltviniygljwwseplph` and Staging project `qrpcivhdxobiaofppbkl`. It retrieved function definitions only inside PostgreSQL to compute MD5 fingerprints; no function body, row data, or secrets were exported. No writes or DDL were executed.

### Identical function fingerprints

The following exact definitions matched between Production and Staging:

- `private.krim_guard_capacity_resource_overbooking()`: `fcb84a02da2f869127d6838eaceb1132`
- `public.krim_create_leg_custody_transfer(bigint,bigint,jsonb,text,text,text,text,text)`: `189af1d0dd3df0e620c9ee86668bd42d`
- `public.krim_respond_to_leg_custody_transfer(bigint,boolean,text)`: `77ec2184963fc619f986ec6fcd0bd1cc`

The inspected supporting tables also exist in Staging: capacity resources, availability, network lanes, reservations, leg bindings, reservation/binding events, and custody transfer/event tables. All nine inspected Staging tables have RLS enabled and FORCE RLS disabled.

### Material function drift detected

Three important function bodies do **not** match:

| Function | Production fingerprint | Staging fingerprint |
|---|---|---|
| `private.krim_has_permission(uuid,bigint,text)` | `08d5abfac01e98902961de5949206c4c` | `6613e45d572c2f5f06288121242f1958` |
| `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)` | `ba91279d18c133a011fb594a481f47a9` | `554c1ba8fba639cc26898f74093a11be` |
| `public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)` | `bf27ff73801d9199b5353e76ba328927` | `3aed60a66d71fa66e80f162141e2b54f` |

All six functions inspected are SECURITY DEFINER. Their configured search_path values matched between environments, but equal search_path does not imply equal authorization or business logic.

### Test and operational consequence

- Do not treat Production and Staging as interchangeable fixtures.
- A Staging concurrency fixture must use Staging's exact reservation RPC and helper definitions; a Production certification fixture must use Production's exact definitions.
- The permission and capability helper drift must be explained against the respective migration ledgers and source history before any environment is promoted or reconciled.
- The three matching functions do not prove the full dependency closure or table/index/policy equivalence.
- This result strengthens the existing NO-GO against blind migration replay or schema synchronization.

### CI refresh

All eight PR workflows for documentation commit `9fe55ef7f77b3213a14b0e09cb8bcddee8e65419` completed successfully. Both previously in-progress disposable PostgreSQL jobs completed successfully: Driver Assignment Identity Fixture and actual dispatch-helper + two-session lock contract. These tests do not cover the capacity/custody RPCs.

No live database changes, migrations, deployment, or merge were performed.


## Migration-ledger attribution for the three function drifts — 2026-12-03

A targeted, read-only query of `supabase_migrations.schema_migrations` was run in both environments for the six relevant repository migration versions.

| Repository migration version | Production ledger | Staging ledger |
|---|---:|---:|
| `20261104102236` capacity reservation base | Present | Absent |
| `20261104102345` capacity authorization/idempotency guards | Present | Absent |
| `20261105084623` active-membership permission guard | Present | Absent |
| `20261116003000` exact-leg capability evaluator | Absent | Absent |
| `20261116003500` exact-leg capacity evaluator replacement | Absent | Absent |
| `20261116015000` exact route-lane requirement | Absent | Absent |

This ledger result is consistent with substantial migration-history divergence, but it does not by itself explain the live function bodies. In particular, the three later exact-leg/lane migrations are absent from both ledgers even though the inspected helper/RPC functions exist in both databases. Their current definitions may have been introduced or modified by other migration versions, manual changes, or environment-specific history. The exact source of each live definition is therefore still unproven.

### Consequences and guardrails

1. Production has the three older capacity/authorization migration versions recorded; Staging does not. Do not copy Production's functions into Staging or replay those migrations without a full dependency and ledger reconciliation.
2. The exact-leg capability evaluator and exact-route-lane migration files exist in the repository but are not recorded in either environment's queried ledger. Do not assume their intended behavior is active in either environment.
3. Before writing an RPC fixture, establish a version-pinned source chain for the live Production and Staging definitions, including the later dynamic function-rewrite migrations and any intervening edits.
4. The next safe investigation is a read-only mapping of all migration versions that touch these three functions, compared with each environment's ledger, followed by function-definition fingerprint checkpoints after each candidate migration. No migration replay is authorized by this investigation.

No SQL writes, migrations, deployments, or merges were performed.


## Expanded capacity/custody migration-chain review — 2026-12-03

The investigation was expanded from six versions to the full set of repository migrations whose filenames relate to capacity, capability, permission, custody, reservation, route lanes, and assignment.

### Ledger findings

- Production records a subset of these relevant migrations, including the initial capacity registration/review chain, reservation base and authorization guards, active-membership permission guard, and the two custody-transfer migrations.
- Production does not record a number of later repository migrations that materially alter capacity reservation behavior, including the overlapping-trip-window rewrite, resource-locking rewrite, global reservation idempotency index, and exact-leg / exact-route-lane migrations.
- Staging returned no matching versions for the targeted related-migration set.
- This is stronger evidence of environment migration-ledger divergence than the initial six-version sample. It still does not establish that the repository's current migration sequence is safe to replay or that all live function bodies originated from these files.

### Source-chain review observations

1. The repository's `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql` dynamically rewrites both the overbooking trigger and capacity reservation RPC. It assumes exact prior function text and aborts if expected fragments are absent.
2. `20261115173500_lock_resource_during_capacity_selection.sql` dynamically changes candidate row locking from availability-only to resource-plus-availability (`FOR UPDATE OF r, a SKIP LOCKED`). It is a concurrency correctness dependency, not merely a performance tweak.
3. `20261115160000_enforce_global_capacity_reservation_idempotency.sql` adds a global partial unique idempotency index. The RPC's global idempotency lookup and this index must be validated together.
4. The custody create RPC locks both legs and uses a transaction advisory lock for its releasing-organization/idempotency-key scope. It also checks Storage object ownership and metadata, so an ordinary PostgreSQL-only test without the actual Storage semantics cannot certify it.
5. The custody create/response RPCs validate receiving assignment and confirmed capacity through `EXISTS` checks. Those checks do not themselves lock the assignment, binding, and reservation rows. A cancellation/release race is a test hypothesis requiring exact multi-session reproduction; it is not yet a confirmed defect.
6. The custody response RPC locks the transfer and receiving leg, but does not explicitly lock the prerequisite assignment, capacity binding, or reservation rows during its final validity check. Test the response-vs-assignment-terminal and response-vs-capacity-release interleavings against exact triggers and definitions before making a finding.

### Current test gate

Capacity/custody RPC-level concurrency testing remains blocked. A trustworthy fixture still needs:
- Exact schema/constraint/index/trigger definitions and all referenced helper functions.
- The exact live Production and Staging function definitions, attributable to a hash-pinned migration chain or owner-approved baseline.
- Supabase Auth identity context and Storage bucket/object ownership behavior for custody.
- Correct per-environment grants, RLS policies, default privileges, and trigger execution context.
- Separate tests against each environment's actual definitions; no cross-environment substitution.

No database writes, migrations, deployment, or merge were performed.


## Full targeted migration-ledger census — 2026-12-03

The earlier targeted query was expanded to every repository migration whose filename contains capacity, capability, permission, custody, reservation, lane, or assignment. The checked-in set contains **84 SQL migration files across 83 unique version prefixes** (one duplicate version prefix).

A read-only query of `supabase_migrations.schema_migrations` returned:

- **Production:** 33 of the 83 targeted unique versions recorded.
- **Staging:** 0 of the 83 targeted unique versions recorded.

The 33 Production-recorded versions are:

```text
20261017093935
20261104101527
20261104101633
20261104101721
20261104102003
20261104102013
20261104102236
20261104102345
20261104102452
20261104102610
20261104102714
20261104102731
20261104102849
20261104102936
20261104102944
20261104103130
20261104103359
20261104103423
20261104103538
20261104103557
20261104103623
20261104103724
20261104103859
20261104112132
20261104112545
20261104112614
20261104112808
20261105081710
20261105084623
20261105151420
20261115063039
20261115141945
20261115151811
```

The remaining 50 unique versions in this targeted repository subset are not recorded in Production's queried ledger; none of the 83 is recorded in Staging's queried ledger.

### Interpretation and boundaries

- This is a **targeted filename-based census**, not a complete migration inventory or proof that the SQL in each file is the only source of a live object.
- Migration versions with duplicate prefixes require filename-level adjudication; the ledger stores the version prefix, not which duplicate file was applied.
- A missing ledger entry does not prove that an object is absent: live objects may have been created by another migration, manual SQL, or a different migration history.
- A recorded ledger entry does not prove that the live object still equals the file's intended result; later edits or manual changes may have changed it.
- Therefore, neither "apply the missing 50" nor "copy Production to Staging" is a safe remediation.
- The next safe step is per-object source attribution: map each live function/trigger/index/table/policy to the migration(s) that create or rewrite it, inspect the exact migration guards and dependencies, and compare live catalog fingerprints and definitions against the final expected state. Only then can an owner-approved reconciliation plan be prepared.

No SQL writes, DDL, migrations, deployments, or merges were performed.


## Per-function migration source attribution — first pass, 2026-12-03

This pass mapped the repository files that directly create or dynamically rewrite the six inspected function targets. It is source attribution from checked-in SQL, not proof that a given live environment applied that exact file.

| Function | Repository source chain found | Ledger observation |
|---|---|---|
| `public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)` | Created in `20261104102236_partner_assignment_capacity_reservation.sql`; replaced by `20261104102345_capacity_reservation_authorization_and_idempotency_guards.sql`; dynamically rewritten by `20261104102714_capacity_reservation_lifecycle_release_guards.sql`, `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql`, `20261115173500_lock_resource_during_capacity_selection.sql`, `20261116003500_use_exact_leg_capability_for_capacity_reservation.sql`, and `20261116015000_require_exact_route_lane_for_capacity_reservation.sql`. | The first three 20261104 versions are recorded in Production; the 20261115/16 rewrite versions are not. None of the chain versions is recorded in Staging's queried ledger. |
| `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)` | Created in `20261116003000_add_leg_specific_partner_capability_evaluator.sql`; consumed by the reservation rewrite in `20261116003500...` and route/assignment acceptance migration `20261116004000_use_exact_leg_capability_for_multi_leg_assignment_acceptance.sql`. | The relevant 20261116 versions are absent from both queried ledgers. |
| `private.krim_has_permission(uuid,bigint,text)` | Created/replaced by `20261105084623_require_active_membership_for_permission_checks.sql`; consumed by reservation and custody RPCs and multiple admin/partner workflows. | Version is recorded in Production and absent from Staging. Live Production and Staging fingerprints differ (previously recorded in this report). |
| `public.krim_create_leg_custody_transfer(...)` | Created in `20261115141945_leg_to_leg_custody_transfer_and_acceptance_gate.sql`. | Recorded in Production; absent from Staging. |
| `public.krim_respond_to_leg_custody_transfer(bigint,boolean,text)` | Created in `20261115141945...`; replaced in `20261115151811_correct_custody_transfer_response_audit_fields.sql`. | Both versions are recorded in Production; absent from Staging. |
| `private.krim_guard_capacity_resource_overbooking()` | Later dynamically rewritten by `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql`. The original create/replace source still needs a separate exact source-location attribution. | The rewrite version is absent from both queried ledgers. |

### What this establishes

- The repository's reservation RPC is a multi-step rewrite chain. The latest intended body depends on several dynamic migrations whose guards require exact prior function text.
- The Production ledger records the initial reservation RPC chain but not the later 20261115/16 rewrites. Yet the live Production function fingerprint differs from Staging, and the inspected Production definition includes later exact-leg and route-lane behavior. That is evidence of a mismatch between ledger history and live state; it does not reveal whether the live body came from manual SQL, another migration path, or ledger repair.
- Staging has no recorded versions in this targeted chain, while its live functions nevertheless exist. The staging function definitions therefore also cannot be explained from this targeted ledger alone.
- Custody's two functions have a clear repository create/replace sequence, but Staging's empty targeted ledger does not establish whether its live custody functions were installed manually or via another history.

### Remaining attribution blockers

1. Locate the original creator and all later rewrites of `private.krim_guard_capacity_resource_overbooking()`.
2. Search all migrations (not only filenames matching the targeted terms) for dynamic rewrites of the target functions and their transitive helpers.
3. Compare normalized live definitions against repository migration output at each rewrite step, not only MD5 fingerprints.
4. Attribute all triggers, constraints, indexes, policies, grants, helper functions, and Supabase Auth/Storage dependencies needed by these RPCs.

No database writes, DDL, migrations, deployments, or merges were performed.


## Read-only live overbooking-trigger recovery — 2026-12-04

A targeted read-only catalog query recovered the complete deployed definition of `private.krim_guard_capacity_resource_overbooking()` and its trigger attachment in both Production and Staging.

### Verified live catalog facts

- The trigger function exists in both environments and has the same MD5 definition fingerprint: `fcb84a02da2f869127d6838eaceb1132`.
- It is `SECURITY DEFINER` with an empty configured `search_path`.
- In both environments, trigger `trg_krim_guard_capacity_resource_overbooking` is attached to `public.krim_capacity_reservations` as a `BEFORE INSERT OR UPDATE` trigger for capacity availability, organization, requested quantity, unit, status and hold-expiry changes.
- The recovered function locks the parent capacity resource and availability rows (`FOR UPDATE OF r,a`), checks partner ownership, resource/availability approval and status, verifies the planned departure/arrival fit resource and booking windows, and enforces matching capacity units.
- It sums active held/confirmed reservations for the same physical resource across availability rows, excluding expired holds and the current row on update. Where planned timestamps are valid, only overlapping reservation intervals count against the physical resource's capacity; malformed or missing existing interval metadata is conservatively treated as consuming capacity.
- It rejects non-finite or non-positive requested quantities, active reservations without an availability record, overbooking overrides, and aggregate capacity above the physical resource limit.

### Source-attribution boundary

This recovers the live Production and Staging function bodies and confirms they match each other. It does **not** identify the repository migration that originally created the function or prove that either live definition came from the checked-in migration chain. The migration `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql` is confirmed as a later dynamic rewrite, not the original creator. The repository-wide migration search still has not located the base creator/DDL source.

### Fixture consequence

The trigger's exact live body is now available as a reviewed candidate for a hash-pinned disposable fixture, but the fixture remains blocked until the base table/index/constraint/trigger dependency closure and the exact reservation RPC source chain are reconciled. Do not substitute this live body into an unversioned fixture and call it repository-derived. Keep Production and Staging fixtures separately identified, and do not write to either live project.

No SQL writes, DDL, migrations, deployments, or merges were performed.


## Read-only Production ↔ Staging capacity schema comparison — 2026-12-04

A second catalog pass retrieved exact live function/trigger definitions and compared columns, constraints and indexes for the five capacity-path tables in Production and Staging. No application rows were selected and no database writes were executed.

### Confirmed matching overbooking trigger

The full `private.krim_guard_capacity_resource_overbooking()` definition was retrieved from both environments. It is identical (MD5 `fcb84a02da2f869127d6838eaceb1132`), SECURITY DEFINER, and configured with an empty search_path. The same `BEFORE INSERT OR UPDATE OF capacity_availability_id, organization_id, requested_capacity, capacity_unit, status, hold_expires_at` trigger is attached to `public.krim_capacity_reservations` in both.

The trigger validates finite positive quantity, disabled overbooking overrides, partner ownership, resource and availability approval, valid future planned departure/arrival, resource/availability/booking windows, matching units, and aggregate active reservations for the same physical resource across availability rows. It locks the selected resource and availability rows and excludes expired holds. Existing reservations with absent/invalid planned interval metadata are conservatively counted as overlapping.

### Material live schema differences

The five-table catalog comparison found material differences, particularly in reservation and binding referential integrity:

| Object | Production | Staging |
|---|---|---|
| `krim_capacity_reservations` | Has FK to capacity commitment; lacks composite FK to availability+organization and shipment leg+shipment. | Has both composite FKs in addition to commitment FK. |
| `krim_capacity_reservations` identity indexes | Has global and organization-scoped idempotency unique indexes; lacks composite reservation identity indexes. | Has both idempotency indexes plus `(id, shipment_id, shipment_leg_id)` and `(id, shipment_id, shipment_leg_id, organization_id)` unique indexes. |
| `krim_capacity_leg_bindings` | Has individual FKs to reservation, availability, shipment and leg; unique index on `shipment_leg_id` across all statuses. | Adds composite reservation/shipment/leg and shipment/leg FKs; adds composite identity indexes; replaces the all-status leg unique index with a partial unique index for active statuses. |
| `krim_partner_capacity_availability` | No unique composite `(id, organization_id)` index in the inspected catalog. | Has `uq_krim_capacity_availability_org_identity` on `(id, organization_id)`. |
| `krim_capacity_resources`, `krim_network_lanes` | Inspected columns, constraints and indexes match Staging. | Inspected columns, constraints and indexes match Production. |

Both environments' inspected availability definitions have a nullable `capacity_resource_id` and no FK constraint to `krim_capacity_resources` in the catalog output. This is recorded as an integrity dependency to review, not automatically a defect: the application may enforce it through RPCs/triggers or intentional lifecycle semantics.

The production reservation table also has both `uq_krim_capacity_reservation_idempotency` (organization-scoped) and `uq_krim_capacity_reservations_idempotency_key` (global) unique partial indexes. The global index supersedes the weaker namespace for uniqueness but both remain present. Staging has the same pair.

### Trigger-column coverage observation

The trigger fires on INSERT and UPDATE of the six listed columns, but not on UPDATE of `metadata` alone. Since planned departure/arrival are read from `NEW.metadata`, any workflow that changes only those metadata keys after a reservation is active would not invoke this guard. The reviewed reservation RPC sets the planned interval on reservation creation; this observation is therefore a conditional coverage gap to check against all metadata update paths, not a confirmed exploitable path. Add an explicit test for metadata-only interval mutation and inventory every writer before proposing a trigger change.

### Fixture and reconciliation consequences

- Production and Staging are **not equivalent capacity schemas**, even though the overbooking trigger body matches.
- The Staging composite foreign keys and active-binding uniqueness semantics materially alter accepted/rejected rows and lifecycle behavior. A single shared fixture cannot represent both environments.
- Keep separate, hash-pinned Production and Staging disposable fixtures. Record all constraints/indexes exactly; do not copy constraints from one environment to the other.
- Before any remediation, identify the source migrations and inspect existing data compatibility. Do not add/remove constraints, replay migrations, or synchronize schemas from this audit.
- The original migration creator for the overbooking trigger and base table DDL remains unattributed. The exact dependency closure is still incomplete.

No live rows were selected, and no SQL writes, DDL, migrations, deployments, or merges were performed.


## Capacity reservation metadata-writer inventory and trigger provenance — 2026-12-04

### Bounded repository writer review

Reviewed the capacity-specific migration chain around initial reservation creation, authorization/idempotency hardening, lifecycle release, overlapping-trip-window rewrite, resource-locking rewrite, exact-leg capability and exact-route-lane guards, plus the capacity resource admin review workflow.

Within those reviewed migrations:
- The reservation RPC creates the reservation row with `planned_departure` and `planned_arrival` in the initial INSERT metadata.
- The later RPC rewrites reviewed do not add an UPDATE path that changes those two reservation metadata keys on an existing active reservation.
- The lifecycle triggers update reservation status/release timestamps/reason; they do not alter the planned interval metadata.
- The admin resource-review RPC updates resource and availability metadata, not reservation metadata.
- The binding RPC path updates capacity-binding metadata, not reservation metadata.

This bounded review did not find an existing application writer that changes only reservation planned-interval metadata. It is not a repository-wide proof: other SQL migrations, Edge Functions, server code, service-role scripts or future direct database writers still need a complete inventory. Consequently the `UPDATE OF` trigger-column observation remains conditional rather than a confirmed exploitable gap.

### Trigger provenance remains unresolved

The capacity-specific migrations reviewed do not create the live `private.krim_guard_capacity_resource_overbooking()` function or its trigger. The later `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql` assumes the function already exists and rewrites its definition dynamically using guarded string replacement. The initial reservation RPC migrations create the reservation RPC and lifecycle release trigger, but do not establish the overbooking trigger's original creator.

This narrows the provenance gap: the live overbooking function/trigger is an existing database object not attributable to the reviewed capacity migration files. The checked-in repository's base DDL/source creator is still not identified. Do not treat the dynamic rewrite migration as the creator and do not synthesize a replacement migration from the live definition.

### Verification status

The eight PR checks for commit `f221269e9385954ae531ba0d7fe5d7003f76f874` were observed after completion: five workflows succeeded, and the three disposable driver SQL fixture workflows were still running at the first status sample. One of those subsequently completed successfully. This does not validate the capacity/custody RPC concurrency scenarios, which have not yet been executed.

No live rows were selected or changed during this step. No SQL writes, DDL, migrations, deployments, or merges were performed.


## Full checked-in SQL path inventory for overbooking-trigger provenance — 2026-12-04

A recursive Git tree was retrieved for the current PR branch. It contains 364 checked-in `.sql` files under `supabase/migrations/` (tree response was not truncated). The capacity-focused migration files were then inspected directly, including the initial resource-registration RPC and its subsequent hardening chain.

Confirmed:
- `20261104101527_partner_capacity_resource_registration.sql` creates/updates the partner resource-registration RPC; it does not create the capacity tables or the live overbooking trigger.
- `20261104101633` and `20261104101721` revise that registration RPC; neither creates the trigger.
- `20261104102236_partner_assignment_capacity_reservation.sql` creates the partner reservation RPC and assignment-terminal release trigger; it does not create the resource-overbooking trigger.
- `20261104102714_capacity_reservation_lifecycle_release_guards.sql` adds lifecycle release behavior; it does not create the resource-overbooking trigger.
- The reviewed Nov 15 dynamic rewrite still assumes the overbooking function already exists.
- Repository code-search queries for the exact function, trigger name and related capacity table names returned no indexed hits. This is not proof of absence because the connector's code-search index may not cover the active PR branch.
- A recursive tree alone enumerates files, not their historical contents. No checked-in migration creator has yet been attributed.

### Provenance conclusion

The live function and trigger exist in both databases, but their original DDL creator is not present in the reviewed capacity-specific migrations and is not yet located elsewhere in the checked-in SQL tree. The migration ledger divergence and unrecorded live objects remain unresolved. Potential explanations include an untracked/manual SQL deployment, a migration file removed or renamed, an earlier repository state not represented by the current branch, or an external provisioning path; none is established by current evidence.

### Safe next evidence required

To close provenance, obtain a complete source-history search (including deleted/renamed migration files and prior branch history) and correlate it with Supabase migration history/audit logs or deployment records. If those records are unavailable, record the trigger as a live-but-unattributed object and keep migration reconciliation blocked. Do not drop, recreate, or copy the trigger based on a reconstructed definition.

No production/staging writes, DDL, migrations, deployments, or merges were performed.


## Git commit-history attribution check — 2026-12-04 follow-up

GitHub commit metadata and diffs were checked for the capacity feature's earliest identifiable commits:
- `7b0b0a840d82f47b0c9cae4625cb9b6edb8c76c1` (2026-11-04 10:20:55 UTC) adds the private capacity-resource review page only.
- `b4381f226506db81dbe2a8fb1908a05fb69bfa95` (2026-11-04 10:20:59 UTC) adds its control-centre link only.
- `949dd48068c04b64bd544031dde911531d8e64c2` (2026-11-04 10:23:03 UTC) adds `20261104102236_partner_assignment_capacity_reservation.sql`; its diff creates the reservation RPC and assignment-terminal release trigger, not the live resource-overbooking trigger.
- `4746d4973fdc62bb8f1e68d84c241aa849c06b2c` (2026-11-04 10:30:16 UTC) adds private evidence requirements to the resource-registration RPC, not the overbooking trigger.

The current PR branch's recursive tree is complete and lists 364 migration SQL files. Direct blob-content scanning has so far covered the first 195 of those 364 files, checking exact live function/trigger identifiers, `overbooking_allowed`, capacity reservation table references, and capacity-related trigger creation. No creator for `private.krim_guard_capacity_resource_overbooking()` or `trg_krim_guard_capacity_resource_overbooking` has been found in the scanned range. Matches are confined to the already known reservation RPC, release triggers, and capacity-consumption logic. This content scan is partial; it must not be described as a completed 364-file source scan.

### Historical evidence boundary

The earliest currently attributed capacity reservation feature commit is not the origin of the overbooking trigger. Its parent is a preceding UI/control-centre commit chain, and those diffs do not explain the database trigger. The current GitHub commit search does not establish the complete database-object history. Deleted/renamed file history and any manual or out-of-band database deployment remain unverified.

No Production or Staging database changes were made. Continue scanning the remaining migration blobs and then correlate with any available database migration/deployment audit records. Do not reconstruct or deploy trigger DDL.


## Complete checked-in migration SQL scan for overbooking-trigger provenance — 2026-12-04

The recursive Git tree for the PR branch was complete (not truncated) and contained 364 files under `supabase/migrations/` ending in `.sql`. The content scan has now covered all 364 migration blobs in batches, checking for the live function and trigger identifiers, `overbooking_allowed`, capacity-reservation references, and capacity-related trigger creation patterns.

**Result:** No migration in this checked-in 364-file set was found to create `private.krim_guard_capacity_resource_overbooking()` or `trg_krim_guard_capacity_resource_overbooking`. The only direct function-name match was the known `20261115173000_reserve_future_capacity_by_overlapping_trip_window.sql`, which reads the existing function definition via `pg_get_functiondef(...)` and performs guarded dynamic replacements. It is a rewrite, not the original creator. Other capacity matches are the known reservation RPC/release triggers, custody/dispatch references, indexes, and reservation accounting logic.

This is a complete content scan of the migration SQL files present in this branch's recursive tree at this commit, not a proof that no creator ever existed. It does not cover deleted files no longer in the tree, older unreachable commits, SQL executed manually or by external tooling, non-migration SQL files, Edge Functions or application code that might submit DDL, or another repository/branch. The earlier commit-chain check also did not identify a trigger-creator commit in the first visible capacity-feature history.

### Updated provenance conclusion

The live overbooking trigger remains **live but without a checked-in migration creator identified**. The current repository evidence makes an out-of-band/manual deployment, deleted or renamed historical migration, or a source outside this branch plausible explanations, but none is proven. To resolve provenance, next correlate Supabase migration ledger history, available database/audit logs and deployment automation, and inspect non-migration repository sources for dynamic DDL. Do not drop, recreate, or replay the trigger based on reconstructed source.

No Production or Staging database changes were made.


## Non-migration source and schema-bootstrap path review — 2026-12-04

A targeted review was extended beyond the 364 migration files to checked-in SQL drafts/proposals, relevant GitHub Actions workflows, and selected Supabase Edge Functions.

- The reviewed non-migration SQL drafts/proposals contained unrelated SaaS, driver authorization, shipment-gate, and partner-quote routines; no reference to the live overbooking function/trigger or capacity-reservation table was found in the checked set.
- The reviewed Edge Functions call existing Supabase RPCs for payment, admin, AI, contact and tracking behavior. No DDL or direct creation of the live overbooking function/trigger was found in the inspected function set.
- The checked workflow definitions do not show a routine `supabase db push` / migration-up deployment path for the capacity trigger.
- An important separate mechanism exists: `.github/workflows/krim-schema-export.yml` exports a schema dump from the configured Production database, encrypts it, and stores an artifact; `.github/workflows/krim-staging-schema-bootstrap.yml` downloads an artifact from a specified source run, decrypts it, sanitizes it, and applies the SQL to Staging in a single transaction. This is a potential Production-to-Staging schema-copy path, not the original creator of the Production trigger.
- The workflow source was inspected, but the specific run/artifact lineage that may have provisioned the current Staging trigger has not yet been correlated. The prior schema-export artifact noted in the audit had expired; do not assume it is the artifact used by the current Staging database.

### Remaining attribution work

1. Correlate the exact schema-export and staging-bootstrap run IDs, source run IDs, artifact names, timestamps, and commit SHAs if those run records remain available.
2. Inspect Supabase project migration history and any available database/audit logs around the first observed creation time.
3. Continue checking any remaining non-migration scripts or external automation only where there is evidence they can execute privileged DDL.

This narrows the possible Staging provenance: schema bootstrap can explain a schema copy from Production to Staging if a matching run is verified, but it does not explain how the trigger first entered Production. No Production or Staging database writes were made.


## Complete non-migration SQL inventory cross-check — 2026-12-04

A fresh recursive tree at PR head d9c8c3d6f79d45e690f48fd4b7365a7d591c305b listed 380 checked-in SQL files: 364 under supabase/migrations/ and 16 elsewhere. All 16 non-migration SQL blobs were fetched and scanned for the live overbooking function/trigger identifiers, overbooking_allowed, and trigger-creation statements.

No non-migration SQL file contains the live capacity overbooking function, trigger name, or override identifier. The only two CREATE TRIGGER matches are unrelated: a SaaS audit immutability draft that creates its own audit-event guards, and an exact-driver concurrency fixture that creates a test-only delay trigger. The remaining files are drafts, proposals, remediation SQL, review SQL, and fixtures; none attributes the live capacity trigger.

This independently confirms the checked-in non-migration SQL inventory at the inspected PR head. Combined with the complete 364-file migration scan, all 380 SQL files present in that tree have been checked. This does not cover deleted/unreachable Git history, other branches or repositories, manual SQL, external tooling, non-SQL application code, or Supabase audit/deployment records. The live trigger remains UNATTRIBUTED; migration reconciliation remains blocked pending historical/deployment evidence.

No Production or Staging database writes, DDL, migrations, deployments, or merges were performed.


## Exact Production schema-export → Staging bootstrap lineage recovered — 2026-12-04

The historical GitHub Actions run records and job logs now establish one exact Production-to-Staging schema-copy chain:

1. **Production schema export:** workflow run 44072524850, run #19, `KRIM encrypted schema-only export`; event `push`; branch `mobile/krim-partner-app`; source commit `817ca6c65a0526bf03db71d29906a97acc982dd4`; started 2026-11-17 11:16:29 UTC and completed successfully at 11:18:49 UTC. Its job log confirms the Production database URI-format check passed, `supabase db dump --schema public,private,krim_internal,graphql_public` completed, the data-statement and credential-pattern checks passed, and encrypted artifact `krim-schema-export-encrypted` (artifact ID `14323377203`, 3,372,129 bytes) was uploaded. The ZIP SHA-256 shown in the export and bootstrap logs is `b5ce945cf79be4888c7e4f374689426f3d9865112c32887dff90dd5755d05d4a`.
2. **Staging bootstrap:** workflow run 44072877969, run #11, `KRIM staging schema-only bootstrap`; event `workflow_run`; started 2026-11-17 11:18:51 UTC and completed successfully at 11:48:39 UTC. Its job log explicitly shows it downloaded artifact ID `14323377203` from the exact source run, verified the ZIP digest, passed schema-only/credential checks, checked that the four target application schemas were empty, then applied the SQL in one transaction. The transaction committed. Post-import counts reported **397 application tables and 502 routines**.
3. The bootstrap workflow log states that production rows, auth users, storage objects, Vault secrets, and provider credentials were not copied. The imported schemas were `public`, `private`, `krim_internal`, and `graphql_public`; Supabase-managed `auth` and `storage` schemas were not part of this workflow's export scope.

### Provenance conclusion and limits

This is now verified evidence that the current Staging project's application-schema baseline was bootstrapped from a schema-only Production export on 2026-11-17, rather than being independently reconstructed solely from the checked-in migrations. This provides a strong, documented explanation for why an object can exist in Staging even when the current repository migration inventory or Staging migration ledger does not attribute its creation.

Because the export schema dump itself is encrypted, expired, and was not decrypted or re-imported for this audit, the workflow logs alone do **not** prove that the specific capacity-overbooking function/trigger was present in the 2026-11-17 dump. They also do not identify the original Production creator or when that object first entered Production. The best-supported hypothesis is that Staging inherited the trigger from Production during this bootstrap; confirm by locating a retained contemporaneous schema manifest/export or historical catalog evidence. Keep the live trigger classified as **Production-origin-unattributed; Staging bootstrap lineage verified** until that object-level confirmation is obtained.

Two later Staging-bootstrap workflow runs (#12 and #13, 2026-11-30) were skipped, not applied. Their logs/status do not supersede the successful Nov 17 bootstrap lineage.

### Safety and next evidence

No artifact was downloaded or decrypted for this audit, no database was queried or changed in this step, and no workflow was dispatched. Next, correlate any retained Nov 17 Production schema manifest/catalog evidence with the live function fingerprint and trigger attachment; separately inspect available Supabase migration/audit history for the original Production DDL event. Do not replay migrations or recreate the trigger.


## CI status and historical export-scope correction — 2026-12-04

### Current PR-head verification
At PR head `256937a5aed4b8b1424215891205de3c64a7a8b0`, all eight associated GitHub Actions workflow runs have now completed successfully:
- Driver HTML Supabase dependency audit — run 158.
- Actual dispatch-helper disposable PostgreSQL fixture — run 44.
- Driver staging Supabase isolation contract — run 160.
- Driver trip-event SQL proposal structure — run 83.
- Static link audit — run 6793.
- Driver trip-event contract harness — run 105.
- Driver assignment identity PostgreSQL fixture — run 84.
- Exact driver SQL disposable PostgreSQL fixture — run 80.

These are passing checks for their stated scopes only. They do not exercise the actual capacity-reservation RPC or custody-transfer RPC under concurrent interleavings; those RPC-level concurrency tests remain outstanding. No new workflow was dispatched for this status check.

### Correction: exact Nov 17 export schema scope
A line-by-line review of the historical export workflow at source commit `817ca6c65a0526bf03db71d29906a97acc982dd4`, corroborated against the actual export job log for run `44072524850`, shows the executed command was:

`supabase db dump --schema public,private,krim_internal`

It did **not** request `graphql_public`. The prior section's statement that the export included `graphql_public` was inaccurate and is corrected here. The bootstrap workflow's post-import count queries covered four schemas (`public`, `private`, `krim_internal`, `graphql_public`), but that broader counting scope is not evidence that the export contained the fourth schema. The historical bootstrap job log confirms artifact verification, schema-only checks, transactional import, 397 application tables and 502 routines, and explicit exclusion of production rows, auth users, storage objects, Vault secrets and provider credentials.

The exact artifact lineage remains verified: bootstrap run `44072877969` downloaded artifact `14323377203` from export run `44072524850` and verified its digest. Because the encrypted artifact has expired and was not decrypted for this audit, object-level presence of the overbooking trigger in that dump remains unproven. The relevant function is in the `private` schema and its trigger is attached to a `public` table in the current catalogs; both schemas were within the actual export scope. That increases plausibility that the trigger was inherited by Staging, but does not prove it was present in the historical dump.

The export workflow at the historical source commit and the corresponding job log agree on the three-schema scope. No Production or Staging database writes, DDL, migrations, deployments, artifact downloads/decryption, or merges were performed.


## Production PostgreSQL log-window check for trigger provenance — 2026-12-04

The Supabase unified log stream was queried read-only for Production project `ebltviniygljwwseplph`:

- The 2026-11-17 UTC day is still queryable in the unified log stream. It contains 8,071 `postgres_logs` records, spanning 00:00:00.012 through 23:59:00.061 UTC.
- In the two-hour window surrounding the schema export/bootstrap (10:00–12:00 UTC), 672 PostgreSQL log records were present.
- Within that window, the returned `event_message` values contained zero matches for `CREATE`, `ALTER`, `TRIGGER`, or `migration` terms (case-insensitive).
- Exact-name searches for `private.krim_guard_capacity_resource_overbooking()` and `trg_krim_guard_capacity_resource_overbooking` across the full 2026-11-17 Production `postgres_logs` stream also returned no rows.

### What this does and does not establish

This confirms that the available unified PostgreSQL operational log stream does not expose a matching DDL statement or object-creation event for the trigger in the inspected period. It does **not** prove that no DDL occurred: the returned stream is operational PostgreSQL logging, not a guaranteed complete DDL audit trail, and the inspected records do not contain a DDL statement or audit event for this object. No conclusion about the original creator or creation timestamp can be drawn from this absence.

The Production trigger therefore remains **live but unattributed**. The Nov 17 Production-export → Staging-bootstrap lineage remains verified at the artifact level, but historical object-level inclusion and original Production creation remain unproven. A database audit extension/table, Supabase platform audit record, or deployment record with DDL attribution is still required to close provenance.

No SQL was executed against either database; the log queries were read-only. No migrations, DDL, deployments, artifact downloads/decryption, or merges were performed.


## Supavisor export-session corroboration and current migration inventory — 2026-12-04

A second read-only log source was checked for Production on 2026-11-17:

- `supavisor_logs` contains 92 records that day, from 07:51:27 to 11:20:41 UTC.
- Around the historical schema-export execution, Supavisor records authenticated PostgreSQL sessions with `app_name = pg_dump` at approximately 11:17 UTC, with matching backend-authentication events.
- This independently corroborates that a `pg_dump` client connected to Production during the export window. Supavisor connection logs do not expose the SQL DDL statements or prove which individual objects were included in the encrypted dump.
- The available `auth_audit_logs` source contains account/factor authentication events, not database DDL attribution; it is not a substitute for a PostgreSQL DDL audit trail.

The Supabase migration inventory endpoint was also re-read for both projects on 2026-12-04:

- Production returned 561 migration versions.
- Staging returned 163 migration versions.
- Exact version intersection: 0.
- Production-only versions: 561; Staging-only versions: 163.

This confirms the currently exposed migration histories are fully divergent at the version-string level. It is an inventory comparison, not proof that every live object is absent from one environment or that every migration was applied exactly as its filename suggests. It also does not resolve the original trigger creator. Do not reset, rebase, replay, or reconcile either environment from these counts alone.

The evidence now establishes a Production `pg_dump` connection in the export window and the exact export→bootstrap artifact lineage, but still does not establish object-level inclusion of the overbooking trigger in the expired encrypted artifact. The live trigger remains unattributed. No database writes, DDL, migration operations, deployment, artifact download/decryption, or merge were performed.


## Database-side audit instrumentation inventory — 2026-12-04

Read-only catalog inventory was run against Production and Staging:

- Neither database returned an installed extension matching `pgaudit` or another audit-named extension.
- Neither returned a custom event trigger dedicated to auditing DDL. The listed event triggers are platform/extension hooks such as RLS enforcement and PostgREST schema-cache refresh/drop handling.
- Both contain `auth.audit_log_entries` and `public.krim_audit_events`; these are application/auth audit relations and are not evidence of a PostgreSQL DDL audit stream for arbitrary schema changes.
- Production and Staging event-trigger inventories differ by the Production-only `ensure_rls` hook; this is not a DDL attribution trail for the overbooking trigger.

This explains why the available operational logs and the inspected database audit relations have not yielded the original trigger creator. It does not prove that no external platform-level audit record exists. The next viable provenance source is the Supabase organization/project audit history or deployment tooling records retained outside the database. Until those are available, preserve the explicit status: trigger creator and original creation time are unknown.

No database state was changed; catalog reads only.


## Capacity/custody RPC fixture dependency-closure reconnaissance — 2026-12-04

The live Staging catalog was inspected read-only to determine whether the actual RPCs can be tested safely in a disposable PostgreSQL fixture without silently omitting runtime behavior.

### Direct table dependencies identified

Capacity reservation RPC `public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)` reads/writes at least:

- Assignments, shipments, shipment legs, organizations, organization memberships.
- Partner capabilities, locations, countries, transport modes, network lanes.
- Capacity resources, partner capacity availability, capacity reservations, capacity leg bindings.
- Reservation events, binding events, audit events.

Its execution path also calls the permission helper and partner-compliance helper, and reservation INSERT activates the live reservation triggers.

Custody creation/response RPCs read/write at least:

- Shipment legs, shipment leg plans and plan items, assignments, shipment cargo.
- Capacity leg bindings and capacity reservations.
- Custody transfers and custody transfer events.
- Organization membership/permission helper and audit/event dependencies.
- Supabase Storage metadata via `storage.objects`, specifically bucket, owner, object path, MIME type and size.

### Trigger side effects that prevent a naïve minimal fixture

The Staging catalog shows the relevant tables have additional live triggers beyond the RPC's visible statements. Examples include:

- Reservation INSERT: commitment auto-attachment, the overbooking guard, and commitment counter synchronization.
- Assignment writes: assignment identity/state/quote guards, capacity-commitment enforcement, audit/event emission, and terminal capacity release.
- Shipment and leg writes: market/corridor validation, initial-leg creation, readiness/dispatch guards, status/audit/event/snapshot triggers, and capacity release.
- Resource/availability writes: independent-review, lane-publication, and live-reservation dependency guards.
- Organization/member writes: audit hooks; location writes can assign active markets.
- Cargo writes: cargo audit hooks.

These hooks pull in additional tables and functions (including partner-capacity commitment tables, market/corridor activation data, event/outbox relations, shipment status history, exceptions/snapshots, and driver assignment/event relations). A fixture that creates only the obvious 10–15 tables, disables triggers, or replaces these functions with stubs would not be an exact RPC integration test.

### Required test-environment contract

Before an RPC-level fixture can be called faithful, its disposable environment must provide:

1. The exact Staging DDL snapshot for every table, constraint, index, trigger and helper in the transitive dependency closure, pinned by object-definition hashes.
2. Supabase-compatible Auth context so `auth.uid()` resolves to a controlled test user and membership/permission checks execute as in the real RPC.
3. A real Storage-compatible test surface for `storage.objects` and the private evidence bucket, including owner/path/MIME/size checks. Plain PostgreSQL without this cannot certify custody evidence ownership.
4. All trigger side-effect tables and helper functions, with no disabled production-equivalent triggers.
5. Separate fixture cases for Production and Staging because their capacity/custody schema and helper-function definitions differ.
6. Deterministic multi-session barriers for concurrent idempotency, resource-overlap, and custody-response races; a single-session SQL script is insufficient.

### Current decision

Do **not** create or run a reduced/approximate RPC fixture. The current investigation has established a material dependency-closure expansion and a concrete Supabase Auth + Storage requirement. The safe next implementation step is to build a read-only, hash-pinned dependency manifest from the Staging catalog, then compare the same manifest against Production and resolve all transitive objects before creating a disposable test database. If the runner cannot provide Auth and Storage semantics, stop at the exact blocker and keep RPC-level concurrency status as NOT TESTED.

No data was inserted or changed. Only catalog reads were performed; no DDL, migrations, deployments, or merges.
