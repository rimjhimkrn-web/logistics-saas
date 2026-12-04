# P0-B2 — Quote orchestration worker safety review

**Audit date:** 2026-12-04  
**Environment:** Supabase staging project `qrpcivhdxobiaofppbkl` (read-only)  
**Scope:** Existing quote orchestration, network capability, pricing and quote finalization functions.  
**Change status:** Documentation only. No writes, migrations, deployments, schedule changes or provider calls.

## Executive conclusion

A quote worker must **not** be enabled yet. The current database has the component RPCs, but there is no safe, complete worker contract. In particular:

1. No dedicated quote worker or quote-specific scheduled job was found.
2. The orchestration run table has no worker lease, lease expiry, attempt counter or explicit claim token.
3. The network capability checker and pricing calculator both mutate run state, but there is no demonstrated atomic claim/ownership protocol coordinating multiple workers.
4. The quote finalizer is not idempotent when called twice for the same run: it creates another quote version, quote item and quote event even when the run already contains a `quote_id`.
5. Pricing is more retry-safe than finalization: once the pricing run is `completed`, the calculator returns the existing run status rather than inserting a second calculation. This still needs concurrency and runtime tests.
6. Staging has zero active markets/locations/rate cards and zero quote orchestration rows, so there is no valid live route on which to demonstrate pricing.

The correct next step is to harden the database processing contract before creating a scheduled or Edge Function worker. A worker that merely calls the current RPCs on a timer could duplicate quote versions or process the same run concurrently.

## Verified database contract

### Orchestration run structure

The live staging `krim_quote_orchestration_runs` table currently has:

- `id`, `booking_request_id`, `quote_id`, `run_number`
- `status`, `stage`, `requested_by`
- `input_snapshot`, `result_summary`
- `started_at`, `completed_at`, `created_at`

It does **not** have worker lease owner/token, lease expiry, heartbeat, attempt count, next retry time or a stable idempotency key. There is no safe way for an external worker to claim and recover work using a lease contract today.

### Network capability

`krim_internal_check_network_capability(bigint)`:

- Reads the run snapshot and validates active transport mode, active origin/destination locations, eligible registered-business partner capability, current verification/compliance, and network capacity.
- Requires a partner and capacity match; it uses the same partner set for capability and capacity.
- When no partner/capacity is available, it records `network_capability=unavailable`, sets stage to `matching` and leaves the run queued.
- When available, it records `network_capability=available`, sets stage to `pricing` and leaves the run queued.
- It locks the run row while executing, but this row lock is not a durable cross-request worker lease.

### Pricing

`krim_internal_calculate_quote_pricing(bigint)`:

- Accepts queued/running runs and returns the current status for other states.
- Requires positive cargo weight, active locations with market mappings, both markets to pass the activation gate and active market settings.
- Selects only a currently effective rate card with commercial evidence, commercial approval and a permitted tax-treatment value.
- Returns explicit queued states `awaiting_market_activation` or `awaiting_rate`; it does not invent a price.
- On successful calculation, inserts a pricing calculation row and marks the orchestration run completed with the calculation ID and result snapshot.
- Once the run is completed, a subsequent call returns its current status rather than recalculating. Confirm this behavior with concurrent and retry integration tests before release.

### Quote finalization — critical idempotency defect

`krim_internal_finalize_quote_from_orchestration(bigint)`:

- Requires a completed pricing run and reads the calculation ID from `result_summary`.
- Creates or reuses a recent draft shipment and creates or reuses an active quote for that shipment.
- Then unconditionally inserts a new `krim_quote_versions` row, a new `krim_quote_items` row and a `krim_quote_events` row.
- It writes `quote_id`, `shipment_id` and `quote_version_id` back into the orchestration run only at the end.
- It does not first return an existing finalization result when `result_summary.quote_id` is already present.
- Consequently, a retry after a timeout or a duplicate concurrent invocation can append duplicate quote versions/items/events. The existing row lock serializes calls but does not make the second call idempotent.

**Release blocker:** finalization must become idempotent under retries and concurrency before any automated worker calls it.

## Worker design required before implementation

### P0-B2a — Atomic claim and recovery

Add a reviewed database lease contract, not an in-memory lock:

