# KRIM P0 — Physical capacity reservation, expiry and overbooking audit
**Date:** 2026-12-01  
**Environment:** Production Supabase live catalog, function/trigger definitions, constraints, indexes, cron schedule and aggregate counts  
**Change status:** Documentation only. No database, permissions, data or deployment changes.

## Executive assessment

The physical capacity subsystem contains meaningful controls: independently reviewed resources, approved lane publication, finite positive reservation quantities, time-window validation, resource/availability row locking, overlap-aware capacity sums, overbooking override rejection, idempotency indexes, and an active five-minute hold-expiry job.

However, the production implementation is **not release-ready**. The canonical reservation RPC is hard-coded to `resource_type='vehicle'`, so it is not a general multimodal capacity reservation engine. More importantly, its existing-binding reuse path validates only that a binding and linked reservation have active-looking statuses; it does not revalidate the reservation's organization, shipment, leg, availability, or assignment identity. Production also lacks the composite foreign keys that staging has for exact shipment/leg/reservation/assignment identity.

No resources, availability rows, reservations or bindings currently exist in production, so no live overbooking or cross-link incident was demonstrated.

## 1. Positive controls confirmed

### Resource and availability publication
- A capacity resource cannot be moved to `available`/`verified` without recorded submitter and reviewer identities; the submitter and reviewer must differ.
- Availability publication requires an assigned active network lane, an approved resource, matching origin and transport mode, and a current verified partner capability plus approved service area.
- The reservation trigger rejects overbooking overrides, non-finite/non-positive quantities, missing availability, wrong partner ownership, unverified/inactive resources, invalid time intervals, resource/availability/booking-window mismatch and unit mismatch.
- The trigger locks the selected resource and availability rows before calculating overlapping active reservations.

### Reservation RPC
`public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)`:
- SECURITY DEFINER; authenticated and service_role EXECUTE; anon cannot execute.
- Derives partner actor from `auth.uid()`, requires active membership and `shipment.update`.
- Requires accepted/active assignment, explicit leg, active partner compliance, current capability and exact shipment/leg/partner agreement.
- Validates future departure/arrival and booking windows.
- Uses `FOR UPDATE ... SKIP LOCKED` on candidate resource and availability rows.
- Calculates overlapping reservations at both availability and physical-resource level.
- Creates a confirmed reservation and confirmed exact-leg binding in one transaction; attaches binding to assignment.
- Uses idempotency keys.

These are good foundations and should be preserved.

## 2. Critical gap — existing binding reuse is under-validated

Before selecting new capacity, the RPC loads a binding by `shipment_leg_id` only. If it finds a held/confirmed binding with a non-null reservation and any linked reservation whose status is held/confirmed, it:
- updates the current assignment's `capacity_binding_id`;
- returns the existing binding/reservation as reusable.

This fast path does not independently verify:
- binding.shipment_id equals the assignment shipment;
- binding.partner/availability owner equals the assignment partner;
- linked reservation.organization_id equals the assignment partner;
- reservation.shipment_id and shipment_leg_id equal the assignment shipment and exact leg;
- reservation.capacity_availability_id equals the binding availability;
- reservation is within its planned time window and is not otherwise stale;
- the binding is already linked to this assignment (rather than a different assignment on the same leg).

The later idempotency-key lookup similarly returns an existing active reservation/binding after checking shipment and leg, but does not fully revalidate organization, binding identity and availability linkage before reuse.

This is particularly important because production currently has only single-column foreign keys for several of these relationships. Staging contains stronger composite identity constraints, but those protections are not present in the inspected production catalog.

**Required:** make the reuse branch run the same full exact-identity validation as a newly created reservation. Reject mismatches; never silently attach an existing binding to a different assignment.

## 3. Critical scope gap — vehicle-only resource selection

The reservation RPC filters capacity resources to:
`r.resource_type='vehicle'`

It also accepts availability types `weight` or `vehicle`. This is compatible with a road-vehicle capacity workflow, but not a general global logistics capacity engine.

