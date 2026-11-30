# KRIM quote acceptance and assignment finalization remediation

**Date:** 2026-11-29  
**Status:** Proposed only — not executable / not deployed  
**Environment evidence:** Read-only production catalog and function-definition inspection  
**Release decision:** NO-GO until implementation, isolated regression tests, schema-history reconciliation, and staging verification pass.

## Scope

This note defines a narrow remediation for the existing customer quote acceptance and partner assignment finalization chain. It does not change the customer booking creation defect, market activation, partner physical-capacity reservation, or dispatch workflow.

Do not apply SQL from this note directly to production. The production/staging migration ledgers are not directly replayable and must be reconciled first.

## Verified current architecture

1. krim_accept_global_quote(bigint) locks the customer quote and shipment, checks customer organization access and shipment.update, verifies the customer quote and accepted partner quote/assignment, then transitions the shipment to confirmed and calls krim_internal_finalize_partner_assignment(bigint).
2. Assignment-write integrity trigger private.krim_guard_partner_assignment_quote_integrity() requires partner quote, opportunity, shipment and partner organization to match. If shipment_leg_id is non-null, it must belong to the same shipment.
3. Trigger trg_krim_ensure_assignment_capacity_commitment creates a logical commitment when an assignment becomes accepted. It checks positive shipment weight, matching partner quote, partner organization, committed status, quantity at least shipment weight, and quote expiry at creation time.
4. Physical reservation is a separate downstream stage. krim_partner_reserve_shipment_leg_capacity(...) uses the leg-specific capability helper and creates physical reservation/binding records. Do not move physical reservation into customer quote acceptance.
5. private.krim_partner_capability_covers_shipment(org_id, shipment_id) checks the shipment's overall requested mode and overall endpoints. private.krim_partner_capability_covers_shipment_leg(org_id, leg_id) checks the exact leg's mode, endpoints, weight and verified capability.

## Confirmed gaps

### A. Acceptance validates overall shipment capability instead of exact assigned leg

The fresh acceptance branch currently calls private.krim_partner_capability_covers_shipment(o.id, v_shipment.id), even when the assignment is linked to a particular leg of a multi-leg plan. For a multi-leg route, the partner must be validated against the exact leg it is accepting.

**Required rule:**
- Lock and load the selected assignment and its leg before validating capability.
- If an active multi-leg plan exists, require a non-null shipment_leg_id, require the leg to belong to the shipment and to the active plan, and call private.krim_partner_capability_covers_shipment_leg(partner_org_id, shipment_leg_id).
- If no active multi-leg plan exists, validate against the shipment-level helper only when the route is a valid single-leg plan. If a leg is explicitly linked, validate the linked leg rather than ignoring it.
- Fail closed if the route plan or leg relationship is ambiguous or inconsistent.

### B. Finalizer checks commitment status and partner, but not quantity or expiry

The finalizer selects a commitment with status='committed' and checks the partner organization. It does not re-check that committed_quantity >= shipment.total_weight_kg or that valid_until IS NULL OR valid_until > now().

**Required rule:**
- Lock the commitment row by assignment ID.
- Require exactly one commitment (backed by a catalog uniqueness invariant).
- Require matching assignment partner organization.
- Require status committed.
- Require committed quantity to be at least the current positive shipment weight, with explicit kg unit semantics.
- Require the commitment to be unexpired.
- Raise a constraint/state error before changing assignment, shipment, leg, opportunity, or audit rows if any invariant fails.

### C. Multi-leg completion aggregation also omits commitment quantity/expiry

The multi-leg v_ready_legs aggregation currently joins commitments by assignment and checks partner and status='committed', but does not check committed quantity against current shipment weight or expiry. A stale/under-sized commitment can therefore count toward route completion.

**Required rule:** apply the same current commitment predicate in the ready-leg aggregation, and do not count a leg as ready if the commitment is expired, underweight, or mismatched.

### D. Idempotent finalizer returns before revalidating commitment and route linkage

When shipment is already assigned and assignment is active or completed, the finalizer returns idempotent success before loading/revalidating the commitment or checking the active leg plan. Preserve harmless no-op replay, but first verify persisted assignment ↔ shipment ↔ leg ↔ partner ↔ current commitment coherence. The replay must not mutate stale state or claim readiness when the commitment is invalid.

### E. Quote acceptance chooses a latest assignment rather than explicitly locking the unique match

A valid unique index on non-null partner_quote_id and a valid partial unique active-leg index exist. Keep these as schema invariants. Replace ORDER BY created_at DESC LIMIT 1 with an explicit exact-match selection and fail closed if no row is found; assert the relevant unique indexes are valid/ready in catalog tests. Do not attempt to seed impossible duplicate rows while those constraints are active.

