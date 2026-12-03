# KRIM P0 — Actual Dispatch Helper Disposable Fixture: Dependency Closure and Test Design
Date: 2026-12-03

## Purpose
This document records the verified dependency closure required to execute the actual Staging dispatch-authorization helper in a disposable PostgreSQL database. It deliberately does not claim that the full fixture is implemented or passing.

## Source environment
- Staging Supabase project: `qrpcivhdxobiaofppbkl`
- Production Supabase project: `ebltviniygljwwseplph`
- All inspection was read-only.
- No Production or Staging rows, schema, functions, grants, or settings were changed.

## Actual Staging functions to preserve verbatim
1. `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)`
   - MD5: `924e95457628c02929718e44ba370c9d`
   - STABLE, SECURITY DEFINER, fixed empty search_path.
2. `private.krim_partner_compliance_is_current(bigint)`
   - MD5: `dcf88326872fbb71d4769e0600a57506`
   - STABLE, SECURITY DEFINER, fixed empty search_path.
3. `private.krim_dispatch_handover_is_current(bigint,bigint,bigint)`
   - MD5: `9671d943290b7c66dfd36d0f3fcfd9c4`
   - STABLE, SECURITY DEFINER, fixed empty search_path.
4. `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)`
   - MD5: `554c1ba8fba639cc26898f74093a11be`
   - STABLE, SECURITY DEFINER, fixed empty search_path.
5. `private.krim_partner_has_active_service_area_for_location(bigint,bigint,bigint)`
   - MD5: `bde52a93fac2330ee535163c46607bc4`
   - STABLE, SECURITY DEFINER, fixed empty search_path.

The first four definitions are the actual helper and its direct business-rule dependencies. The fifth is an additional actual dependency invoked by the Staging capability helper and is essential to preserve Staging's endpoint service-area rule.

## Table dependency closure

### Dispatch authorization / assignment / route
- `krim_shipment_leg_dispatch_authorizations`
- `krim_shipments`
- `krim_shipment_legs`
- `krim_shipment_partner_assignments`
- `krim_shipment_leg_plans`
- `krim_shipment_leg_plan_items`
- `krim_shipment_leg_custody_transfers`
- `krim_organizations`
- `krim_capacity_leg_bindings`
- `krim_capacity_reservations`
- `krim_transport_modes`

### Compliance and capability
- `krim_partner_compliance_reviews`
- `krim_partner_capabilities`
- `krim_partner_service_areas`
- `krim_country_operating_packs`
- `krim_markets`
- `krim_locations`
- `krim_countries`

### Warehouse handover evidence
- `krim_warehouse_tasks`
- `krim_warehouse_shipment_allocations`
- `krim_warehouse_evidence`
- `storage.objects`

The helper itself has no separate ROAD driver assignment query in its current Staging definition; ROAD driver/vehicle evidence is checked in the paired driver-event path. The exact-driver helper proposal is a separate additional layer and must be tested together with the actual dispatch helper when that fixture is built.

## Important verified business rules

### Compliance
The actual compliance helper requires:
- Active registered-business organization.
- Partner verification status `verified`.
- Partner compliance status `compliant`.
- Partner lifecycle status `approved` or `active`.
- Latest compliance review status `approved`.
- Non-null `valid_until` later than current time.

### Capability and service areas
The actual capability helper requires:
- Positive shipment weight.
- Active origin/destination locations and countries.
- Active transport mode.
- Verified active capability at both endpoint countries.
- Capability effective dates and weight limits to cover the shipment.
- The Staging version additionally calls the actual service-area helper for both endpoint locations.

The actual service-area helper requires:
- Active location and country.
- Approved operating pack for the country, not past its next review date.
- Active partner service area with approved workflow metadata, matching country and transport mode, within effective dates.
- Correct country-, market-, or location-level coverage semantics.
- Matching active, verified partner capability.

### Warehouse handover
The actual handover helper requires:
- Completed dispatch-handover warehouse task for exact organization/shipment/leg.
- At least one picked allocation for the task's facility and exact shipment/leg.
- No remaining reserved allocation for that facility/shipment/leg.
- Dispatch-proof evidence in the designated warehouse evidence bucket.
- Evidence storage object owner matches evidence creator.
- Exact organization/user/object path structure, allowed MIME type, valid size metadata and 1–10 MB size bound.

### Route and capacity
The actual dispatch helper requires:
- Exact authorization shipment, leg, partner assignment and partner organization.
- Exact leg belongs to shipment.
- Exact partner assignment belongs to same shipment/leg/partner and is accepted or active.
- Confirmed capacity binding for exact shipment/leg.
- Reservation ID exactly matches binding reservation.
- Reservation belongs to same shipment/leg/partner organization and is confirmed.
- For multi-leg plans, exact plan item, sequence, endpoints, transport mode, partner and assignment.
- For constrained single-leg, no active plan, exactly one non-cancelled leg, sequence 1, no plan-item reference, and exact shipment endpoints/mode.
- For subsequent legs, accepted custody transfer from immediately previous leg to the receiving partner.

## Fixture construction rules
1. Copy the five function definitions verbatim from the Staging catalog and assert their source MD5s in the fixture before execution.
2. Create only the minimal table columns actually referenced by those definitions, with compatible PostgreSQL types. Do not copy production credentials, row data, or real user identifiers.
3. Create a minimal `storage.objects` fixture with owner and metadata columns sufficient to exercise the actual evidence predicate.
4. Use deterministic synthetic IDs and obviously synthetic evidence paths.
5. Keep all data local to the disposable PostgreSQL service. Never seed the Supabase projects.
6. Do not replace the business-rule functions with always-true stubs. If a leaf platform primitive must be represented (e.g. storage catalog), label it as a fixture boundary and test its predicate explicitly.
7. Execute positive and negative cases inside rollback-safe transactions or reset the disposable database between cases.
8. Assert exact results for each failure mode, not just successful SQL compilation.

## Required positive-path cases
- Constrained single-leg, no active route plan, valid exact assignment/capacity/compliance/capability/service-area/handover.
- Active multi-leg plan with exact plan item and first leg.
- Active multi-leg subsequent leg with accepted custody transfer.
- Correct partner organization and exact reservation binding.
- Valid warehouse evidence owner, path, MIME and size.

## Required negative-path cases
- Wrong shipment, leg, partner assignment or partner organization.
- Partner assignment cancelled or mismatched.
- Capacity binding unconfirmed or for another leg.
- Reservation not confirmed, owned by another organization, or not the binding's reservation.
- Compliance expired, latest review rejected, or organization inactive.
- Missing/expired origin or destination capability.
- Missing endpoint service area, unapproved operating pack, expired service area, wrong market/location scope.
- Warehouse task not completed, wrong facility, no picked allocation, remaining reserved allocation.
- Missing evidence object, wrong owner, wrong path prefix, wrong bucket/type, invalid MIME, invalid or out-of-range size.
- Multi-leg plan-item mismatch, inconsistent active-leg count, missing prior-leg custody.
- Unknown or malformed mode and invalid single-leg shape.

## Known fixture limitation
A disposable fixture that compiles the exact helper definitions and tests synthetic rows is not live Supabase JWT/RLS certification. It does not establish actual Storage service authorization, concurrent races against real Supabase writes, or live Production behaviour. Those require separate tests.

## Status
- Dependency closure identified from actual Staging definitions.
- Actual Staging service-area helper retrieved and fingerprinted.
- Direct business-rule functions fingerprinted.
- Full verbatim-function disposable fixture: pending.
- No live DB changes.
- No migration or deployment authorization.
