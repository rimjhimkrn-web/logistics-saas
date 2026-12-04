# KRIM P0 — Execution-readiness evaluator and capacity commitment control audit
**Date:** 2026-12-01  
**Environment:** Production Supabase live catalog, function definitions, triggers and aggregate counts  
**Change status:** Documentation only. No database, permissions, application runtime, or deployment changes.

## Executive finding

A critical readiness-control defect is confirmed in the current production definitions.

The privileged readiness evaluator `krim_internal.evaluate_shipment_execution_readiness(bigint,uuid)` can record `overall_result='ready'` using shipment-wide existence checks. It does not prove that a confirmed capacity reservation and binding belong to the same exact assignment, partner, shipment and leg. It does not require current partner compliance to be clear (a `pending` compliance result is not blocking), and it treats any shipment document as satisfying documentation. It does not check exact-leg dispatch authorization, accepted driver assignment, verified driver/vehicle, or warehouse handover.

The privileged `activate_partner_assignment` function trusts the stored readiness row, does not re-evaluate it, and allows a null capacity-binding ID. Therefore a stale or overly broad readiness row can be treated as sufficient to activate an assignment. This is not proof the function has been exploited; the readiness table currently has zero rows and there are no assignments or capacity records.

## 1. Readiness evaluator — confirmed logic gaps

Function: `krim_internal.evaluate_shipment_execution_readiness(p_shipment_id bigint,p_evaluated_by uuid)`
- SECURITY DEFINER; EXECUTE service_role only (also owner/postgres).
- Locks shipment row and writes/upserts `krim_shipment_execution_readiness`.
- Returns `ready` when no entries were added to a JSON blocker array.

The current evaluator checks:

| Dimension | Current check | Defect |
|---|---|---|
| Commercial | Any `krim_commercial_commitments` row for shipment with status accepted/active | Does not bind commitment to the assigned partner, exact assignment/leg or quote |
| Capacity | Any shipment-level binding with status held/confirmed, otherwise any shipment-level reservation with held/confirmed | Does not require binding and reservation as a linked pair; does not bind partner, exact leg, assignment, availability, expiry or currentness |
| Partner | Any assignment for shipment in accepted/active | Does not require the same assignment/partner as the capacity or commercial evidence |
| Compliance | Blocks open holds or checks with blocked/failed status; otherwise sets pending | `pending` does not block overall readiness |
| Documentation | Any shipment document row | Does not check required document type, verification/review status, expiry, exact leg or owner |
| Driver/vehicle | Not checked | No road-driver, licence, vehicle, capacity or document readiness validation |
| Dispatch authorization | Not checked | No current exact-leg authorization validation |
| Handover/custody | Not checked | No warehouse handover or preceding-leg custody check |

A `ready` result from this evaluator is not a safe dispatch-readiness assertion.

## 2. Activation RPC — trusts stale readiness and accepts optional binding

Function: `krim_internal.activate_partner_assignment(bigint,bigint,uuid,text)`
- SECURITY DEFINER; EXECUTE service_role only.
- Requires an idempotency key and locks the assignment.
- Loads the readiness row by shipment ID and checks only `overall_result='ready'`.
- It does not call the readiness evaluator or compare `evaluated_at` against a freshness threshold.
- `p_capacity_binding_id` is optional. If non-null, the function checks that the binding belongs to the same shipment and leg and has held/confirmed status, but it does not require the linked reservation to be held/confirmed, verify partner/assignment identity, or verify expiry/currentness in this branch.
- If null, no binding validation occurs.
- It writes an activation record and sets assignment status active.
- `p_requested_by` is a caller-supplied UUID and is stored as the requester.

**Assessment:** The readiness row is too weak, stale by design unless explicitly refreshed, and activation can proceed without a capacity binding. The activation function should not be used as a production execution gate in its current form.

## 3. Assignment acceptance trigger manufactures a legacy commitment

Trigger: `trg_krim_ensure_assignment_capacity_commitment` on `krim_shipment_partner_assignments`, AFTER INSERT OR UPDATE OF status.

