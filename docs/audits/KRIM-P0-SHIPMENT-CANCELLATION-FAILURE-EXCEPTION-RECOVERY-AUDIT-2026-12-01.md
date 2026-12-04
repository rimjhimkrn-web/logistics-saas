# KRIM P0 Shipment Cancellation, Failure, Exception Recovery and Capacity Release Audit — 2026-12-01

## Scope and method
Read-only inspection of production shipment status transition rules, privileged transition RPC, terminal-state triggers, partner-assignment terminal trigger, canonical and legacy capacity records, exception reporting/escalation, cron jobs, and live row counts. No RPCs were invoked, no data changed, and no migration or deployment was performed.

## Executive decision
**P0 implementation and controlled operations remain NO-GO.** The canonical shipment status matrix blocks several direct terminal transitions (including in_transit → delivered), and terminal shipment/assignment triggers release canonical capacity reservations and bindings with event/audit records. However, cancellation and terminal-state handling is incomplete as an operational workflow: the central shipment transition RPC is service_role-only, no dedicated authenticated customer/partner shipment cancellation RPC was found in the inspected public function inventory, cancellation transitions do not require a reason in the status matrix, and there is no demonstrated end-to-end handling for customer/partner notifications, quote/assignment unwind, driver assignment closure, dispute/refund handling, or failed/exception recovery. The legacy assignment capacity commitment is a separate synthetic capacity ledger and is not covered by the canonical capacity-release triggers.

## 1. Canonical shipment status transition matrix
The production `krim_shipment_status_transitions` matrix currently allows:
- draft → quoted; draft → cancelled
- quoted → confirmed; quoted → cancelled
- confirmed → assigned; confirmed → cancelled
- assigned → cancelled
- dispatched → cancelled; dispatched → exception
- in_transit → exception
- delivered → closed; delivered → exception

It explicitly disallows:
- assigned → dispatched through the generic transition table
- dispatched → in_transit through the generic transition table
- in_transit → delivered through the generic transition table

This is positive separation: delivery should be completed by the canonical POD review path, not generic shipment status mutation.

**Gap:** every currently allowed cancellation transition has `requires_reason=false`. Cancellation should require a non-empty, structured reason, actor identity, timestamp, initiator category, evidence/approval where appropriate, and a durable event.

## 2. Central transition RPC
- `public.krim_transition_shipment(bigint,text,text,jsonb)` is SECURITY DEFINER and EXECUTE is service_role-only (not anon/authenticated).
- It locks the shipment, reads current state, consults the configured transition matrix, checks the configured permission and reason requirement, then writes the transition and associated audit/history.
- This is not a client-facing cancellation endpoint by itself. A trusted server/Edge Function must authenticate the caller, derive the user's organization and permission from verified identity, enforce customer-versus-partner cancellation rights and business rules, and only then call the service-role transition.
- A service-role-only transition function is appropriate as an internal primitive, but there must be a narrow, fully audited public/server entry point for each permitted actor and lifecycle action. No such customer/partner shipment cancellation RPC was found in the bounded function inventory.

## 3. Canonical capacity release on terminal shipment
A trigger on `krim_shipments` runs after status UPDATE. The trigger function in schema `krim_internal` releases every held/confirmed `krim_capacity_leg_bindings` row for the shipment when the shipment becomes cancelled, completed, delivered or failed.
- If a linked reservation exists and is held/confirmed, it is set to released.
- Reservation and binding event rows are written.
- An audit event is written with shipment, binding, reservation and terminal reason.
- The function locks each binding and reservation.

Positive control: the shipment-level release trigger covers all canonical bindings for the shipment, not just the current assignment.

## 4. Canonical capacity release on terminal assignment
A trigger on `krim_shipment_partner_assignments` runs after UPDATE. It releases capacity when assignment status changes to rejected, cancelled, completed or failed, but only when `NEW.capacity_binding_id IS NOT NULL`.
- It releases the linked reservation if held/confirmed.
- It releases the binding and writes reservation, binding and audit events.

**Gap:** if an assignment has a canonical binding but the assignment's `capacity_binding_id` is null or stale while the binding is discoverable through another relationship, this trigger does not find it. Shipment terminal release is the fallback only when the shipment itself is transitioned terminal. Assignment rejection/cancellation can therefore leave a reservation active if the assignment binding pointer is missing or inconsistent. The trigger should resolve bindings by exact composite identity (assignment, shipment, leg, partner, reservation), and fail closed on mismatches.

## 5. Legacy synthetic capacity commitment is outside release triggers
- `krim_ensure_assignment_capacity_commitment()` creates a legacy `krim_partner_shipment_capacity_commitments` row when an assignment becomes accepted.
- It derives committed quantity from shipment weight and links to a partner quote; this is not the canonical physical reservation/binding.
- The terminal assignment and shipment release triggers operate on `krim_capacity_leg_bindings` and `krim_capacity_reservations`, not the legacy commitment table.
- No terminal-release trigger was found on `krim_partner_shipment_capacity_commitments`.
- Current production count is zero for this table, so there is no existing row to reconcile; nevertheless, the design can leave stale legacy `committed` rows when future assignments are cancelled/rejected/failed unless explicitly closed or the legacy table is retired.

