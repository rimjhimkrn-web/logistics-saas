# Customer quote acceptance — exact-leg capability gap — 2026-11-29

## Live production finding (read-only)

Inspected public.krim_accept_global_quote(bigint). The function:

1. Locks the customer quote and shipment.
2. Checks customer organization access and shipment.update permission.
3. For a newly accepted customer quote, requires a linked accepted provider quote and accepted partner assignment, active/verified partner organization, current verified capability, and matching amount/currency.
4. Calls private.krim_partner_capability_covers_shipment(organization_id, shipment_id) for every assignment. It does not select the leg-specific helper based on assignment.shipment_leg_id.
5. Transitions the shipment to confirmed and invokes public.krim_internal_finalize_partner_assignment(assignment_id).

The function also has an accepted-quote retry branch that locates an accepted/active assignment and invokes the finalizer again when the shipment is confirmed.

## Gap

The acceptance gate is shipment-scoped even when the assignment is bound to a specific leg. A multi-leg shipment therefore does not receive an exact-leg capability decision at this customer-acceptance boundary. The finalizer remediation in PR #249 adds exact-leg validation later, but that does not replace validating the correct leg before the customer quote is marked accepted and the shipment is transitioned.

## Required forward-only remediation (not deployed)

Update the acceptance predicate so that:

- For a leg-bound assignment, the accepted provider quote's shipment_leg_id must be null only if legacy compatibility is explicitly approved; otherwise it must equal assignment.shipment_leg_id, and private.krim_partner_capability_covers_shipment_leg(partner_organization_id, shipment_leg_id) must pass.
- The assignment leg must belong to the same shipment and, where an active multi-leg plan exists, must be one of that plan's exact plan items.
- For an assignment with no shipment_leg_id, allow the shipment-level capability helper only when there is no active multi-leg plan with more than one leg.
- Preserve current customer organization access, permission, partner verification/compliance, quote amount/currency, expiry, row locks, audit, transition and idempotency behavior.
- Apply equivalent integrity checks to the accepted-quote retry path without creating duplicate state transitions or audit events.

## Required tests

1. Single-leg quote + shipment-level capability succeeds only with no active multi-leg plan.
2. Multi-leg exact-leg capability succeeds for the matching leg.
3. Capability for a different leg, wrong mode, wrong endpoints, wrong country/region, excessive weight, unverified or expired capability is rejected.
4. Null/mismatched quote leg binding is rejected according to the approved legacy compatibility rule.
5. Wrong-shipment plan item and inactive/ambiguous plan are rejected safely.
6. Customer without organization access or shipment.update remains denied.
7. Accepted retry is idempotent and does not duplicate audit or transition events.
8. Failure rolls back quote status and shipment transition.

## Release status

This is a documented code-level gap, not a deployed fix. No production or staging database was modified. Do not enable customer booking/quote acceptance until the acceptance gate and finalizer have passed isolated behavioural tests and staging E2E.
