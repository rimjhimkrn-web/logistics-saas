# KRIM P0 — Driver dispatch authorization helper and schema parity review

Date: 2026-12-03  
Scope: Read-only live Production/Staging function metadata, helper bodies, indexes and constraints.  
Disposition: **NO-GO for driver pickup/transit. No database changes made.**

## 1. Exact live function metadata

| Function | Environment | Definition MD5 | Length | Security | Owner | EXECUTE |
|---|---|---|---:|---|---|---|
| `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)` | Production | `c7db4ab595ecb0f1100a7b94a8892617` | 2,908 | SECURITY DEFINER, STABLE, empty search_path | postgres | postgres only |
| same | Staging | `[staging helper definition captured in read-only session]` | longer | SECURITY DEFINER, STABLE, empty search_path | postgres | postgres + service_role |
| `public.krim_driver_record_trip_event(uuid,text,text)` | Production | `05f98f8165c77a6e2dfa6c5db2d5631e` | 7,971 | SECURITY DEFINER, VOLATILE, empty search_path | postgres | postgres + service_role + authenticated |
| same | Staging | `46266b5fd91f130e69273908b8106827` | 7,736 | SECURITY DEFINER, VOLATILE, empty search_path | postgres | postgres + service_role + authenticated |

The private helper is not directly executable by authenticated users in either environment. The public RPC is authenticated-executable and anon is not granted execution (as previously verified).

## 2. Helper definition differences

Production helper:
- Requires an active multi-leg route plan with more than one leg.
- Validates exact plan item, assignment, partner, confirmed capacity binding/reservation, current compliance/capability, warehouse handover and prior-leg custody.
- Does not implement the single-leg/no-active-plan identity branch.
- Does not perform the staging helper's ROAD driver/vehicle/profile/licence/evidence predicate.

Staging helper:
- Supports an exact active multi-leg plan OR a constrained single-leg shipment with no active plan, one non-cancelled leg, sequence 1, no plan-item ID, exact shipment origin/destination and transport mode.
- Validates exact partner assignment and capacity binding/reservation identity.
- Rechecks current partner compliance, capability, handover and preceding-leg custody.
- For ROAD, requires accepted driver assignment, active driver membership, verified driver profile, current licence, accepted front/back/identity evidence, verified active vehicle, exact active driver-vehicle binding and required current vehicle documents.
- Uses the exact helper identity/signature and fixed empty search_path.

Do not replace the Production helper in isolation. Its caller and authorization lifecycle must be reviewed as one unit. In particular, the ROAD driver assignment predicate can create a dependency-ordering requirement: a valid accepted driver assignment and vehicle evidence must exist before the helper returns true for ROAD dispatch authorization.

## 3. Newly confirmed schema parity gap

Production `krim_driver_assignments` has:
- FK `(shipment_leg_id, shipment_id)` → `krim_shipment_legs(id, shipment_id)`.
- Separate FK `partner_assignment_id` → `krim_shipment_partner_assignments(id)`.
- No composite FK proving that the referenced partner assignment belongs to the same shipment, leg and partner organization as the driver assignment.
- No CHECK requiring the partner link to be complete when partner_assignment_id is non-null.

Staging adds:
- CHECK `partner_assignment_id IS NULL OR (shipment_id IS NOT NULL AND shipment_leg_id IS NOT NULL)`.
- Composite FK `(partner_assignment_id, shipment_id, shipment_leg_id, organization_id)` → `krim_shipment_partner_assignments(id, shipment_id, shipment_leg_id, partner_organization_id)`.

This is a database-level identity-integrity difference. The Production RPC performs application-level exact tuple checks, but the database itself does not enforce that tuple on every write path. The staging composite FK is a valuable control, but must be validated against Production data and dependency history before promotion.

## 4. Trip-event duplicate protection

Both environments have:
- Primary key on trip-event ID.
- Non-unique index on `(assignment_id, created_at DESC)`.
- No unique index/constraint on (assignment_id, user_id, event_type).

The RPC locks the driver assignment row before event checks/writes, which serializes concurrent calls for the same assignment when every write uses this RPC. This is not equivalent to a database-level uniqueness invariant if another privileged writer inserts events without taking that lock. Before adding a unique constraint, inspect historical duplicate events and define whether multiple exception events are intentionally allowed. Do not impose one generic unique key across all event types.

## 5. Required remediation bundle

1. Reconcile helper and public RPC together; do not blindly copy the staging RPC because it expects a ROAD-only driver flow while the helper has mode-aware logic.
2. Move pickup/in-transit duplicate success returns after exact linked identity and fresh helper validation.
3. Preserve exception reporting for the assigned driver even if dispatch authorization has become stale; retain tenant and assignment ownership checks and require a meaningful reason.
4. Keep `delivered` rejected in the driver RPC; canonical POD review remains the only completion path.
5. Evaluate the staging composite FK/CHECK for Production as a separate schema change with duplicate/orphan preflight and exact migration provenance.
6. Keep helper EXECUTE restricted to postgres/service_role; do not grant authenticated.
7. Preserve public RPC owner, SECURITY DEFINER, VOLATILE, empty search_path and authenticated/service_role grants exactly unless a reviewed dependency requires a change.
8. Add real PostgreSQL tests for row-lock concurrency and actual helper/RPC bodies. Existing 30 Node tests are a synthetic model only.

## 6. Limits and safety

- Read-only live queries only; no RPC/function invoked.
- No JWT impersonation, row writes, trigger execution, DDL, grants, migration application or deployment.
- No production or staging business records changed.
- This review does not certify the staging preview's browser backend selection or live authenticated workflow.

**Release decision:** Driver pickup/transit and operational launch remain NO-GO pending exact migration/source reconciliation, disposable PostgreSQL replay of the real definitions, staging JWT tests and independent review.