Function: `public.krim_ensure_assignment_capacity_commitment()`:
- Runs when assignment status changes to accepted.
- Requires positive shipment weight and a matching partner quote.
- Inserts a `krim_partner_shipment_capacity_commitments` row with:
  - `committed_quantity = shipment.total_weight_kg`
  - `capacity_unit = 'kg'`
  - `status = 'committed'`
  - `valid_until = partner_quote.valid_until`
  - metadata source `assignment_acceptance_guard`
- It does not select or decrement a specific partner capacity resource, lane, schedule, vehicle, vessel, container, warehouse slot or other physical availability.
- It then checks that the synthetic commitment row is current and has enough quantity.

This is not physical capacity reservation. It creates a legacy bookkeeping commitment from shipment weight and quote validity alone.

The legacy finalizer later consumes this record as proof of committed capacity. This explains the mismatch identified in the previous audit: the current acceptance trigger can satisfy the legacy finalizer without the canonical capacity reservation workflow.

## 4. Canonical capacity path and counter trigger

The canonical partner reservation RPC is stronger:
- derives partner identity from auth.uid();
- checks active membership and permission;
- requires accepted/active assignment and exact shipment-leg binding;
- validates partner compliance and capability;
- checks shipment and leg identity/status;
- selects eligible lane/resource availability;
- creates reservation and binding and links the binding to the assignment;
- uses idempotency and overbooking guards.

However, a BEFORE INSERT trigger `krim_attach_matching_capacity_commitment` may attach a matching legacy `krim_partner_capacity_commitments` record to the reservation when there is exactly one active match. This concerns the partner capacity resource counter ledger; it is distinct from the synthetic `krim_partner_shipment_capacity_commitments` assignment-level row created by the acceptance trigger. These similarly named tables must not be conflated.

The AFTER reservation counter trigger updates reserved/utilized counters and validates partner, lane, mode, unit and available capacity when a linked capacity commitment is present.

## 5. Current production record counts

Read-only counts:
- `krim_shipment_execution_readiness`: 0 rows (0 ready, 0 blocked)
- `krim_shipment_partner_assignments`: 0
- `krim_capacity_reservations`: 0
- `krim_capacity_leg_bindings`: 0
- `krim_partner_shipment_capacity_commitments`: 0

No current readiness row or assignment exists to demonstrate an actual bypass. The defect is in the deployed function/trigger definitions and should be fixed before onboarding live shipments.

## 6. Required P0 remediation

1. Replace shipment-wide EXISTS checks with exact joins across assignment, partner quote, commercial commitment, capacity reservation, capacity binding, shipment and exact leg.
2. Require reservation and binding as a linked pair with matching assignment, partner organization, shipment and leg; require current held/confirmed status, valid time window, and eligible availability/resource.
3. Require partner verification and current compliance to be explicitly clear; pending or missing checks must block execution.
4. Validate each required document type, owner, review status, and expiry; generic existence of one document is insufficient.
5. Make readiness stage-aware: sourcing/booking readiness must be separate from dispatch readiness. Do not require road driver resources for air/sea/rail; implement mode-specific gates.
6. For dispatch readiness require accepted exact-leg driver assignment and current driver/vehicle/licence/document checks for ROAD; require current exact-leg dispatch authorization and warehouse handover/custody where applicable.
7. Recompute readiness inside the activation/dispatch transaction; do not trust a previously stored row alone. Enforce a freshness/identity snapshot and lock relevant records.
8. Make a confirmed canonical capacity reservation/binding mandatory for activation; reject null binding IDs and validate the linked reservation and assignment identity.
9. Remove the acceptance trigger's synthetic assignment-level capacity commitment, or retain it only as a clearly non-executable commercial placeholder that cannot satisfy any dispatch or activation gate.
10. Trace all service-role callers and derive requester identity from verified context; never accept an arbitrary actor UUID from an untrusted caller.
11. Add real PostgreSQL negative tests for missing/wrong-leg/wrong-partner reservation, pending compliance, expired docs, missing driver, stale readiness, null binding, mismatched reservation, concurrency and idempotency.
12. Preserve audit events, assignment history, customer/partner notifications and retry handling during remediation.

## Limitations

- Live production catalog/function/trigger inspection and aggregate counts only; no rows inserted and no function invoked.
- No dynamic tests or exploit attempts; findings describe deployed logic, not observed abuse.
- Service-role-only execution still requires caller-chain review.
- No production/staging database, RLS, grants, data or deployment changed.