## 6. Capacity hold expiry and exception escalation workers
Active production cron jobs:
- `krim-capacity-hold-expiry`: every 5 minutes, invokes `krim_internal_expire_capacity_holds(200)`.
- `krim-exception-escalation-worker`: every 5 minutes, invokes `krim_process_due_exception_escalations(100)`.
- `krim-partner-assignment-expiry`: every 5 minutes, expires partner assignment offers.

The capacity expiry worker uses row locks with `SKIP LOCKED`, expires held reservations with non-null expired hold deadlines, expires linked held/pending bindings, and records events. It does not expire held reservations with null `hold_expires_at`; this was identified in the earlier capacity audit. Cron definitions are active, but successful execution history, failure alerting and backlog SLOs were not verified in this audit.

## 7. Operational exception path
- `krim_report_operational_exception(bigint,text,text,text)` is SECURITY DEFINER and authenticated/service_role callable, not anon.
- It requires authenticated user, shipment ID, enumerated exception type, severity and description length 20–1,000 characters.
- It identifies an active partner assignment through active organization membership and permissions; driver reports must be tied to an active driver assignment. Ambiguous multiple assignments are rejected.
- It creates an open exception with exact shipment, leg, assignment and responsible partner references; writes an audit event and in-app notification.
- High/critical and cargo-damage/safety exceptions are marked as evidence-required.
- An AFTER trigger bridges exceptions to operational exception signals; escalation cron creates due escalation records and audit events.
- Acknowledgement RPC requires authenticated user and `compliance.manage`, and refuses to acknowledge already closed exceptions.

**Gap:** reporting an exception does not itself pause dispatch, revoke a current dispatch authorization, suspend the affected capacity binding/reservation, block shipment completion, or force an explicit revalidation/recovery decision. The bridge mirrors status but is not a dispatch/financial hold. Evidence-required is metadata/state, not proof evidence has been uploaded and reviewed. Exception resolution should require resolution code, reason, evidence and independent review for safety/cargo/security categories.

## 8. Quote and assignment rejection
- Trigger `krim_cancel_customer_quote_after_partner_rejection` fires when an assignment changes from offered to rejected and has a partner_quote_id.
- It cancels the most recent customer quote with status sent/accepted for that partner quote, cancels its latest sent/accepted version and writes a quote event.
- It does not itself demonstrate a full customer notification, alternate partner sourcing, reservation release, driver assignment closure, or a clear terminal state for the opportunity/assignment chain.
- The trigger's lookup is by partner_quote_id and status; it should be verified against exact shipment, customer organization and assignment identity before relying on it in a multi-tenant workflow.

## 9. Production data snapshot
- Shipments: draft 8, quoted 3, confirmed 6, closed 1.
- Shipment legs: assigned 1.
- Partner assignments: 0.
- Capacity reservations: 0.
- Capacity bindings: 0.
- Driver assignments: 0.
- Operational exceptions: 0.
- Legacy partner capacity commitments: 0.

The single closed shipment is not evidence of successful delivery; no canonical POD or delivery proof exists in the current snapshot. Empty operational tables mean there is no live record to reconcile, not that the future workflow is safe.

## 10. P0 remediation plan
1. Define explicit cancellation commands for customer, partner, operations and platform admin; enforce role, tenant, lifecycle, cutoff, reason and approval policy server-side.
2. Require reason and actor attribution for every cancellation and terminal transition; record immutable status history and notification outbox event in the same transaction.
3. On assignment rejection/cancellation/failure, release canonical capacity by exact identity and close legacy commitments (or retire the legacy table); close/reassign linked driver assignments and invalidate dispatch authorizations.
4. On shipment cancellation/failure, atomically stop new dispatch, revoke active authorizations, release reservations/bindings, update leg/assignment states consistently, and enqueue customer/partner/driver notifications.
5. Exception handling must create an operational hold where appropriate: block dispatch/completion, revoke stale authorization, require evidence/review for safety/cargo/security, and require an explicit recovery or cancellation decision.
6. Define financial treatment by state: no freight collection or partner settlement; do not create refunds/payables automatically. Record any direct partner/customer dispute separately pending legal/contract policy.
7. Fix assignment terminal capacity release to resolve the exact binding relationship even when `capacity_binding_id` is null/stale, and validate binding/reservation/assignment/partner/leg consistency before releasing.
8. Prohibit held reservations with null expiry, or define a safe explicit non-expiring hold policy and monitoring.
9. Verify cron run history, errors, backlog age, alert delivery and retry/dead-letter behavior.
10. Build disposable PostgreSQL negative tests and staging E2E for cancellation before/after dispatch, partial multi-leg cancellation, partner rejection, driver decline, capacity release, exception holds, stale authorizations, notification retry, concurrent cancellation and idempotent retries.

## Evidence limitations
Static production catalog and function inspection only. No cancellation or exception RPC was invoked, no RLS role simulation or multi-actor API test was run, no cron execution history was inspected, and no dynamic failure/recovery test was performed. Findings describe deployed logic and missing workflow guarantees, not actual customer harm or exploitation.
