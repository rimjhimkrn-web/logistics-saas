# KRIM P0 Canonical Customer Shipment Intake Replacement and RPC Gate Audit — 2026-12-01

## Scope

Read-only review of both legacy browser intake adapters, the generic platform facade, canonical shipment-creation RPC definitions/grants, shipment RLS, booking idempotency index and shipment creation triggers. No database changes or application behavior changes were made.

## 1. Legacy intake call chain

Two browser-side adapters currently create legacy shipment requests:

1. `core/js/platform.js` exposes `api.createShipmentRequest(values)` and directly executes `client.from("shipment_requests").insert([payload])`.
2. `platform/krim-platform.js` exposes `createShipmentRequest(values)` and calls `global.KRIM_API.insert("shipment_requests", [payload])`.

Both payloads include pickup, delivery, goods, weight, truck type, customer name and phone number, but neither supplies `customer_id`. Production RLS currently allows authenticated INSERT when `customer_id IS NULL`, so this browser path is accepted without assigning an authenticated customer owner.

The canonical facade also exposes generic `select/insert/update/upsert/remove/delete` methods that forward arbitrary table arguments to `KRIM_API`. It is therefore not a safe authorization boundary. Legacy shipment table writes must be blocked at the database and backend layers, not merely hidden in a UI helper.

Repository code search did not provide a complete caller graph. The source dependency scanner has been expanded to look for the intake function and generic bridge tokens; the updated scan run has not yet been confirmed.

## 2. Existing canonical intake primitive

Production already has `public.krim_create_global_shipment_idempotent(bigint,jsonb,jsonb,text,numeric,text,text,uuid)`:

- SECURITY DEFINER, fixed empty search_path.
- Authenticated EXECUTE; anon denied.
- Requires auth.uid, organization ID and booking UUID.
- Checks active membership/organization access and `shipment.create` permission.
- Requires organization status active.
- Uses an advisory transaction lock on organization + booking UUID.
- Returns the prior shipment for an exact retry and rejects reuse of the same booking UUID with changed route, goods, weight, mode or route type.
- Unique partial index `krim_shipments_customer_booking_request_uidx` enforces unique (customer_organization_id, booking_request_id).

This is the best existing base for a canonical browser intake adapter. It creates a canonical `krim_shipments` draft, not a legacy `shipment_requests` row.

### Important gate weaknesses to resolve before adoption

1. The idempotent RPC checks that the organization is active but does not explicitly require a customer/shipper organization type. Permission checks are valuable but should not substitute for an explicit business-role gate.
2. The lower-level `krim_create_global_shipment_from_places(...,text,text)` overload is itself SECURITY DEFINER and authenticated-executable. It accepts a customer organization ID and route data, but it does not require a booking UUID or perform the active-organization check performed by the idempotent wrapper. Its downstream checks include organization access and `shipment.create`, but the direct public overload creates a non-idempotent path.
3. The underlying `krim_create_global_shipment` checks organization existence, access and `shipment.create`, but does not itself require active customer organization type/status. The idempotent wrapper adds active status but not type.
4. The lower-level location creator can add customer-requested locations to `krim_locations` with `is_active=true`. Market/corridor triggers still guard shipment creation, but location catalogue governance should be separately reviewed before broad use.
5. The canonical shipment schema has no direct fields for customer contact name or phone. These must not be silently discarded or placed in unstructured metadata. Use a separate consented shipment-contact/requester record with owner-scoped access and retention rules.
6. Legacy `truck_type` is not equivalent to `requested_transport_mode`; use an explicit mode/vehicle mapping and collect vehicle class only when appropriate.

## 3. Canonical data mapping

| Legacy field | Canonical destination / treatment |
|---|---|
| pickup_location | Origin place JSON, validated country, coordinates and place identity |
| delivery_location | Destination place JSON, validated country, coordinates and place identity |
| material_goods | `goods_description`, length and content validation |
| weight | `total_weight_kg`, positive numeric kg only; parse/convert units explicitly |
| truck_type | Explicit transport mode + optional vehicle class; never copy raw string into mode |
| customer_name | Authenticated organization/contact profile or separate consented contact record |
| phone_number | Verified/consented contact record; not public shipment row |
| customer_id | Derive from `auth.uid()` and active customer organization membership; never accept browser ownership |
| booking_request_id | Client-generated UUID retained for retries; server binds it to org and immutable payload fingerprint |

## 4. Required canonical intake contract

Recommended client call:
`rpc("krim_create_global_shipment_idempotent", ...)`

The UI must first load active customer organizations available to the authenticated user, require an explicitly selected customer organization, and confirm the user has `shipment.create`. Do not accept arbitrary organization IDs from query parameters or form fields without the RPC rechecking access.

Before using the current RPC in production, harden it or add a narrower wrapper that:

