# P0-B2l — Workflow runtime scope and registered action audit
**Date:** 2026-12-04  
**Scope:** Read-only inspection of production and staging workflow runtime functions, active workflow definitions, and aggregate execution records. No row-level customer data, event payloads, webhook payloads, secrets, or payment details were read.

## Executive finding
The production workflow runtime is real and scheduled, but its demonstrated scope is narrow: shipment lifecycle status events. It is not a general business-process engine for customer quote orchestration, partner sourcing, shipment booking, finance, or payment reconciliation. Workflow cron success must not be interpreted as those journeys being automated.

## Runtime path verified in production
The production database function `public.krim_internal_process_workflow_runtime_batch` performs these stages:
1. Dispatch pending domain events through active matching workflow triggers.
2. Materialize queued dispatches into durable workflow runs, run steps, and action executions.
3. Process the registered internal workflow action batch, including its own lease/retry/dead-letter handling.
4. Process/synchronize dead-letter replay queues and reconcile workflow runs.

The event dispatcher matches active triggers by exact event type, organization scope, and optional JSON condition. Dispatches and runs use idempotency keys. The materializer creates one action execution per active workflow step.

Production cron evidence from the preceding P0-B2k audit shows the runtime batch is invoked every minute and returned successful job responses throughout the retained seven-day window. That establishes the database batch is being called successfully, not that any particular business journey is complete.

## Active production workflow definitions
Read-only catalog inspection found six active workflow definitions, all triggered by `shipment.status_changed`:
- `shipment.lifecycle.assigned`: checkpoint + prepare partner notification.
- `shipment.lifecycle.confirmed`: checkpoint + prepare customer notification.
- `shipment.lifecycle.dispatched`: checkpoint + prepare customer notification.
- `shipment.lifecycle.delivered`: checkpoint + prepare customer notification.
- `shipment.lifecycle.exception`: checkpoint + create exception case + prepare customer notification.
- `shipment.lifecycle.in_transit`: checkpoint + evaluate delay risk.

All inspected workflow steps were active. No active workflow definition for customer quote request/pricing/finalization, partner invitation/quote response, booking conversion, invoice creation, payment capture, payment reconciliation, or Resend email delivery was found in this active workflow set.

## Executor capabilities and important environment difference
Production `public.krim_internal_execute_workflow_action(bigint)` has handlers for:
- `record_workflow_checkpoint`
- `create_exception_case`
- `evaluate_delay_risk`
- `prepare_customer_notification` / `prepare_partner_notification`

The notification handlers only mark a notification as prepared and explicitly state that external sending is blocked pending provider and recipient readiness. They do not send email or enqueue a verified delivery.

Staging has a lease-aware two-argument executor and deliberately fails notification actions with `UNSUPPORTED_ACTION`, stating that no verified record-enqueue handler exists. The legacy one-argument staging overload rejects calls with `lease_id_required`. This is a deliberate safety guard and should not be weakened to make a test pass.

The production and staging executor implementations therefore differ. Any future workflow action rollout must reconcile the deployed function versions and test the exact lease-aware execution path before release.

## Aggregate production execution evidence
Read-only grouped counts at audit time:
- Workflow runs: 9 completed.
- Workflow run steps: 18 completed.
- Action executions: 1 `evaluate_delay_risk` succeeded; 8 `prepare_customer_notification` succeeded; 9 `record_workflow_checkpoint` succeeded.
- Event rows: 22 processed `shipment.status_changed`; 1 processed `shipment.leg_assigned`.
- Workflow dispatches: 9 dispatched.
- Staging workflow run/step/action/event/dispatch tables returned no grouped rows.

These are aggregate counts only. The 8 notification-preparation actions are not proof of notification delivery. The 9 completed workflow runs are not proof of completed freight shipments or end-to-end customer journeys.

## Business process status matrix
| Process | Evidence from this audit | Status |
|---|---|---|
| Shipment status event dispatch | Active event dispatcher and shipment-status trigger definitions; production events processed | Operational for the narrow registered workflow path |
| Shipment lifecycle checkpoints | Registered and executed action type | Executed |
| Exception-case creation | Registered executor handler; no row-level outcome asserted here | Capability exists; execution not independently proven by aggregate counts |
| Delay-risk evaluation | Registered and one successful action execution | Executed as an evidence-waiting placeholder, not predictive ETA |
| Customer/partner notifications | Preparation actions execute; executor explicitly blocks external send | Prepared only; delivery not operationally proven |
| Customer quote orchestration/pricing/finalization | No active workflow definition/trigger in inspected set; separate quote path has no dedicated worker per P0-B2k | Not connected to this runtime |
| Partner sourcing/invitation/quote response | No active workflow definition/trigger in inspected set | Not connected to this runtime |
| Shipment booking/conversion | No active workflow definition/trigger in inspected set | Not connected to this runtime |
| Invoice/revenue/payment capture/reconciliation | No active workflow definition/trigger in inspected set | Not connected to this runtime |
| Customer email / Resend outbox delivery | No verified record-enqueue action; production Resend worker absent and staging worker unscheduled per P0-B2k | Not operationally proven |

## Risks and required next work
1. Treat workflow action registration as an allowlist. Do not add quote, payment, or external-notification actions until each has an approved contract, idempotency key, permission boundary, retry behavior, and evidence.
2. Reconcile production and staging executor implementations; staging's lease-aware executor should be the reviewed target, not the older unleased production overload.
3. Add separate event/workflow contracts for quote lifecycle and partner sourcing only after the typed request/quote lineage and finalization issues in P0-B2f through P0-B2i are resolved.
4. Implement notification record creation/outbox enqueue as a distinct action, then verify provider configuration, recipient eligibility, idempotency, delivery receipt, retries and failure handling. A “prepared” status must never be reported as “sent”.
5. Keep finance and payment processing outside generic workflow actions until quote/payment lineage and reconciliation are repaired. Do not infer quote links from shipment, amount, or timestamps.
6. Add staging acceptance tests with synthetic accounts and controlled fixtures for event matching, dispatch idempotency, action leases, stale lease rejection, retry/dead-letter behavior, and end-to-end audit evidence.
7. Re-run production/staging comparison after any approved code release. This audit did not deploy, merge, change schedules, or write database rows.

## Limitations
- This is a read-only snapshot of the two configured Supabase projects.
- No event payloads, customer identifiers, payment details, or provider secrets were inspected.
- No synthetic events or workflow actions were generated.
- Aggregate successful action counts do not prove external side effects.
- No browser tests, production customer journey tests, or provider delivery tests were run.