## Implementation design

Keep the public RPC signatures stable unless dependency inventory proves a signature change is required.

1. In krim_accept_global_quote, lock the exact assignment row selected by shipment_id + partner_quote_id + partner organization + accepted status; verify the quote/opportunity relationship and exact leg-plan binding.
2. Validate the partner's active/verified/compliant organization state and current capability against the exact leg (multi-leg) or valid single-leg shipment.
3. Lock and validate the logical capacity commitment before transitioning the customer quote/shipment.
4. Keep all writes in the same transaction: quote accepted, shipment confirmed, assignment finalization, leg/plan updates and audit event must roll back together if any check fails.
5. In krim_internal_finalize_partner_assignment, centralize commitment validation so both single-leg and multi-leg paths use the same predicate. Revalidate before the idempotent return; for already-completed replay, return stable success only if the persisted relationship remains valid.
6. In multi-leg readiness aggregation, count only assignments with exact plan-item/leg linkage, matching partner, active/completed assignment state, and a current sufficient logical commitment.
7. Do not require physical capacity reservation at customer quote acceptance. That remains a later pre-dispatch gate.

## Regression test matrix

### Customer quote acceptance
- Valid single-leg route and exact partner capability → accepted.
- Multi-leg assignment whose leg mode differs from shipment-level requested mode → exact-leg helper controls the result.
- Partner supports shipment overall mode but not assigned leg mode → rejected; no quote/shipment/assignment mutation.
- Missing leg on active multi-leg plan → rejected.
- Leg belongs to another shipment or is not part of active plan → rejected.
- Inactive/unverified/non-compliant partner or expired capability → rejected.
- Foreign tenant and missing shipment.update permission → rejected.
- Expired customer quote → existing expiry behavior retained.
- Missing/mismatched logical commitment → rejected atomically.

### Finalizer commitment validation
- Missing commitment → rejected.
- Wrong partner organization → rejected.
- Non-committed status → rejected.
- Commitment quantity below current shipment weight → rejected.
- Commitment expiry in the past → rejected.
- Exact partner, committed status, sufficient kg quantity, no expiry/current expiry → succeeds.
- Shipment weight increases after commitment creation → finalization revalidates and rejects if commitment is now insufficient.

### Multi-leg aggregation
- Every plan item has exact active assignment and sufficient current commitment → shipment becomes assigned.
- One leg has expired, underweight, missing, or wrong-partner commitment → it is not counted as ready; shipment remains partially assigned.
- Plan item/leg mapping mismatch or duplicate/ambiguous plan binding → fail closed.

### Idempotency and concurrency
- Replaying successful acceptance/finalization does not duplicate audit events or alter state.
- Replay after commitment expiry/revocation does not claim new readiness or perform further mutation.
- Concurrent customer acceptance calls serialize on quote/shipment/assignment locks.
- Concurrent commitment mutation is serialized by row lock; no stale read can pass.
- Every rejected transition leaves quote, shipment, assignment, leg, opportunity and audit rows unchanged.

### Catalog assertions
- uq_krim_partner_assignment_partner_quote exists, is unique, valid and ready with its expected partial predicate.
- uq_krim_active_partner_assignment_per_leg exists, is unique, valid and ready with its expected status predicate.
- Commitment uniqueness by assignment is enforced.
- SECURITY DEFINER owner, grants, and empty/controlled search_path remain as intended.

## Required verification sequence

1. Inventory all callers/dependencies and exact overloads on both production and staging.
2. Reconcile migration baseline/checkpoint provenance; do not replay production migrations into staging blindly.
3. Prepare migration against exact live definitions, preserving owner, grants, search_path, trigger behavior and function return shape.
4. Run isolated PostgreSQL tests using schema-faithful fixtures; test rollback and concurrency.
5. Compare function definitions, triggers, indexes, ACLs and RLS between staging and production before promotion.
6. Apply only to staging after explicit review; execute positive and negative end-to-end tests with synthetic fixtures and controlled teardown.
7. Production promotion requires separate approval and verified corridor/customer/partner readiness.

## Explicit non-goals

- Do not enable BOOKING_CREATION_RELEASED.
- Do not weaken or disable market/corridor/country-pack guards.
- Do not create or mutate production partner, shipment, capacity, reservation, quote or customer records.
- Do not move physical capacity reservation into quote acceptance.
- Do not enable freight collection or partner settlement.
- Do not merge PR #245 or deploy this proposal automatically.
