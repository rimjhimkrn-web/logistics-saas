# KRIM P0 Legacy Shipment Dependency Scan Results and Ownership Intake Audit — 2026-12-01

## 1. Automated source scan result

The new GitHub Actions dependency scan completed successfully on the audit branch.

- Source files scanned: **1,549**.
- Matched lines: **298**.
- Unique source paths: **94**.
- Artifact: `krim-legacy-shipment-dependency-inventory` (sanitized path/line/token inventory).
- The scan is literal/static; it cannot prove absence of dynamically assembled calls, remote services, manually invoked service-role operations or external schedulers.

Token totals are dominated by canonical tables and functions: `krim_shipment_partner_assignments` (126), `krim_shipment_leg_dispatch_authorizations` (38), `krim_pod_records` (32), `krim_driver_record_trip_event` (20). These reflect canonical workflow use, not necessarily legacy dependencies.

## 2. Important correction: live driver assignment RPC does not write legacy dispatch rows

The current production definition of `public.krim_assign_driver_to_partner_shipment(bigint,uuid)` contains no reference to `shipment_dispatches` or `shipment_requests`. A historical migration `20261105235000_link_driver_assignments_to_partner_legs.sql` contains an older compatibility block that inserted a legacy dispatch row, but that block is not present in the current live function body. Do not treat the historical migration fragment as a current runtime caller.

| Function | `shipment_dispatches` reference | `shipment_requests` reference |
|---|---:|---:|
| `krim_assign_driver_to_partner_shipment` | No | No |
| `krim_dispatch_shipment` | Yes | No |
| `krim_internal_dispatch_assigned_shipment` | No | No |

## 3. Live legacy request intake path

`core/js/platform.js` exposes `createShipmentRequest(values)` which calls Supabase directly:

- `client.from('shipment_requests').insert([payload])`.
- Payload includes pickup, delivery, goods, weight, truck type, customer name and phone number, but does not set `customer_id`.
- Production INSERT policy `Customers can create shipment requests` allows `(auth.uid() = customer_id) OR (customer_id IS NULL)`.
- This direct client path can create a request without binding it to the authenticated customer.
- The legacy request table currently contains **8 rows, 2 with `customer_id IS NULL`**, and 5 with `partner_id IS NULL`.

This is a concrete ownership/accountability defect in the legacy intake design. It is not proof that the two existing null-owner rows were created through this exact frontend function; their provenance has not been established.

`platform/krim-platform.js` also contains a generic legacy `KRIM_API.insert('shipment_requests', [payload])` path. Generic bridge calls can be dynamically supplied, so static literal scans cannot establish all callers.

## 4. Enterprise workspace read fallback

`app/enterprise/index.html` reads canonical `krim_shipments` first, then falls back to `shipment_requests` if the canonical query errors. This can mix legacy/unverified requests into an enterprise shipment view. It must not present legacy delivered labels as verified completed operations. The fallback should be explicitly labelled legacy/incomplete or removed after enterprise migration and access checks are complete.

## 5. Current legacy dispatch RPC remains a compatibility writer

The live `public.krim_dispatch_shipment(bigint,text,jsonb)` body:
- selects the first assigned leg (no caller-supplied exact leg identity);
- checks legacy capacity commitment, partner compliance and capability;
- calls `krim_transition_shipment(...,'dispatched',...)`;
- then inserts or updates `public.shipment_dispatches` with `dispatch_status='dispatched'`.

It does not call canonical `krim_authorize_leg_dispatch` or the exact currentness predicate. It is service-role restricted in the current privilege snapshot. No direct SQL caller, cron command or literal client call was found in bounded scans; external and dynamically invoked callers remain possible.

`krim_internal_dispatch_assigned_shipment(bigint)` has no direct legacy table reference in its current live body, but still uses legacy capacity commitments and lacks the canonical dispatch authorization/currentness contract.

## 6. Remediation design

1. Replace `createShipmentRequest` with an actor-bound canonical customer request RPC that derives customer identity from `auth.uid()`, validates active customer membership and creates canonical shipment/request intake. Do not accept caller-supplied customer ownership.
2. Remove `customer_id IS NULL` from authenticated customer INSERT policy. Public enquiries, if required, must use a separate rate-limited lead-intake endpoint with consent, abuse controls and no implicit shipment ownership.
3. Trace all callers of generic `KRIM_API.insert/update` and restrict it from writes to legacy shipment tables; preserve unrelated legacy functions only where proven necessary.
4. Remove the enterprise legacy fallback from operational completion metrics; if retained for history, label it legacy/unverified and do not count it as a canonical shipment.
5. Retire `krim_dispatch_shipment` after external/dynamic caller review; migrate any required function to explicit shipment-leg ID, exact canonical capacity binding/reservation, `krim_authorize_leg_dispatch`, immediate currentness revalidation and leg-specific event recording.
6. Keep `shipment_dispatches` read-only historical data after all dependencies are migrated. Do not remove the table until triggers, reports, support and archival dependencies are mapped.
7. Reconcile the two existing null-customer requests and three delivered-labelled legacy requests by evidence and provenance; do not delete, silently reassign or treat as verified.
8. Add tests for authenticated insert with omitted customer_id, spoofed customer_id, anonymous intake, partner cross-assignment dispatch, direct delivered writes, enterprise fallback metrics, and canonical customer intake positive path.

## Decision

**Source dependency scan:** PASS (static inventory only).  
**Legacy customer ownership:** P0 defect confirmed in policy + direct client payload.  
**Live driver assignment compatibility insert:** Not present in current production function; historical migration fragment only.  
**Legacy dispatch RPC:** still writes legacy dispatch table and bypasses canonical dispatch authorization.  
**External/dynamic caller closure:** incomplete.  
**Database changes:** none.  
**Migration and dispatch activation:** NO-GO.
