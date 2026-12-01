# KRIM P0 — Production Shipment-Creation Trigger-Order Failure Audit
Date: 2026-12-01
Environment: Read-only production catalog inspection
Status: Confirmed static contract defect; no function invocation or database mutation performed.

## Executive finding

The current customer-facing idempotent shipment creator cannot satisfy the live shipment BEFORE-trigger contract in its present call chain.

The production call chain is:

`public.krim_create_global_shipment_idempotent(bigint,jsonb,jsonb,text,numeric,text,text,uuid)`
→ seven-argument `public.krim_create_global_shipment_from_places(..., transport_mode, route_type)`
→ six-argument `public.krim_create_global_shipment_from_places(..., transport_mode)`
→ five-argument place creator
→ `public.krim_create_global_shipment(bigint,bigint,bigint,text,numeric)`.

The five-argument place creator calls the core creator. The core creator INSERTs `krim_shipments` without setting `requested_transport_mode` or `requested_route_type`. The six-argument wrapper sets the mode only in a subsequent UPDATE; the seven-argument wrapper sets route type in a further UPDATE. The idempotent wrapper sets `booking_request_id` in another UPDATE after its delegated creator returns.

## Live trigger contract

Production has these relevant triggers on `public.krim_shipments`:

- `krim_enforce_corridor_compliance_before_shipment_write`: BEFORE INSERT OR UPDATE OF origin_location_id, destination_location_id, requested_transport_mode.
- `krim_enforce_market_activation_before_shipment_write`: BEFORE INSERT OR UPDATE OF origin_location_id, destination_location_id.
- `trg_krim_ensure_initial_shipment_leg`: AFTER INSERT OR UPDATE OF requested_transport_mode, origin_location_id, destination_location_id.

The corridor compliance trigger therefore evaluates the initial INSERT before the downstream wrappers can populate the requested transport mode. The existing call chain also cannot satisfy an insert-time requirement for complete route intent. This is a deterministic static ordering conflict, not a claim based on a live booking attempt.

The market trigger also checks endpoint activation during the initial INSERT. Current market/corridor readiness blockers remain independent of this ordering defect.

## Authorization and validation observations

- The idempotent entry point binds the user through `auth.uid()`, organization access and `shipment.create`; it checks organization status is active.
- It does not explicitly require `organization_type` / `organization_type_code` to be customer or shipper.
- The direct core creator is SECURITY DEFINER and currently has authenticated EXECUTE in production; staging had it revoked in the earlier comparison.
- The seven-argument non-idempotent place creator is also SECURITY DEFINER and currently has authenticated EXECUTE in production; staging had it revoked.
- The idempotent wrapper calls the seven-argument creator and only writes the booking UUID after that call returns.
- No permissions were changed. Do not revoke either overload until all external, dynamic and historical callers are reviewed and a staging allowlist test passes.

## Required correction

Do not patch the existing chain by moving only one UPDATE. Build one reviewed atomic internal creator that:

1. Derives the actor from `auth.uid()`; checks active membership, `shipment.create`, active organization, and explicit customer/shipper organization type.
2. Validates supported mode/route type, finite positive weight, goods description, coordinates, country codes, and named place identity.
3. Resolves/creates endpoint locations within the same transaction.
4. Validates both endpoint markets, exact active location-pair corridor, matching approved mode dossier, current mandatory corridor controls and current country-pack evidence.
5. Inserts `krim_shipments` with both endpoint IDs, requested mode, route type, booking UUID and place metadata in the initial INSERT, before BEFORE triggers execute.
6. Creates the correct initial single-mode leg or a validated multimodal route plan atomically. Never fabricate a single leg for multimodal/specialist.
7. Preserves organization+booking UUID idempotency and rejects reuse with changed payload.
8. Ensures event/audit creation is transactionally consistent; notification provider acceptance must not be represented as delivered.
9. Keeps freight payment and partner settlement out of the flow.

## Validation gate

Before staging deployment:
- Recover and reconcile the original idempotent-creator migration, or label the replacement explicitly as a reconstructed migration.
- Load verified live schema, trigger and helper definitions into a disposable PostgreSQL environment with required extensions/dependencies.
- Execute positive and negative tests against actual function definitions, including market/corridor failures, mode/route insert ordering, concurrent same-key requests, changed-payload retries, rollback, duplicate event prevention and multimodal route planning.
- Confirm staging function grants and all client callsites.
- Only then prepare a staging migration proposal for explicit review.

## Scope and safety

This was read-only catalog inspection. No RPC was invoked. No row was inserted or updated. No migrations, grants, RLS policies, triggers or functions were changed in production or staging. Customer booking remains paused. Payment collection, refunds and partner settlement remain disabled.

Synthetic contract tests are not substitutes for a real-schema disposable replay.
