# P0-B2m — Business event integration and journey handoff audit
**Date:** 2026-12-04  
**Scope:** Read-only production inspection of event-emitting triggers, workflow dispatch integration, quote/partner/payment trigger behavior, and business journey handoffs. No row-level customer data, payment payloads, secrets, or external messages were inspected.

## Executive conclusion
KRIM has a working event-to-workflow path for shipment status changes. The inspected production event bridge is not a universal business-event bus: quote creation writes an audit event rather than a workflow event; partner opportunity/quote triggers enforce leg-scoped sourcing rules rather than dispatching workflows; payment triggers perform limited legacy financial/notification side effects. The customer quote-to-partner-to-shipment-to-revenue journey is therefore not joined end-to-end by the workflow runtime.

## Verified event paths

### 1. Shipment status → event bus → workflow runtime
- `krim_shipments` has an AFTER UPDATE OF status trigger, `krim_shipment_status_event`, calling `krim_internal_emit_shipment_status_event()`.
- The emitter ignores no-op status updates and inserts a `krim_events` record with event type `shipment.status_changed`, entity type `shipment`, organization scope, actor, timestamp, and a small status-transition payload.
- The event is inserted as `pending`; the production workflow runtime dispatches it to active matching workflow triggers.
- P0-B2l found six active workflows, all triggered by this event type, and production aggregate evidence of 22 processed shipment status events, 9 dispatched workflows, 9 completed runs and 18 completed steps.
- Shipment status writes also have readiness, corridor/market activation, capacity, leg initialization, audit, history and operational snapshot triggers. These enforce operational invariants or record history; they are not proof of a customer booking or delivery notification.

### 2. Quote creation → audit log only
- `krim_quotes` has an AFTER INSERT trigger `trg_krim_quote_creation_audit`.
- Its handler `krim_log_quote_creation()` inserts a `krim_audit_events` record of type `quote_created`.
- This is audit evidence, not a `krim_events` business event and not a workflow dispatch.
- No quote lifecycle trigger connecting quote sent/accepted/rejected/expired to the active workflow runtime was found on `krim_quotes` in the inspected production trigger set.
- P0-B2i and P0-B2j separately established unresolved quote/payment linkage and limited caller integration.

### 3. Partner opportunities and partner quotes → guardrails, not orchestration
- `krim_partner_opportunities` and `krim_partner_quotes` have BEFORE triggers enforcing leg-sourcing state and leg-scoped opportunity/quote consistency.
- These are valuable integrity guards, but the inspected trigger set does not emit a workflow event or automatically invite a partner, collect a bid, or assemble a customer quote.
- P0-B2i reported three production partner opportunities but zero partner quotes and zero shipment-partner assignments at audit time.

### 4. Payment state → limited legacy financial side effects
- `payment_orders` has triggers for updated-at, transaction synchronization, customer payment notification, and financial synchronization.
- `payments` has an AFTER INSERT OR UPDATE OF status trigger `payment_financial_trigger`, calling `create_financial_after_payment()`.
- That handler inserts a `shipment_financials` row when a payment becomes paid, using the payment shipment reference and setting partner_cost to zero, with `ON CONFLICT DO NOTHING`.
- A separate payment-order trigger marks existing shipment financials paid when a payment order transitions to paid.
- These trigger effects do not repair the missing quote-to-payment foreign-key lineage identified in P0-B2i. Shipment association is not sufficient evidence to infer which quote a payment settles.
- The zero partner-cost default is a material accounting limitation: it must not be interpreted as a verified margin, partner settlement, or complete revenue ledger. Review this behavior before enabling any KRIM-collected freight payment flow.
- The customer payment notification trigger writes to the in-app `notifications` table; it is not proof of email or provider delivery.

## Journey integration matrix
| Journey transition | Current verified handoff | Finding |
|---|---|---|
| Shipment status update → domain event | Trigger emits `shipment.status_changed` to `krim_events` | Connected |
| Domain event → workflow dispatch | Runtime matches active triggers and materializes runs | Connected for shipment status |
| Quote created → audit | `quote_created` inserted in `krim_audit_events` | Audit only; not workflow event |
| Quote status → customer/partner workflow | No corresponding active workflow trigger found in inspected set | Not connected |
| Partner opportunity → partner invitation | Leg-scoped guard triggers; no automatic invitation handoff verified | Not connected |
| Partner quote → customer quote assembly | No verified event/workflow bridge; production partner quote count was zero in P0-B2i | Not connected |
| Quote acceptance → shipment/payment lineage | Multiple paths exist; source lineage and caller integration unresolved | Unsafe to unify without typed identity |
| Payment paid → legacy financial record | Trigger updates/inserts shipment financial rows | Partial legacy side effect; not full accounting |
| Payment paid → in-app notice | Trigger writes to notifications | In-app side effect only; not external delivery |
| Revenue/referral fee → KRIM income record | No verified event/ledger handoff established by this audit | Not proven |

## Required remediation sequence
1. **Do not create a generic trigger on every business table.** Define a versioned domain-event contract for quote lifecycle, partner opportunity/invitation, partner quote submission, assignment, booking conversion, invoice and payment reconciliation.
2. **Resolve typed quote/request lineage first.** Implement the P0-B2f through P0-B2i design: explicit source identity, canonical finalization receipt, stable shipment mapping, and durable quote/payment relationship. Do not infer links by amount, time, or shipment alone.
3. **Add an outbox-backed event publisher.** Each business transaction should atomically record its event/outbox row; the worker should claim with leases, use idempotency keys, record attempts and dead-letter permanent failures. Keep the current shipment status event path stable while introducing new event types.
4. **Build partner sourcing as a separate controlled workflow.** A qualified request should create a typed sourcing task/opportunity, invite only verified eligible partners, collect authenticated quotes, validate currency/coverage/capacity, and assemble customer-presentable offers. No auto-award or booking without customer acceptance and required approvals.
5. **Build quote acceptance and shipment conversion as one idempotent business transition.** Persist source request, quote, shipment and acceptance receipt using real foreign keys and unique constraints. Preserve current shipment triggers and guards.
6. **Separate payment processing from accounting recognition.** Require quote-linked payment orders, verified provider webhook evidence, reconciliation, refunds/chargebacks handling, invoice/application records and a double-entry or otherwise reviewed ledger before activating KRIM freight collection.
7. **Review legacy financial trigger semantics.** In particular, verify the `partner_cost = 0` default and `ON CONFLICT DO NOTHING` behavior against accounting requirements; do not use resulting rows as proof of margin or partner settlement.
8. **Use synthetic staging fixtures and evidence.** Test event emission, duplicate delivery, transaction rollback, lease expiry, retry/dead-letter, partner invitation authorization, quote acceptance, shipment conversion, payment reconciliation and audit lineage. No production test event should be generated.

## Safety and limitations
- Read-only production catalog/function inspection only.
- No database writes, DDL, migrations, fixtures, deployments, cron changes, secrets/config changes, emails, webhook replay, payment action, merges or production modifications.
- No production customer journey was executed.
- Trigger presence proves configured database behavior, not that all business journeys have valid data or successful external outcomes.
- The payment trigger's financial insert is a legacy side effect, not a complete revenue/accounting system.
