# P0-B2d — Pricing calculation idempotency contract

**Date:** 2026-12-04  
**Environment:** KRIM staging project `qrpcivhdxobiaofppbkl`; read-only catalog/function inspection  
**Status:** Audit/design only. No migration, data mutation, test fixture, deployment or production change.

## Executive finding

A second review of the live pricing function refines the earlier risk statement: the current function is already partially retry-safe for ordinary retries because it locks the orchestration row and changes the run to `completed` in the same database transaction as the calculation insert. A retry after a successful commit sees a completed run and exits before inserting another calculation.

Therefore, it would be inaccurate to claim that every ordinary retry necessarily creates a duplicate calculation. The remaining gap is that idempotency is implicit in the orchestration status transition, not enforced by a direct database uniqueness relationship between a pricing calculation and its orchestration run. The function's completed-state early return also does not return the persisted calculation ID in its response.

## 1. Verified staging schema

### `public.krim_quote_orchestration_runs`
- Primary key: `id bigint`.
- Required unique `run_number text`.
- Status CHECK: queued, running, completed, failed, cancelled.
- `result_summary jsonb NOT NULL DEFAULT '{}'`.
- No pricing-calculation FK or dedicated calculation ID column.
- Existing index on `(booking_request_id, created_at DESC)`; no calculation linkage index.

### `public.krim_pricing_calculation_runs`
- Primary key `id bigint`.
- Required `calculation_number text`, unique.
- `input_snapshot`, rate selection, charge/tax breakdown, FX snapshot, totals and currency.
- Existing indexes on organization/date and shipment.
- No FK to orchestration runs.
- No unique key tying one calculation to one orchestration run.
- No user-defined triggers were found on this table.
- Staging catalog query returned no foreign-key constraints for this table and no referencing FKs.

### Function security
`krim_internal_calculate_quote_pricing(bigint)` is owned by postgres, SECURITY DEFINER, currently has search_path `public, private, pg_temp`, and EXECUTE is denied to anon/authenticated and granted to service_role. It must remain an internal server-only operation. The current search_path should be hardened to an empty path with all references schema-qualified in a future reviewed migration.

## 2. Current function transaction behavior

The current function:
1. Selects the orchestration run `FOR UPDATE`.
2. Raises if the run does not exist.
3. If status is not queued/running, returns the existing status and run ID without inserting a calculation.
4. Validates cargo weight, active locations/markets, market activation gates and an effective commercially evidenced rate card.
5. Inserts a pricing calculation row.
6. Updates the orchestration run to completed and writes the calculation ID into `result_summary.pricing_calculation_run_id` in the same function transaction.
7. Returns the new calculation ID and amount.

Because the calculation insert and completed-state update occur in one transaction, a process/connection failure before commit rolls both back. If commit succeeds but the worker acknowledgement is lost, a retry sees completed status and does not insert a second calculation. The row lock serializes concurrent calls for the same run.

This is useful existing protection and should be preserved.

## 3. Remaining idempotency gaps

1. **No relational invariant:** the calculation table has no `orchestration_run_id` FK/unique key. The relationship exists only in JSON `result_summary`, so the database cannot enforce one calculation per run.
2. **Weak replay response:** the completed-state early return omits `pricing_calculation_run_id`, total and currency. A retrying worker must separately read `result_summary`.
3. **Manual/status-reset hazard:** if an operator or future code resets a completed run to queued/running, the function can insert a second calculation because it does not first resolve an existing calculation by orchestration run.
4. **Input immutability not enforced:** the function reads a rate card at execution time. The orchestration input snapshot does not by itself prove which effective rate card/commercial evidence was selected before the calculation. The calculation stores the selected rate card details, but no immutable run-level idempotency record exists.
5. **Cross-function contract:** finalization consumes the calculation ID from JSON `result_summary`; this linkage needs validation and stable persistence before quote finalization can be made safely idempotent.

