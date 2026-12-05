# P0-B customer booking → qualified service-request bridge

**Status:** implementation design, source-only; not deployed.

## Verified current behavior (Staging read-only inspection, 2026-12-05)

- `krim_create_global_shipment_idempotent` creates or returns a shipment using `customer_organization_id + booking_request_id`; an identical retry returns the same shipment and a changed payload with the same booking UUID is rejected.
- `krim_shipments` stores `booking_request_id`, `customer_organization_id`, origin/destination location IDs, `total_weight_kg`, and `requested_transport_mode`.
- `krim_customer_service_requests` stores a customer profile, qualification case, route locations, transport mode, cargo weight/unit, requested service date and notes. It has no shipment ID or booking UUID columns today.
- `krim_submit_customer_service_request` authenticates through `auth.uid()`, resolves a verified customer identity and active workspace, creates a request, invokes the existing qualification function, and writes acquisition/audit events.
- `krim_internal_qualify_customer_request` creates a `qualified` case only when origin, destination, transport mode, positive weight, weight unit and requested service date are all present.
- The current booking form calls the idempotent shipment RPC and includes a booking UUID, but the inspected page has no requested-service-date input. Thus a booking cannot currently satisfy the existing six-field qualification contract without adding this field.
- The service-intake migration is absent from the Staging migration ledger, and live ACL inspection shows the intake RPC is not executable by authenticated users. A separate ACL-restoration migration has been added to this PR but is not applied.

## Narrow integration design

### A. Persist the relationship and idempotency identity

Add nullable columns to `krim_customer_service_requests`:
- `shipment_id bigint REFERENCES public.krim_shipments(id)`
- `booking_request_id uuid`

Add:
- a partial unique index on non-null `shipment_id` (one service request per shipment);
- a partial unique index on `(customer_profile_id, booking_request_id)` for non-null booking UUIDs.

Do not use caller-controlled JSON metadata as the authoritative relationship.

### B. Use a dedicated authenticated RPC

Create a separate RPC such as `krim_submit_customer_shipment_service_request(p_shipment_id bigint, p_booking_request_id uuid, p_requested_service_date date, p_notes text)`. Do not overload the existing PostgREST function signature.

The RPC must:
1. Require `auth.uid()`.
2. Resolve exactly one verified `krim_customer_identity_links` row and active `krim_customer_workspace_profiles` row.
3. Require the identity-link organization and active workspace organization to agree.
4. Require the shipment's `customer_organization_id` to equal that organization and its stored `booking_request_id` to equal the supplied UUID.
5. Acquire a transaction advisory lock on organization + booking UUID.
6. Return the already-linked request for an identical retry; reject any conflicting existing link.
7. Derive origin, destination, transport mode and weight from the owned shipment row; use `kg` because the shipment column is explicitly `total_weight_kg`.
8. Require a valid, non-past requested service date from the customer.
9. Reuse the existing intake/qualification business logic so qualification, acquisition and audit semantics are not duplicated or bypassed. If a safe shared internal helper is required, extract it once and keep browser execution revoked.
10. Link the created request to shipment and booking UUID in the same transaction. A failure must roll back both request creation and linkage.
11. Grant execution only to `authenticated`; revoke PUBLIC and anon. Keep internal helpers unavailable to browser roles.

### C. Booking form change

Add a required requested-service-date input to `public/shipper/booking-request.html`, validate it client-side for usability and again in SQL, and call the dedicated bridge RPC only after the shipment RPC returns a shipment ID. Reuse the same client-generated booking UUID for both calls. Do not interpret shipment creation as a confirmed booking, quote, provider match or dispatch.

### D. Acceptance tests

- Unauthenticated call rejected.
- Verified customer A cannot link customer B's shipment, even if B's shipment ID and booking UUID are known.
- Organization mismatch, inactive workspace, unverified identity, mismatched booking UUID and past/missing service date rejected with no writes.
- First valid request creates exactly one service request and one qualification case, with the expected profile, shipment, route, mode, weight, kg unit, date and booking UUID.
- Identical retry returns the same service-request ID and qualification-case ID; no duplicate acquisition or audit events.
- Same booking UUID with a different shipment or conflicting details rejected.
- A shipment with no matching customer identity/workspace cannot be linked.
- The internal qualification helper remains inaccessible directly to authenticated users.
- The existing generic customer-intake RPC continues to work for non-booking enquiries after its intended ACL is restored.

## Explicit non-goals

No quote generation, pricing, provider matching, partner invitation, booking acceptance, payment collection, dispatch or shipment confirmation. Those require separate verified workflows.

## Release gates

This is design only. Before staging execution: reconcile migration history; regenerate canonical SQL with the approved Supabase CLI; review schema/index/function ACLs; run migration and SQL tests in an isolated local database; then obtain explicit authorization before applying to Staging. No Staging or production mutation is authorized by this document.