- requires active organization AND an explicit customer/shipper organization type;
- derives actor from auth.uid and checks active membership + `shipment.create`;
- uses a client-generated booking UUID bound to immutable canonical request payload;
- validates place objects, country codes, coordinate ranges, goods length, finite positive weight, supported mode and route type;
- enforces mode/route compatibility and market/corridor activation;
- creates the canonical shipment and initial leg atomically;
- creates a separate consented requester-contact record if needed;
- emits the required in-app event and durable notification intent, without treating event insertion as proof of email delivery;
- never creates legacy shipment rows or collects freight payment.

Restrict direct authenticated EXECUTE on the non-idempotent 7-argument `krim_create_global_shipment_from_places` overload after full caller/dependency tracing and positive/negative tests. Keep internal lower-level functions callable by their owner/wrapper, not as public client entry points.

## 5. Safe legacy retirement sequence

1. Complete the expanded source scan and inspect all references to both intake adapters and generic API bridge writes.
2. Add a narrow canonical intake facade method; do not expose arbitrary table writes through the customer request surface.
3. Test actor binding, customer organization type, active membership, missing permission, inactive org, spoofed org ID, idempotent retry, altered-payload retry, malformed locations, invalid weight, route mismatch, unsupported market, duplicate requests and contact-data privacy.
4. Verify the canonical event and in-app notification history path and delivery retry behavior.
5. Migrate customer and enterprise screens to canonical `krim_shipments`; enterprise legacy fallback must be explicitly historical/unverified and excluded from completion metrics.
6. Only after all callers and workflows are migrated, revoke authenticated INSERT on `shipment_requests` and block generic bridge writes to legacy shipment tables.
7. Preserve legacy records read-only for evidence-based history; reconcile null-customer rows without deleting or inventing ownership.
8. Apply only through the reconciled migration process after disposable replay and staging verification.

## Decision

**Legacy intake defect:** confirmed.  
**Existing canonical idempotent primitive:** present and actor/permission-bound, but needs explicit customer-type hardening and direct non-idempotent overload review.  
**Generic facade:** not a security boundary; arbitrary table operations are exposed.  
**Canonical client integration:** not implemented in this audit.  
**Database changes:** none.  
**Production migration / intake cutover:** NO-GO pending source scan, hardening design review and tests.


## 6. Existing canonical booking UI discovery

The expanded source inventory confirms that canonical idempotent shipment creation is already used by:
- `public/customer-os/customer-services/booking-request.html`;
- `public/shipper/booking-request.html`;
- `mobile/krim-customer/src/CustomerWorkspace.tsx`.

These clients use `krim_create_global_shipment_idempotent`, retain a booking UUID across retries and avoid assuming success when no shipment ID is returned. This is the preferred product path to standardize on.

The legacy adapters remain in:
- `core/js/portal.js` request-form renderer, which calls `window.KRIM.api.createShipmentRequest`;
- `core/js/site.js` quote/request form, which also calls `window.KRIM.api.createShipmentRequest`;
- `core/js/platform.js` and `platform/krim-platform.js` legacy adapter definitions.

Do not delete these adapters until the updated scanner identifies every page importing the scripts and those pages are redirected to or migrated onto the canonical booking workflow. The new scanner now includes script-consumer tokens (`core/js/site.js`, `core/js/portal.js`, and `renderCreateRequest`); its next workflow run is pending confirmation.

This narrows the migration: retain the already-canonical customer OS, shipper and mobile booking clients; migrate or retire only legacy form surfaces and generic write bridges after their consumers are known.


## 7. Expanded source scan and live booking release state

The expanded scan completed successfully:
- 1,549 files scanned;
- 334 matched lines across 106 paths;
- sanitized artifact generated.

Consumer mapping:
- `core/js/portal.js` is directly loaded by `app/field/index.html`, whose body role is `field`. Its customer-only `create` route is gated by `role === "customer"`, so this field page does not expose that form.
- `core/js/site.js` appears in the service-worker precache list, but the scan found no HTML script include for it. Its legacy quote form is not confirmed as a live page consumer in the current source inventory.
- Both legacy adapter definitions remain in source. Their actual external/dynamic usage is not proven.
- The canonical customer OS and shipper booking pages already call the idempotent RPC, but both currently set `BOOKING_CREATION_RELEASED = false` and display a clear live booking pause. The customer mobile workspace uses the idempotent RPC in source; runtime production release/feature gate was not exercised here.

This is the correct safety posture: do not re-enable booking just because the canonical RPC exists. The RPC/corridor trigger contract must be reconciled, hardened and tested in staging first.


## 8. Static customer-intake regression guard added

Added `scripts/krim-customer-intake-contract-check.mjs` and `.github/workflows/krim-customer-intake-contract-check.yml`. The check verifies:
- web Customer OS, web Shipper and mobile customer clients use the canonical idempotent shipment RPC rather than direct legacy table inserts;
- web booking pages keep their booking UUID argument and remain paused (`BOOKING_CREATION_RELEASED = false`);
- Customer OS resolves active customer/shipper membership;
- mobile booking persists its idempotency key;
- the old generic legacy adapters remain explicitly detected for retirement; and
- the field workspace is not mistaken for a customer booking form.

This is a static source-contract check, not a live database authorization test. The new workflow run is not yet confirmed.
