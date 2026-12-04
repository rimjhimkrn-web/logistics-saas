# P0-B2b — Existing queue contract and security review

**Date:** 2026-12-04  
**Scope:** Read-only inspection of KRIM staging database `qrpcivhdxobiaofppbkl`  
**Status:** Audit only; no DDL, data writes, deployment or production changes.

## Executive finding

The existing generic queue lease infrastructure is **not directly reusable for quote orchestration without a deliberate schema extension**. The previous P0-B2a report identified the shared lease table and generic worker functions as candidates; this review found hard constraints that prevent treating them as a ready-made quote queue.

## Verified database constraints

### `krim_workflow_queue_leases`

- `queue_type` CHECK permits only `workflow_run` and `action_execution`. There is no `quote_orchestration` value.
- `status` CHECK permits `leased`, `completed`, `released`, `expired`, `failed`, `cancelled`.
- `lease_key` is unique.
- `workflow_run_id` references `krim_workflow_runs(id)` with ON DELETE CASCADE.
- `action_execution_id` references `krim_workflow_action_executions(id)` with ON DELETE CASCADE.
- Existing RLS policy is SELECT-only for authenticated organization members/platform admins. No authenticated insert/update policy was found.
- No user-defined triggers were found on the queue lease table or dead-letter table in the catalog query.
- The table's two FK columns are nullable. Do not use an unrelated workflow/action FK to represent a quote run.

### Dead-letter table

- Failure classes are constrained to `max_attempts`, `timeout`, `lease_expired`, `permanent_error`, `validation_error`, `manual_quarantine`.
- Statuses are constrained to `quarantined`, `replay_requested`, `replaying`, `replayed`, `cancelled`, `resolved`.
- Its queue lease, workflow run and action execution foreign keys are nullable and use ON DELETE SET NULL.
- Existing authenticated RLS is SELECT-only through organization access or platform permission.

## Existing worker/lease RPC observations

- `krim_internal_claim_workflow_actions(text,integer,integer)` claims rows from `krim_workflow_action_executions`, not from `krim_workflow_queue_leases`. It uses `FOR UPDATE SKIP LOCKED`, issues a UUID lease token on the action execution, and is executable only by postgres/service_role.
- `krim_internal_execute_workflow_action(bigint,uuid)` checks the exact lease UUID, running status and expiry before executing; its grants are postgres/service_role only.
- `krim_internal_process_workflow_action_batch(text,integer,integer)` runs recovery, claims action executions and dispatches the generic executor. It is not a quote worker.
- `krim_internal_recover_expired_workflow_actions(integer)` handles action-execution leases, bounded to 1–1000, and quarantines after max attempts. It does not recover quote orchestration runs.
- `krim_internal_execute_workflow_action(bigint)` is a legacy overload that deliberately raises `lease_id_required`.
- RPC owners are postgres and ACLs observed for the inspected internal functions grant execution to postgres/service_role, not authenticated/anon.

## Consequence and safe design choice

Do **not** insert quote jobs into the current shared queue using a fake `workflow_run_id` or `action_execution_id`. Do not broaden the generic action worker's claim predicate to include quotes.

Two safe design options remain for a later implementation:
1. Add a dedicated quote lease table with a real FK to `krim_quote_orchestration_runs(id)`, unique run identity, claim/heartbeat/complete/fail RPCs and isolated worker entry point; or
2. Extend the generic queue with a real quote-run FK, explicit queue-type CHECK update, exact XOR/reference constraints, and carefully scoped quote claim/lease RPCs. Generic action worker must remain restricted to action executions.

Prefer the dedicated quote lease table unless a full schema dependency review demonstrates that a shared queue extension is materially safer.

## Still required before implementation

- Read complete definitions of queue insert/release/heartbeat/completion/retry/dead-letter routines and their calling Edge Functions.
- Inspect queue/dead-letter table grants, FORCE RLS, table ownership and all constraints beyond those already captured.
- Confirm actual row counts and existing lease usage before deciding whether any shared infrastructure migration could affect active workers.
- Design a token-checked quote lease lifecycle and tests for competing claimers, stale token, lease expiry, heartbeat, retry, dead-letter and transactional enqueue.
- Separately fix idempotency in quote pricing and finalization; a lease does not guarantee exactly-once side effects.

## Release boundaries

No migration has been authored or applied, no staging data was inserted or changed, no worker was deployed or scheduled, and no quote/market/rate/customer activity was enabled. This audit is not an operational readiness sign-off.
