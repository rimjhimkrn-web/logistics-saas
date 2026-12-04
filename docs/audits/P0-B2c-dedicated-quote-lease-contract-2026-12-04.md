# P0-B2c — Dedicated quote lease contract and concurrency test plan

**Date:** 2026-12-04  
**Environment inspected:** KRIM staging project `qrpcivhdxobiaofppbkl` (catalog and function definitions only)  
**Status:** Design specification only. No migration or data mutation.

## 1. Confirmed orchestration contract

The current `public.krim_quote_orchestration_runs` table has:
- `id bigint` primary key.
- `booking_request_id bigint` nullable.
- `quote_id bigint` nullable.
- `run_number text` unique and required.
- `status` constrained to queued/running/completed/failed/cancelled.
- `stage` constrained to intake/qualification/pricing/partner_pricing/assembly/presentment/acceptance/conversion.
- `requested_by uuid`, `input_snapshot jsonb`, `result_summary jsonb`, timestamps.
- Only a booking-request/created-at index in addition to PK and unique run number; no lease columns, no worker claim token, no idempotency key and no quote-run unique key.

The current pricing function locks the orchestration row, but inserts a fresh `krim_pricing_calculation_runs` record on every invocation that reaches pricing. It generates a new calculation number and marks the orchestration run completed. Therefore retry safety requires a persisted calculation reference/idempotency guard, not just a worker lease.

The current finalizer locks the orchestration row but unconditionally appends a quote version, quote item and quote event on each call. It also selects a draft shipment using a broad one-hour lookback rather than a stable orchestration-to-shipment key. It is not idempotent. A lease alone cannot prevent duplicate effects after lease expiry or an ambiguous network timeout.

## 2. Proposed dedicated table

Create a separate table, provisionally named `public.krim_quote_orchestration_leases`, rather than repurposing the generic workflow queue.

Required columns (exact names/types to be finalized by a CLI-generated migration after schema review):

| Column | Contract |
|---|---|
| `id uuid` | Primary key, generated server-side |
| `orchestration_run_id bigint` | NOT NULL FK to `krim_quote_orchestration_runs(id)`, ON DELETE CASCADE |
| `status text` | CHECK: queued, leased, retry_wait, completed, failed, cancelled |
| `worker_id text` | Nullable; populated only while leased |
| `lease_token uuid` | Nullable random fencing token; rotated on every successful claim |
| `lease_expires_at timestamptz` | Nullable; required while leased |
| `heartbeat_at timestamptz` | Nullable |
| `available_at timestamptz` | NOT NULL, default now() |
| `attempt_number integer` | NOT NULL default 0; CHECK >= 0 |
| `max_attempts integer` | NOT NULL bounded positive default (proposed 5) |
| `last_error_code text` | Nullable, bounded |
| `last_error_message text` | Nullable, bounded and scrubbed of secrets/PII |
| `created_at/updated_at timestamptz` | Server timestamps |
| `completed_at timestamptz` | Nullable |

Constraints and indexes:
- UNIQUE `(orchestration_run_id)`: one lease/job record per orchestration run.
- CHECK state consistency: leased requires worker_id, lease_token and lease_expires_at; non-leased states must clear active lease fields.
- CHECK `attempt_number <= max_attempts` (if operational policy allows it; otherwise permit a terminal over-limit counter explicitly).
- Partial claim index on `(available_at, created_at, id)` for queued/retry_wait rows.
- Partial recovery index on `(lease_expires_at, id)` for leased rows.
- FK and uniqueness must be validated before any enqueue operation is enabled.

No customer-provided identity, organization, price, currency, role or quote data is trusted from a worker payload. The lease row references the server-created orchestration run only.

## 3. Atomic lifecycle RPC contract

All lifecycle RPCs must be SECURITY DEFINER with a fixed empty search_path, schema-qualified references, explicit service_role-only EXECUTE grants (plus postgres owner), and fail closed. No browser/authenticated/anon direct write path.

### Enqueue
`krim_internal_enqueue_quote_orchestration_lease(p_run_id bigint)`
- Lock and validate the existing orchestration run.
- Accept only eligible queued runs; reject cancelled/terminal runs.
- Insert one lease row per run with ON CONFLICT handling that returns existing state without resetting attempts or terminal outcomes.
- Must be called in the same database transaction as orchestration-run creation. If not possible, use a transactional outbox pattern; never create a run and leave it permanently unqueued.

### Claim
`krim_internal_claim_quote_orchestration_leases(p_worker_id text, p_limit integer, p_lease_seconds integer)`
- Validate nonblank worker ID; clamp batch size (1–20) and lease duration (30–900 seconds).
- In a single transaction, select eligible queued/retry_wait rows with `FOR UPDATE SKIP LOCKED`, ordered by available_at/created_at/id.
- Only claim rows whose orchestration run remains queued/running and not cancelled/terminal.
- Increment attempt number; generate a fresh UUID lease token; set status leased, worker, expiry, heartbeat.
- Return run ID, lease row ID, exact token, expiry and attempt count. Never return customer secrets or full input snapshots unnecessarily.

### Heartbeat
`krim_internal_heartbeat_quote_orchestration_lease(p_lease_id uuid, p_token uuid, p_extension_seconds integer)`
- Lock lease row.
- Require status leased, exact current token, and lease expiry still in the future.
- Extend expiry within a strict maximum; reject stale/expired/replaced token without mutation.

