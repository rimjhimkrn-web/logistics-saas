# Quote acceptance and finalizer — exact implementation delta

**Status:** Engineering patch specification, not a migration. No SQL in this document has been applied.
**Evidence:** Read-only function definitions from the production catalog on 2026-11-29.

## Exact production signatures

- public.krim_accept_global_quote(p_quote_id bigint) RETURNS public.krim_quotes
- public.krim_internal_finalize_partner_assignment(p_assignment_id bigint) RETURNS jsonb
- public.krim_respond_to_partner_assignment(p_assignment_id bigint, p_accept boolean, p_reason text DEFAULT NULL) RETURNS public.krim_shipment_partner_assignments

All three are SECURITY DEFINER with an empty search_path. Any replacement must preserve this security posture and schema-qualify every relation/function.

## Exact defects in the current customer quote acceptance function

1. Both assignment lookups filter by shipment_id + partner_quote_id + status but choose ORDER BY created_at DESC LIMIT 1. The production unique index on non-null partner_quote_id already makes a second assignment for the same partner quote impossible. Use the exact unique match and assert not found; do not select an arbitrary "latest" row.
2. The fresh acceptance EXISTS predicate checks partner quote ↔ assignment ↔ shipment ↔ partner organization, accepted statuses, quote amount/currency, active verified capability records, and shipment-level capability. It does not require an exact assignment leg binding when a multi-leg plan is active, nor does it compare opportunity award and plan-item linkage in this customer acceptance boundary.
3. It calls private.krim_partner_capability_covers_shipment(o.id, v_shipment.id) for every assignment. For an assignment linked to a specific leg, this is too broad. The partner acceptance RPC already performs exact-leg capability validation for active multi-leg plans; the customer acceptance RPC must repeat the check at the later acceptance boundary because partner capability/compliance can change in between.
4. In the already-accepted quote retry branch, a confirmed shipment invokes the finalizer, but an already-assigned shipment returns the quote without verifying current assignment/commitment coherence. Preserve no-op behavior; do not re-accept or mutate a stale assignment.

## Required replacement logic — customer acceptance

Before changing krim_quotes or transitioning the shipment:

- Lock the single assignment row matching shipment_id, partner_quote_id, accepted status. Require exactly one row. The unique partner_quote_id index is a catalog invariant; assert it remains valid/ready.
- Join and verify partner quote shipment/partner, quote amount/currency, opportunity shipment/leg, awarded status and awarded partner, and assignment leg.
- If an active multi-leg plan exists, require assignment.shipment_leg_id and partner_quote.shipment_leg_id to be the same; require the leg's shipment_id and leg_plan_item_id to resolve to an item in that active plan; compare leg sequence, origin, destination and transport_mode_id to the plan item; require the leg still be eligible for assignment/finalization. Call private.krim_partner_capability_covers_shipment_leg(partner_org_id, leg_id).
- If no active multi-leg plan exists but the assignment is explicitly leg-scoped, require quote/opportunity/assignment/leg bindings to agree and use the leg-specific capability helper. Use shipment-level capability only for a verified single-leg, non-leg-scoped route.
- Recheck partner organization active/registered-business/verified/compliance state and private.krim_partner_compliance_is_current() at the customer acceptance boundary.
- Lock and validate the logical commitment for the assignment before changing quote/shipment state: same partner, status committed, capacity_unit='kg', committed_quantity >= positive shipment.total_weight_kg, valid_until IS NULL OR valid_until > now(). The table already has UNIQUE(assignment_id), so do not add a duplicate uniqueness migration.
- After all preconditions pass, retain the current atomic transaction order: accept customer quote, transition shipment to confirmed, invoke finalizer. Any finalizer exception must roll back the quote and shipment transition.

For accepted-quote retries:
- Lock the exact accepted assignment and verify the same quote/shipment/partner/leg relationship.
- If shipment is confirmed, call finalizer; finalizer must revalidate current commitment and plan invariants.
- If shipment is already assigned, perform a read-only consistency validation and return the existing quote only if the assignment, leg and commitment remain coherent. Do not create duplicate events or mutate the accepted state.

## Required replacement logic — finalizer

