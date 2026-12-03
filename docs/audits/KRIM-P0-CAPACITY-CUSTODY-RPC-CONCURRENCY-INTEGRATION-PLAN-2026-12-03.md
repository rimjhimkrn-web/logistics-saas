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
