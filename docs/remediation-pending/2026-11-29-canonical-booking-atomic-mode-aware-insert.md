# Canonical customer booking — atomic mode-aware shipment insert

Status: remediation design and contract test only. No migration has been generated or applied.

## Live root cause confirmed (2026-11-29)

Production and staging have the same critical trigger:

```sql
BEFORE INSERT OR UPDATE OF origin_location_id, destination_location_id,
requested_transport_mode
ON public.krim_shipments
EXECUTE FUNCTION private.krim_enforce_corridor_compliance_on_shipment_write()
```

That trigger rejects an INSERT unless origin, destination and a non-empty requested transport mode are already present. It then requires an exact active corridor, an approved corridor compliance dossier, an approved mode match, all mandatory controls supported by current reviewed regulatory sources, and approved country packs for corridor jurisdictions.

The production function chain is broken:
1. `krim_create_global_shipment_idempotent(...)` calls the seven-argument `krim_create_global_shipment_from_places(..., transport_mode, route_type)`.
2. The seven-argument wrapper validates route type and country relationship, then calls the six-argument wrapper.
3. The six-argument wrapper validates mode and place labels, but calls the five-argument wrapper before it stores the mode.
4. The five-argument wrapper resolves/creates locations and calls `krim_create_global_shipment(bigint,bigint,bigint,text,numeric)`.
5. That legacy function checks auth, organization access, `shipment.create`, active locations/countries and operational markets, but inserts only customer, origin, destination, goods, weight and draft status. It omits `requested_transport_mode`.
6. The BEFORE INSERT corridor trigger therefore rejects the row. Updating mode and route type afterward cannot repair a rejected INSERT.

The same underlying call sequence is present in staging.

## Additional defects in the old proposal

The existing `docs/remediation-pending/2026-11-16-mode-aware-shipment-creation-rpc.sql` is not suitable as the canonical fix:
- It inserts only the transport mode, not the full place metadata.
- It does not atomically set `requested_route_type` or `booking_request_id`.
- It does not preserve the place labels, types and coordinates used by the current idempotency fingerprint.
- It introduces a parallel public RPC rather than repairing the canonical wrapper chain.
- It does not by itself make the idempotent replay contract safe.

Do not deploy that proposal unchanged.

## Required implementation architecture

Create one private, non-PostgREST-exposed core function, e.g. `private.krim_create_global_shipment_core(...)`, which accepts already-resolved origin/destination location IDs plus the complete request snapshot:
- customer organization
- origin and destination location IDs
- goods description and positive total weight
- normalized requested transport mode
- validated requested route type (nullable only for legacy mode-aware six-argument caller if that compatibility is retained)
- origin/destination place labels and types
- origin/destination latitude/longitude
- optional booking request UUID

The core must:
1. Require authenticated user; verify organization access and `shipment.create`.
2. Require active customer organization (consistent with the idempotent entry point).
3. Validate goods and weight bounds, mode allowlist and route-type allowlist.
4. Re-check both resolved locations and active countries.
5. Re-check both endpoint markets using `private.krim_market_country_operational`.
6. Insert exactly once into `public.krim_shipments` with ALL request fields populated in the INSERT itself, especially `origin_location_id`, `destination_location_id`, `requested_transport_mode`, `requested_route_type`, place labels/types/coordinates and `booking_request_id`.
7. Let the existing BEFORE INSERT market and corridor compliance triggers remain authoritative. Do not disable, bypass, defer, or weaken them.
8. Return the inserted row. Existing AFTER INSERT audit, in-app event and initial-leg triggers must fire from this single insert.

Refactor both the six- and seven-argument `krim_create_global_shipment_from_places` wrappers to resolve/validate the place inputs and call this private core directly. The seven-argument wrapper must pass route type into the same INSERT; it must not call the six-argument wrapper and then update route type. The six-argument wrapper must pass mode into the same INSERT; it must not call the legacy five-argument path.

Refactor `krim_create_global_shipment_idempotent(..., booking_request_id)` to call the same core (or a seven-argument wrapper that passes booking_request_id to the core) so the booking UUID is present at initial INSERT. Keep the existing advisory transaction lock and unique partial index `krim_shipments_customer_booking_request_uidx` on (customer_organization_id, booking_request_id).