### Completion
`krim_internal_complete_quote_orchestration_lease(p_lease_id uuid, p_token uuid)`
- Require exact unexpired token under row lock.
- Only complete after orchestration is terminal completed and quote result references are persisted.
- Clear active lease fields and set completed timestamp.
- Completion and durable notification-outbox enqueue must be in the same transaction only after a customer-visible quote exists. This design does not authorize sending email.

### Retry/failure
`krim_internal_fail_quote_orchestration_lease(p_lease_id uuid, p_token uuid, p_error_code text, p_error_message text, p_retryable boolean)`
- Require exact unexpired token.
- Scrub and bound diagnostic text; never store access tokens, service keys or raw sensitive customer data.
- Retryable failures below max attempts become retry_wait with bounded exponential backoff and jitter; clear active token/worker/expiry.
- Permanent or exhausted failures become failed and create a dedicated quote dead-letter record atomically.
- No automatic replay of a dead-lettered quote without explicit controlled administrative process and idempotency checks.

### Recovery
`krim_internal_recover_expired_quote_orchestration_leases(p_limit integer)`
- Bounded `FOR UPDATE SKIP LOCKED` scan of expired leased rows.
- Clear old token so it can never authorize a later mutation.
- Retry with backoff if attempts remain; otherwise fail and dead-letter.
- Late workers holding old tokens must be rejected even if a new worker has claimed the same run.

## 4. Separate mandatory idempotency work

Before any worker is enabled:
1. Pricing: persist a unique calculation key tied to orchestration run and pricing-input/rate-card version; under lock, return the existing calculation when the same run/input has already been calculated. Never generate a second calculation for a retry. If commercial inputs changed, require an explicit new calculation revision and evidence.
2. Finalization: persist a unique orchestration-run reference on the resulting shipment/quote or a dedicated mapping table; enforce uniqueness in the database. On retry, return the existing quote/version/shipment IDs without appending a new version/item/event.
3. Quote version/item/event writes must be atomic. A unique source key should prevent duplicate base items and `quote.finalized` events.
4. Replace the one-hour draft-shipment heuristic with a stable orchestration-run mapping.
5. Lease fencing and idempotent database effects are both required; neither substitutes for the other.

## 5. Concurrency and fault-injection test matrix

All tests must run against synthetic staging-only records in a transaction or disposable fixture namespace. Do not use real customer accounts or real commercial rates.

| ID | Scenario | Required assertion |
|---|---|---|
| QL-01 | Two workers claim concurrently | Exactly one receives a given run |
| QL-02 | Batch limit boundary | Claim never exceeds configured bound |
| QL-03 | Blank worker ID / invalid bounds | Rejected; no row mutation |
| QL-04 | Heartbeat with current token | Expiry extends within allowed ceiling |
| QL-05 | Heartbeat with wrong token | Rejected; row unchanged |
| QL-06 | Heartbeat after expiry | Rejected; row unchanged |
| QL-07 | Completion with current token | One terminal transition; active token cleared |
| QL-08 | Completion with stale token | Rejected; no state change |
| QL-09 | Worker A expires, Worker B claims | New token differs; A cannot complete |
| QL-10 | Crash before pricing commit | Transaction rollback leaves no partial calculation |
| QL-11 | Crash after pricing commit before worker ack | Retry returns same calculation ID; no duplicate calculation |
| QL-12 | Concurrent pricing attempts | One calculation per idempotency key |
| QL-13 | Crash after quote finalization commit before ack | Retry returns same quote/version/shipment; no duplicate rows/events |
| QL-14 | Concurrent finalizers | Unique constraints and locks permit one result |
| QL-15 | No active market | Run remains queued/awaiting_market_activation; no price fabricated |
| QL-16 | No approved effective rate card | Run remains queued/awaiting_rate; no quote sent |
| QL-17 | Invalid cargo/rate input | Controlled failed state; no partial quote |
| QL-18 | Retryable transient error | Bounded backoff; attempt count increments once per claim |
| QL-19 | Max attempts reached | One dead-letter record; no infinite retries |
| QL-20 | Expired lease recovery | Token invalidated and retry/dead-letter state correct |
| QL-21 | Duplicate enqueue | Same lease row returned; attempts/state not reset |
| QL-22 | Cancelled/terminal orchestration | Cannot be claimed or re-enqueued |
| QL-23 | Authenticated/anon direct RPC | Permission denied |
| QL-24 | Service-role worker with forged run identity | Rejected; run identity comes only from lease FK |
| QL-25 | Notification outbox atomicity | Outbox exists only with committed customer-visible quote |
| QL-26 | Transaction rollback during finalization/outbox | Neither quote nor outbox partially persists |

Evidence must include SQL assertions, transaction outcomes, returned token/state snapshots (tokens redacted), row counts and audit records. Do not include secrets or customer PII in artifacts.

## 6. Migration and release gates

- Generate migration with Supabase CLI in a proper local CLI environment; do not apply an ad-hoc/provisional migration.
- Review table grants, RLS, FK actions, check constraints, indexes and SECURITY DEFINER ownership/search_path.
- Apply only to staging after explicit authorization.
- Run QL-01 through QL-26 with synthetic fixtures and prove cleanup.
- Complete pricing/finalizer idempotency before deploying a worker.
- Deploy worker disabled; verify health and logs; enable schedule only after separate approval.
- Keep market activation, rate-card activation, customer notifications, live bookings and payments disabled unless independently approved and verified.

## 7. Current status

This document is a design contract and test plan, not implementation. No DDL, data writes, test fixtures, migrations, deployments, emails, schedules, market/rate activation or production changes were made.