- Add worker lease token/owner, lease expiry, attempt count, next retry timestamp and last error metadata to orchestration runs, or create a dedicated worker-lease table with a unique run constraint.
- Add a service-role-only claim RPC using `FOR UPDATE SKIP LOCKED` that claims a bounded batch of eligible queued runs and assigns a random lease token plus expiry.
- Every processing/complete/fail operation must present the matching unexpired lease token.
- Expired leases must be recoverable, with bounded retries and a terminal dead-letter/failure state.
- A second worker must never process a run already claimed by another live lease.

### P0-B2b — Idempotent processing

- Make pricing calculation idempotent using a stable run-level key and a unique constraint, or a locked check for an existing calculation linked to the orchestration run.
- Make finalization return the already persisted quote/version/shipment when the run is already finalized.
- Enforce one finalization result per orchestration run at the database level where practical.
- Ensure a failed transaction leaves no partial quote/version/item/event artifacts.
- Define retry policy for `awaiting_market_activation`, `awaiting_rate`, `network unavailable`, transient errors and terminal invalid input.

### P0-B2c — Worker orchestration

The worker should process only claimed runs and follow this sequence:

1. Validate lease token and current run state.
2. Run network capability checks; if unavailable, release to a bounded retry state without pricing.
3. Run pricing; preserve `awaiting_market_activation` and `awaiting_rate` as explicit waiting states.
4. Finalize only after successful pricing and only once.
5. Emit a durable quote-ready event in the same transaction as finalization (or use a transactional outbox written by the finalizer).
6. Record every outcome and release/complete the lease.
7. Never treat a queued run, calculated price, or sent quote as a booked shipment or payment.

### P0-B2d — Scheduling and operations

- Prefer a controlled server-side schedule or protected worker invocation with a narrowly scoped secret.
- Do not expose a worker endpoint publicly or allow arbitrary run IDs from unauthenticated requests.
- Set batch size, execution timeout, lease duration, retry backoff, dead-letter alerts and replay controls.
- Add monitoring for queue age, waiting-on-market/rate states, repeated failures and dead letters.
- Use synthetic staging records and an explicitly approved pilot route/rate card only after market/country compliance review.

## Acceptance tests

| ID | Test | Pass condition |
|---|---|---|
| W01 | Two workers claim the same queued batch | A run is leased to one worker only. |
| W02 | Worker crashes after claim | Lease expires and run is safely recoverable. |
| W03 | Worker submits expired/wrong lease token | Processing rejected. |
| W04 | Network unavailable | Run remains explicitly waiting for partner/capacity; no quote is created. |
| W05 | Market not activated | Explicit waiting state; no price or quote. |
| W06 | No approved rate card | Explicit waiting state; no price or quote. |
| W07 | Valid approved rate | One calculation linked to the run. |
| W08 | Pricing retry after success | Same calculation ID returned; no duplicate calculation. |
| W09 | Finalizer called twice | Same quote/version returned; no extra version/item/event. |
| W10 | Two concurrent finalizers | Exactly one finalization result. |
| W11 | Failure between finalization steps | Transaction rolls back all partial artifacts. |
| W12 | Quote-ready outbox emission | Exactly one event per finalized quote version. |
| W13 | Transient error | Bounded retry with next_retry_at and audit evidence. |
| W14 | Max attempts exceeded | Dead-letter/terminal failure plus operator alert. |
| W15 | Full synthetic run | Network → pricing → quote → outbox completes with traceable IDs. |

## P0-B1 CI result

The PR #297 Deno type-check workflow completed successfully for the customer quote-request Edge Function. This confirms compile/type-check only; it does not validate the provisional SQL migration, Edge Function runtime, authentication, RLS, concurrency or end-to-end processing.

The separate static-link audit workflow for the same PR failed its enforcement step because of known existing repository link findings; this is unrelated to the Deno type-check result.

## Current staging readiness

- Active markets: 0
- Active locations: 0
- Effective approved pricing rate cards: 0
- Quote orchestration runs: 0
- Pricing calculation runs: 0
- Customer quotes: 0
- Partner quotes: 0

## Safety / release gates

- Do not schedule or deploy a quote worker until lease/claim and idempotent finalization are implemented and tested.
- Do not activate routes or rate cards as a shortcut. Market and compliance activation requires separate evidence and approval.
- Do not send quote-ready customer messages until a transactional outbox is connected to successful finalization and delivery retries are tested.
- Keep booking, freight collection, payment, settlement and partner payouts disabled pending their separate legal, finance and operational release gates.
- No production changes, database writes, migrations, deployments or emails were performed during this review.
