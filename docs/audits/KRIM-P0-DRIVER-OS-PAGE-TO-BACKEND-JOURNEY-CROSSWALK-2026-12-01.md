# KRIM P0 — Driver OS page-to-backend journey crosswalk

Date: 2026-12-01  
Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

## Scope

Static review of the 18 Driver OS staging page scripts and a read-only production catalog/RLS check for the notifications, support-ticket and tracking paths. No authenticated user session was used, no RPC was invoked, no rows were changed, and no shipment/driver workflow was run.

## Page-to-backend inventory

| Driver OS page | Current data/action path | Review finding |
|---|---|---|
| 01 Dashboard | Reads organization membership, driver assignments and driver profile | Direct reads rely on RLS; no action RPC. |
| 02 Assignment inbox | Static HTML | No Supabase dependency. |
| 03 Assignment details | Reads membership, organization and driver assignments | Read-only in this page. |
| 04 Assignment acceptance | Calls `krim_driver_accept_assignment` | Canonical driver acceptance RPC; prior RPC review found actor-bound checks. |
| 05 Driver & vehicle readiness | Reads driver profile, verification documents and `krim_driver_my_vehicle` | Read-only status view; document review remains admin-controlled. |
| 06 Pickup & collection | Calls `krim_driver_record_trip_event` with pickup event | Write action is behind the authenticated form; disabled in public preview. |
| 07 Shipment milestones | Calls `krim_driver_record_trip_event` for in-transit | Delivery completion is not offered by this page; prior RPC review requires current dispatch authorization for trip progression. |
| 08 Route & stop management | Reads assignments, shipment routes and route segments | No mutation RPC in page script. |
| 09 Live tracking | Reads assigned driver tracking events | UI coordinate selection/rendering has now been removed while GPS remains paused; see below. |
| 10 Exceptions & incidents | Calls `krim_driver_record_trip_event` with exception event | Authenticated form action; disabled in public preview. |
| 11 Proof of delivery | Reads driver assignments | POD submission is explicitly paused; no upload or RPC is wired. |
| 12 Failed delivery & returns | Calls `krim_driver_record_trip_event` with exception event | Records a failed-attempt exception only; page states return authorization remains with dispatch. |
| 13 Delivery history | Reads driver assignments | No direct delivery/POD mutation. |
| 14 Earnings & settlements | Reads membership, organization and driver assignments | No driver earnings ledger, payable, payout or settlement table is read. This is not a live financial statement or payout workspace. |
| 15 Performance & quality | Reads assignments, trip events and delivery evidence | Read-only; metrics must not be treated as verified performance without verified event/evidence provenance. |
| 16 Notifications & support | Reads notifications, support tickets and public support messages; marks own notification read; creates support ticket; replies through `krim_customer_reply_support_ticket` | See support/notification notes below. |
| 17 Driver profile & compliance | Reads driver profile and verification-document metadata | No document upload/review action is wired in this page. |
| 18 Security & audit | Reads the current user's security profile, auth sessions and audit events | Read-only account-scoped view; no session or security changes are offered. |

## Confirmed page 09 GPS display refinement

The page previously selected `latitude` and `longitude` from `krim_tracking_events` and rendered coordinates when present, even though the UI also stated that GPS collection was disabled. The driver row policy scopes event reads to an exact active driver assignment, but the display was inconsistent with the current GPS pause.

The page now:
- Selects only event metadata and source/location references.
- Does not select or render coordinate fields.
- States that GPS coordinates are not displayed while tracking is paused.

Read-only production snapshot at audit time: one tracking-event row, zero rows with coordinates, zero rows labelled as GPS by event/source type. This is a point-in-time snapshot, not a guarantee that historical rows will never be present.

The public customer tracking Edge Function's separate legal gate and the driver page's authenticated RLS scope remain distinct controls. No GPS collection flag or Edge Function was changed.

## Notifications and support findings

Production table grants/RLS were inspected for `notifications`, `support_tickets`, `krim_support_ticket_messages` and `krim_tracking_events`.

- `notifications`: authenticated users have SELECT and UPDATE grants; RLS scopes rows to `user_id = auth.uid()`. The page only updates `is_read`, but the database grant/policy is row-level rather than column-level. This remains a P1 least-privilege issue from the broader authorization audit; do not infer that the UI restricts direct API writes to the read flag.
- `support_tickets`: authenticated users have SELECT/INSERT/UPDATE/DELETE grants, but inspected policies include owner SELECT and owner INSERT only. The INSERT check binds `user_id` to `auth.uid()` and requires organization access when an organization ID is supplied. No UPDATE or DELETE policy was present in the inspected catalog, so those grants do not by themselves provide row access.
- `krim_support_ticket_messages`: authenticated SELECT is limited to non-internal messages on tickets owned by the caller; no authenticated direct INSERT/UPDATE/DELETE grant was present.
- `krim_customer_reply_support_ticket` checks that the authenticated user owns the ticket, that the ticket is open/in progress, and validates message length. It does not require a customer role. Therefore the driver page's call may work for an owner-created driver ticket, but it records the event as `customer_reply` with source `customer_support`. This is a semantic/audit attribution mismatch, not proof of a cross-tenant authorization bypass. Introduce a driver-neutral reply endpoint or explicitly generalize and rename the event/source semantics only after caller tracing and migration-source reconciliation.
- The page's new-ticket path inserts an owner-bound support ticket directly. Its UI action is disabled in the public review guard; production policy and support routing should be tested with a dedicated synthetic driver account before release.

## Release gates

1. Resolve driver support-ticket event/source semantics and verify the intended driver support lifecycle.
2. Restrict notification UPDATE to read-state fields at the database boundary, preserving mandatory service/security alerts.
3. Verify every direct-read page against live RLS with synthetic driver A/B accounts and cross-tenant negative tests.
4. Keep GPS coordinate display suppressed while the legal launch gate is paused.
5. Implement a verified driver earnings/payables view only after a supported, approved driver compensation model exists; partner freight settlement remains disabled under KRIM's current India model.
6. Do not reopen pickup, milestone, exception, POD, GPS, support submission or acceptance actions until actual staging JWT tests and end-to-end negative tests pass.

## Verification status

The coordinate-removal code and contract test are committed on the draft PR branch. The newest GitHub Actions run for that commit must pass before this refinement is considered verified. No production schema, RLS, grants, functions, Auth, Storage, Edge Function, tracking flag, payment or settlement setting was changed.