For a replay with an existing (organization, booking UUID), compare the complete normalized request fingerprint: place labels/types/coordinates, goods, weight, transport mode and route type. Same request returns the original row; any changed field rejects. Use row locking and retain the unique index as the final concurrency guard. Do not silently create a second shipment.

Keep the five-argument legacy location-based function fail-closed for callers without an explicit mode. Do not fabricate a mode, use a default mode, or route around the compliance trigger. Audit all direct callers before changing its ACL or behavior.

## Security and compatibility

- Keep private core outside exposed schemas / PostgREST RPC surface; preserve owner, SECURITY DEFINER only if required, and `SET search_path TO ''` with fully qualified references.
- Preserve existing public wrapper signatures, return type, owners and exact ACLs unless an explicitly reviewed migration changes them.
- No grant to anon. Review authenticated/service_role grants from the live catalog before deployment.
- Preserve auth, tenant, permission, active organization, country/location, market, corridor, compliance, initial-leg, audit and notification behavior.
- Any location rows created while resolving places must roll back if shipment insertion fails (same transaction).
- Ensure no success response or booking-created notification is emitted until the INSERT commits.
- Keep booking UI's fail-closed feature gate; do not turn it on to test an unready market.

## Existing runtime readiness is a separate blocker

A correct INSERT chain does not mean booking can go live. The latest read-only readiness inspection found:
- 6 production markets, all active in the catalogue, but all 6 activation controls are blocked.
- 7 network corridors are draft.
- 0 corridor compliance dossiers.
- 0 regulatory sources.
- 249 country packs remain research_pending; mandatory controls remain pending.

Therefore the existing compliance triggers should continue to reject actual booking until route-by-route market, corridor and legal readiness is completed. Do not activate markets or create fake evidence to make a positive booking test pass.

## Required tests before staging

### Core insert and wrapper contract
1. Function-definition test confirms all request columns appear in the core INSERT column list.
2. Mode and route type are populated before the BEFORE INSERT trigger executes.
3. Six-argument wrapper calls the core and does not call the five-argument legacy location function.
4. Seven-argument wrapper calls the core directly and does not call the six-argument wrapper followed by an UPDATE.
5. Idempotent wrapper passes booking_request_id to the core before INSERT; no post-insert UPDATE of booking_request_id.
6. Same idempotency key + identical normalized payload returns one original row.
7. Same key + changed mode, route type, place metadata, coordinates, goods or weight rejects.
8. Concurrent same-key requests create one shipment only.
9. Every rejected path rolls back newly created location rows, shipment, leg, audit and in-app event.

### Security and business gates
10. Unauthenticated, wrong-tenant, missing shipment.create, inactive customer org: reject.
11. Null/unsupported mode, unsupported route type, invalid goods/weight, malformed place or coordinates: reject.
12. Inactive locations/countries or non-operational endpoint market: reject.
13. Missing exact approved corridor, mode mismatch, incomplete/expired mandatory control, unreviewed/expired source, unapproved country pack: reject.
14. Fully ready disposable fixture: shipment INSERT contains mode, route type, place metadata and booking UUID; initial-leg trigger and audit/in-app event fire once.
15. Verify function owner, SECURITY DEFINER, search_path, grants, triggers and dependent RPCs unchanged.

## Migration and release gates

- This file is a design note, not executable SQL.
- Production and staging have NOT been modified.
- Historical migration provenance remains unresolved (see `docs/audits/2026-11-29-database-migration-ledger-reconciliation.md`). Do not run `supabase db push`, replay old ledgers, or mark versions applied to force alignment.
- Build a disposable database from a verified baseline, compile the new migration and run the full behavioural suite.
- Apply to staging only after provenance and isolated tests pass.
- Staging currently has no operational markets/corridors/dossiers; arrange a separate controlled, fully evidenced test fixture in a disposable DB rather than bypassing controls.
- Run authenticated browser E2E for booking, duplicate submission, retry, error display and redirect to shipment details.
- Production remains NO-GO until all route-specific operational controls are genuinely approved.