## 4. Recommended database design

Do not replace the current status lock. Add a durable, relational idempotency link as defense in depth.

Preferred future migration:
- Add nullable `orchestration_run_id bigint` to `krim_pricing_calculation_runs`.
- Add FK to `krim_quote_orchestration_runs(id)` with a deliberate deletion policy (prefer RESTRICT/NO ACTION rather than cascading financial calculation evidence).
- Add a UNIQUE constraint/index on `orchestration_run_id` for non-null rows, enforcing at most one calculation per orchestration run.
- Keep it nullable for other existing calculation sources, if any, and to avoid incorrectly asserting every calculation is quote-orchestration-generated.
- Before enforcing NOT NULL for any subset, inventory all writers and confirm the intended provenance.

Pricing function changes:
1. Keep the orchestration row `FOR UPDATE` lock.
2. Before calculating, look up a calculation by `orchestration_run_id`. If found, verify its status and stored snapshot; restore/return its canonical ID and values without inserting.
3. If the orchestration run is already completed, return the complete persisted result including calculation ID, total, currency and rate-card reference from `result_summary`/linked calculation.
4. On first successful calculation, insert with `orchestration_run_id = p_orchestration_run_id` and update `result_summary` in the same transaction.
5. Treat a mismatch between an existing linked calculation and the run's stored result as an integrity error requiring review; do not silently overwrite or recalculate.
6. A changed quote requirement or commercial input should create a new orchestration run or an explicitly modelled revision, not reset a completed run.

Migration must be generated with Supabase CLI in a proper local environment using `supabase migration new`; do not hand-author/apply a provisional migration. Review every writer before adding the FK/index. No live DDL was applied for this audit.

## 5. Required tests before staging deployment

| ID | Scenario | Expected result |
|---|---|---|
| PI-01 | First valid pricing call | One calculation linked to run; run completed |
| PI-02 | Retry after committed result | Same calculation ID and same amount/currency; no new row |
| PI-03 | Concurrent calls for same run | Serialized; one linked calculation |
| PI-04 | Transaction rollback during insert/update | Neither calculation nor completed state persists |
| PI-05 | Lost worker acknowledgement after commit | Retry reads and returns canonical calculation |
| PI-06 | Completed run replay | Full existing result returned, no new insert |
| PI-07 | Attempt to reset completed run and recalculate | Rejected or existing calculation returned; never duplicate |
| PI-08 | Unique-key conflict race | Function resolves to canonical calculation or fails closed; no duplicate |
| PI-09 | Different run IDs with same customer/request | Independent calculations allowed only when a new legitimate run exists |
| PI-10 | Missing market activation | Awaiting state; no calculation |
| PI-11 | Missing commercially approved rate card | Awaiting state; no calculation |
| PI-12 | Invalid weight/rate | Controlled failure; no partial calculation |
| PI-13 | Authenticated/anon direct function invocation | Permission denied |
| PI-14 | Finalizer reads linked calculation | Exact canonical calculation ID and run association |
| PI-15 | Concurrent finalizer retry | One quote/shipment/version/item/event set after separate finalizer idempotency fix |

Test fixtures must be synthetic and staging-only. Record SQL assertions, row counts and transaction outcomes; redact lease tokens and sensitive customer data.

## 6. Downstream release blockers

Pricing idempotency does not make the overall quote flow ready:
- Quote finalization still appends quote versions/items/events on repeated calls and uses a one-hour draft-shipment heuristic.
- Quote orchestration still lacks a dedicated worker lease contract.
- No active markets, locations or commercially approved rate cards were verified in staging.
- No quote worker, partner invitation path, customer notification delivery or live booking has been demonstrated.
- Legal publication and customer-registration release gates remain separate blockers.

## 7. Current status

This is a read-only audit and implementation contract. No database rows were written, no migration was applied, no worker was deployed or scheduled, and no market, rate, customer, payment or production capability was activated.