Air, sea, rail, container, warehouse slot, equipment, pallet/volume and other non-road resources need explicit mode-specific reservation models and validation. Do not force all transport modes through a road-vehicle resource type or road-only checks.

**Required:** retain this RPC as a road-specific reservation path or redesign it around typed, mode-specific resource validators. Do not mark air/sea/rail capacity as supported until their own resource and reservation contracts are implemented and tested.

## 4. Expiry and reservation status

- A scheduled cron job named `krim-capacity-hold-expiry` is active every five minutes.
- It calls `public.krim_internal_expire_capacity_holds(200)`.
- The expiry function processes held reservations with non-null `hold_expires_at <= now()`, uses row locks with `SKIP LOCKED`, marks reservations expired, updates linked held/pending bindings and writes events.
- The canonical reservation RPC creates reservations directly as `confirmed`; these do not use the temporary hold-expiry path and should be released through the lifecycle/terminal-state process.
- The expiry worker only targets `held` rows with non-null expiry. A held reservation with null expiry would not be expired by this job and is counted as active by overbooking checks. The data model should either prohibit null expiry for held reservations or define an explicit non-expiring hold policy.

The cron schedule is configured and active in metadata; execution history and alerting for repeated failures were not tested in this pass.

## 5. Constraint and index findings

Production constraints include:
- one binding per shipment leg;
- unique reservation number and binding number;
- single-column foreign keys from binding to shipment, leg and reservation;
- reservation foreign key to capacity commitment;
- idempotency indexes on reservation and binding.

Production does **not** have the staging composite constraints that bind:
- (shipment_leg_id, shipment_id) to the same shipment leg;
- (reservation_id, shipment_id, shipment_leg_id) to a reservation for the same exact leg;
- assignment capacity binding to the exact same shipment/leg;
- reservation and binding to the correct partner organization.

The reservation table has two overlapping unique idempotency indexes: one on `(organization_id,idempotency_key)` and one global on `idempotency_key`. This is not a direct security defect, but the intended idempotency scope should be chosen explicitly and redundant indexing removed only after migration review.

## 6. Current production records

| Table | Total | Active/available |
|---|---:|---:|
| `krim_capacity_resources` | 0 | 0 |
| `krim_partner_capacity_availability` | 0 | 0 |
| `krim_capacity_reservations` | 0 | 0 |
| `krim_capacity_leg_bindings` | 0 | 0 |

No live capacity inventory or booking has been demonstrated.

## 7. P0 remediation and test gates

1. Harden the existing-binding and idempotency reuse paths with full exact identity checks for partner, assignment, shipment, leg, reservation, availability, resource and planned interval.
2. Add and validate the production composite foreign keys already present in staging, after checking production data for violations and recovering the exact source SQL.
3. Separate road vehicle reservation from air, sea, rail, container, equipment, warehouse slot and other resource classes; define typed units and capacity semantics.
4. Require finite positive capacities and consistent units at resource/availability publication; explicitly validate resource/availability values do not exceed the physical resource capacity.
5. Prohibit a held reservation with null expiry, or document and test an explicit policy.
6. Verify cron execution success, failure alerting, retry safety and binding/reservation event consistency.
7. Test two concurrent reservations against the same resource, overlapping and non-overlapping windows, two availability rows sharing one resource, exact capacity boundary, over-capacity, stale/expired holds, null-expiry holds, cancellation/release and idempotent retry.
8. Test cross-partner, cross-shipment, cross-leg and wrong-availability binding reuse; verify each is rejected.
9. Verify direct authenticated writes cannot bypass the canonical RPC and that service-role callers are limited to trusted server-side paths.
10. Run dynamic PostgreSQL integration tests against a disposable copy before any production migration.

## Limitations

- Static catalog and function review, index/constraint inspection, cron metadata and aggregate counts only.
- No concurrent reservation test, function invocation, row insertion or exploit simulation was performed.
- Cron execution history and alert delivery were not verified.
- No production or staging changes were made.
