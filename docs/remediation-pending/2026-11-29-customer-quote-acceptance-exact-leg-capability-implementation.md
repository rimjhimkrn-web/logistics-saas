# Customer quote acceptance — exact shipment-leg capability remediation

Status: draft only; not deployed.

## Evidence checked on 2026-11-29

Read-only inspection of production and staging found that both live definitions of `public.krim_accept_global_quote(bigint)` still call the shipment-wide helper `private.krim_partner_capability_covers_shipment(o.id, v_shipment.id)`.

The production schema confirms:
- `krim_shipment_partner_assignments.shipment_leg_id` is NOT NULL.
- `krim_partner_quotes.shipment_leg_id` is nullable.
- `krim_shipment_legs` has `id`, `shipment_id`, and `leg_plan_item_id`.
- `krim_shipment_leg_plans` has `shipment_id`, `plan_version`, `status`, and `total_legs`.
- `krim_shipment_leg_plan_items` has `id` and `plan_id`.
- The exact-leg helper signature is `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)`, arguments `p_organization_id`, `p_shipment_leg_id`.
- The helper's ACL is postgres-only. The acceptance RPC is SECURITY DEFINER owned by postgres, so its owner can invoke the helper. Preserve the existing acceptance RPC ACL: postgres, authenticated, and service_role.

Staging's acceptance RPC has additional quote-version and quote-event logic absent from production. Do not replace the staging function with the production body; make the same narrow predicate correction in each environment's own canonical source once migration provenance is reconciled.

## Required acceptance predicate change

In the new-acceptance `EXISTS` predicate, replace:

```sql
AND private.krim_partner_capability_covers_shipment(o.id, v_shipment.id)
```

with:

```sql
AND a.shipment_leg_id IS NOT NULL
AND pq.shipment_leg_id = a.shipment_leg_id
AND EXISTS (
  SELECT 1
  FROM public.krim_shipment_legs l
  WHERE l.id = a.shipment_leg_id
    AND l.shipment_id = v_shipment.id
    AND (
      NOT EXISTS (
        SELECT 1
        FROM public.krim_shipment_leg_plans p
        WHERE p.shipment_id = v_shipment.id
          AND p.status = 'active'
          AND p.total_legs > 1
      )
      OR EXISTS (
        SELECT 1
        FROM (
          SELECT p.id
          FROM public.krim_shipment_leg_plans p
          WHERE p.shipment_id = v_shipment.id
            AND p.status = 'active'
            AND p.total_legs > 1
          ORDER BY p.plan_version DESC
          LIMIT 1
        ) active_plan
        JOIN public.krim_shipment_leg_plan_items pi
          ON pi.plan_id = active_plan.id
        WHERE l.leg_plan_item_id = pi.id
      )
    )
)
AND private.krim_partner_capability_covers_shipment_leg(
  o.id, a.shipment_leg_id
)
```

This fails closed when the accepted provider quote has no leg binding or names a different leg. That is intentional until an explicit, tested legacy compatibility rule is approved. A partner capability for another leg cannot satisfy this acceptance gate.

## Accepted-quote retry

The existing accepted-quote retry path finds an accepted/active assignment and may call the finalizer if the shipment is still confirmed. Before that branch returns, add a durable relationship check that verifies all of the following without requiring a capability to remain current for an already-assigned shipment:

```sql
IF NOT EXISTS (
  SELECT 1
  FROM public.krim_partner_quotes pq
  JOIN public.krim_shipment_partner_assignments a
    ON a.partner_quote_id = pq.id
   AND a.shipment_id = pq.shipment_id
   AND a.partner_organization_id = pq.partner_organization_id
  JOIN public.krim_shipment_legs l
    ON l.id = a.shipment_leg_id
   AND l.shipment_id = a.shipment_id
  WHERE pq.id = v_quote.partner_quote_id
    AND pq.shipment_id = v_shipment.id
    AND pq.status = 'accepted'
    AND a.id = v_assignment_id
    AND pq.shipment_leg_id = a.shipment_leg_id
) THEN
  RAISE EXCEPTION USING errcode='55000',
    message='Accepted quote has no durable matching provider quote, assignment and shipment leg';
END IF;
```

If shipment status is still `confirmed`, the existing finalizer must perform the current capability, commitment and physical-reservation checks before it finalizes. If the shipment is already `assigned`, this retry remains read-only and must not fail only because a capability's effective window has since elapsed.

## Preserve

- Customer organization access and `shipment.update` permission checks.
- Quote expiry and shipment-state checks.
- Partner active/verified/compliance checks already present in each environment's canonical function.
- Amount and currency equality.
- Row locks, state transitions, audit events, quote version/event writes and idempotency behavior.
- Function return type, SECURITY DEFINER, empty search_path, owner and existing ACLs.
- KRIM's direct customer-to-provider freight payment model; do not add KRIM freight collection or settlement.

## Required behavioural tests

1. Exact matching leg, matching mode/endpoints/weight and verified active capability: acceptance succeeds.
2. Capability only on a different leg: acceptance rejects and leaves customer quote `sent`, shipment `quoted`.
3. Provider quote `shipment_leg_id` NULL: reject until an approved compatibility rule exists.
4. Provider quote leg differs from assignment leg: reject.
5. Assignment leg belongs to another shipment: reject.
6. Active multi-leg plan: assignment leg must reference an item from the latest active plan.
7. Wrong mode, origin, destination, weight, expired or unverified capability: reject.
8. Missing/inactive/uncleared partner: reject.
9. Customer without organization access or `shipment.update`: reject.
10. Accepted retry while shipment confirmed: finalizer performs current checks, no duplicate acceptance event.
11. Accepted retry after shipment assigned: returns idempotently only when quote/assignment/leg linkage is intact; no duplicate transition or event.
12. Every rejected path rolls back quote status and shipment transition.
13. Verify `pg_proc.proacl`, owner, SECURITY DEFINER and search_path remain unchanged after applying in a disposable database.

## Release gates

- This is a design/remediation note, not an executable migration.
- Do not execute DDL in production or staging.
- First resolve the historical migration-ledger mismatch documented in `docs/audits/2026-11-29-database-migration-ledger-reconciliation.md`.
- Generate the migration using the repository's Supabase CLI workflow (the CLI v3 default is local-first; verify the installed CLI version and command help, and never target hosted projects during draft generation).
- Run behavioural tests against an isolated database with controlled shipment, quote, partner, capability and plan fixtures.
- Apply to staging only after the isolated suite passes; then run authenticated customer browser E2E before any production promotion.