The current finalizer does the following:
- Locks assignment and shipment.
- Returns idempotent success immediately for shipment.status='assigned' and assignment.status in ('active','completed'), before validating any commitment.
- Otherwise requires shipment confirmed, assignment accepted, partner_quote_id present.
- Selects a committed capacity commitment FOR UPDATE and checks only partner_organization_id.
- In multi-leg mode, changes this assignment/leg to active, counts ready plan items by assignment/partner/commitment status, and marks the shipment assigned when count equals plan total.
- In single-leg mode, marks assignment and shipment active/assigned and writes an audit event.

### Central commitment predicate

For every path, including idempotent retry and multi-leg readiness aggregation, a commitment is valid only if all are true:
- commitment.assignment_id = assignment.id;
- commitment.partner_organization_id = assignment.partner_organization_id;
- commitment.status = 'committed';
- commitment.capacity_unit = 'kg';
- shipment.total_weight_kg > 0;
- commitment.committed_quantity >= shipment.total_weight_kg;
- commitment.valid_until IS NULL OR commitment.valid_until > now().

Lock the commitment row before transition. The unique assignment_id index means at most one row can exist. Missing or invalid commitment must fail closed.

### Idempotent branch

Before returning idempotent success, validate:
- shipment and assignment relationship;
- assignment partner quote exists and matches shipment + partner;
- assignment leg, if present, belongs to shipment and active plan item;
- partner organization still matches assignment;
- current logical commitment passes the central predicate.

A replay must not update timestamps, status, legs or audit records. Return stable idempotent success only after read-only validation.

### Multi-leg aggregation

The ready-leg aggregate must count only plan items with:
- a shipment leg whose leg_plan_item_id is that item;
- leg shipment_id equal to this shipment;
- item belongs to the selected active plan;
- exact assignment for that leg and shipment;
- assignment partner matches leg partner;
- assignment status active/completed;
- commitment matches assignment partner, committed status, kg unit, sufficient current shipment weight and unexpired/null expiry.

Do not count stale, underweight, expired, wrong-partner or mismatched-plan commitments. A missing commitment on one leg means the shipment remains partially assigned; it must not be silently treated as a completed leg.

## Regression coverage to add before a migration is proposed

1. Customer acceptance on a valid single-leg route succeeds.
2. Customer acceptance on a multi-leg route with a partner capable of the overall shipment but not the assigned leg is rejected.
3. Customer acceptance with leg mode/endpoints mismatching the active plan item is rejected.
4. Customer acceptance with opportunity not awarded to the same partner and leg is rejected.
5. Capability or partner compliance revoked after partner acceptance but before customer acceptance is rejected.
6. Missing, wrong-partner, non-committed, non-kg, underweight or expired commitment is rejected atomically.
7. Shipment weight increase after commitment creation is revalidated and rejected if insufficient.
8. Idempotent finalizer replay with a valid commitment returns success without writes or duplicate audit events.
9. Idempotent finalizer replay with expired/released/underweight/mismatched commitment fails closed and makes no writes.
10. Multi-leg aggregation excludes a leg with stale/underweight/expired commitment.
11. Quote acceptance retries select the unique exact assignment; no ORDER BY/LIMIT fallback.
12. Foreign-tenant and missing shipment.update authorization continue to fail before any write.
13. Catalog tests assert unique/valid/ready indexes for partner_quote_id and commitment assignment_id, plus expected function owner, grants, SECURITY DEFINER and empty search_path.

## Caller interaction

The partner response RPC already validates exact leg capability when accepting a multi-leg offered assignment and writes the logical commitment through the assignment trigger. Do not duplicate that creation logic. The later customer acceptance boundary must revalidate capability/commitment because the state can change after partner acceptance.

The partner response RPC also has an idempotent branch for already accepted/active assignments. Keep its no-op behavior; ensure the finalizer itself is safe when invoked.

## Deployment gate

No direct SQL execution against either production or staging is authorized by this document. Before generating a migration:
- retrieve exact source migrations and dependency/caller inventory;
- reconcile the production/staging migration baseline/checkpoint discrepancy;
- build a schema-faithful disposable test fixture;
- run all regression tests and verify rollback/concurrency;
- compare function ACLs, owner, search_path, triggers, indexes and RLS;
- review the generated migration independently.

Do not enable booking, market activation or freight payment collection as part of this work.
