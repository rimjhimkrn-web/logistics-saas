# P0-B2a — Quote queue lease adapter design

**Date:** 2026-12-04  
**Environment:** KRIM staging project `qrpcivhdxobiaofppbkl`; read-only inspection  
**Status:** Design/audit only. No DDL, data writes, deployments, schedules or production changes.

## Updated finding

The initial P0-B2 review correctly found that `krim_quote_orchestration_runs` has no lease columns or quote-specific claim RPC. A deeper catalog inspection found that KRIM already has a generic queue lease subsystem:

- `krim_workflow_queue_leases` has a unique `lease_key`, `queue_type`, `worker_id`, `status`, `available_at`, `leased_at`, `lease_expires_at`, `heartbeat_at`, `attempt_number`, `max_attempts`, `last_error` and `payload`.
- Its indexes support queue availability, lease expiry and worker/status lookups.
- `krim_workflow_dead_letters` already supports quarantined failures and replay lifecycle.
- Existing `krim_internal_claim_workflow_actions(text,integer,integer)` uses `FOR UPDATE SKIP LOCKED`, increments attempts and issues a per-claim UUID lease.
- Existing `krim_internal_reclaim_expired_workflow_actions(integer)` delegates to the shared recovery routine.

These are reusable infrastructure candidates, **not proof that quote orchestration runs are currently enqueued, claimed, processed or protected by this lease system**.

## Required adapter design

Prefer a dedicated quote queue adapter using the existing lease table only after verifying all generic queue invariants and constraints. Use a stable lease key such as `quote-orchestration:<run_id>`; enforce one logical queue item per orchestration run; store only the run identifier and schema version in payload (not customer PII or a trusted identity claim).

The adapter must:
1. Enqueue a quote run transactionally with the customer-request orchestration insert.
2. Claim only `queue_type='quote_orchestration'` items with `FOR UPDATE SKIP LOCKED`, bounded batch size and bounded lease duration.
3. Return the lease UUID and run ID to the worker; require the exact, unexpired lease UUID for heartbeat, completion, retry and failure.
4. Lock and re-check the orchestration run before each stage; reject terminal, cancelled, or mismatched run state.
5. Recover expired leases with bounded attempts; dead-letter after max attempts using existing failure taxonomy.
6. Make completion and outbox creation atomic with successful finalization.
7. Never permit generic workflow workers to claim quote queue items or quote workers to claim generic action items.

## Blocking questions to verify before SQL is authored

- Exact CHECK constraint values for `queue_type` and `status`.
- Whether queue lease table has triggers, RLS policies, grants and existing unique constraints beyond `lease_key`.
- Full claim/recovery RPC privilege grants and whether generic worker claim code can be safely extended without widening its scope.
- How the workflow dead-letter FK and event tables are populated, and which failure states are permitted.
- Whether a lease row can be atomically linked to a quote run through an explicit FK or a unique stable key without weakening existing referential integrity.
- Existing queue lease heartbeat/complete/fail RPCs and their exact lease-token validation behavior.

## Critical independent blocker remains

The current quote finalizer appends quote version/item/event rows on repeated invocation rather than returning the already finalized result. Lease protection reduces duplicate concurrency but cannot replace database-level idempotency. Finalizer idempotency and pricing-calculation uniqueness remain separate mandatory work before worker activation.

## Verification

- Read-only catalog inspection confirmed the quote orchestration columns and existing queue lease columns/indexes.
- Existing generic claim RPC uses `FOR UPDATE SKIP LOCKED` and per-claim UUID leases.
- No quote-specific lease adapter, quote queue item or dedicated quote worker was demonstrated.
- No migration, SQL write, test record, deployment or schedule was performed.

## Next implementation gate

After verifying constraints, grants, triggers and all lease lifecycle RPCs, create a CLI-generated migration that adds the quote adapter and concurrency-safe uniqueness. Test two competing claimers, lease expiry/recovery, wrong/expired token rejection, retry/dead-letter behavior, enqueue idempotency and transaction rollback on synthetic staging fixtures. Do not enable a quote schedule or activate markets/rates as part of this step.
