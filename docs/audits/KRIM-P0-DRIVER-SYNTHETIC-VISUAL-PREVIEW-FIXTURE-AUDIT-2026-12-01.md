# KRIM P0 — Driver synthetic visual-preview fixture audit

Date: 2026-12-01  
Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

## Change

Added `assets/krim-driver-synthetic-preview.js` and loaded it on all 18 Driver OS staging review pages.

The fixture is selected by the page number and adds a clearly marked, page-specific sample panel. It covers:
- Dashboard and assignment inbox/details/acceptance.
- Driver and vehicle readiness.
- Pickup, milestones, route stops and tracking.
- Incidents, proof of delivery and failed delivery/returns.
- Delivery history, earnings/settlement, performance.
- Notifications/support, driver profile/compliance and security/audit.

Every panel is labelled **SYNTHETIC · NOT LIVE DATA** and explains that values are fictional and disconnected from KRIM records.

## Safety properties

- No Supabase client is created or accessed by the fixture.
- No `fetch`, RPC, Storage, GPS/geolocation, upload, notification, payment, settlement or workflow operation is called.
- No forms, action buttons or interactive controls are added.
- The staging hostname check returns immediately on non-staging hosts.
- Existing staging-only auth guard remains responsible for returning no session and disabling page actions.
- Example references use the `DEMO-` prefix; names and route examples are fictional.
- Tracking sample explicitly says GPS is paused and displays no coordinates.
- POD sample says not submitted/not verified and confirms no evidence exists.
- Earnings sample shows no payable balance; partner settlement remains disabled.
- Notification sample is not delivered and no message is sent.

## Verification added

Extended `tests/security/driver-staging-supabase-isolation.test.mjs` to assert:
- All 18 Driver OS pages load the fixture.
- Fixture has explicit synthetic-data labels.
- Fixture contains no network fetch, Supabase client, RPC, Storage or GPS integration.

The GitHub Actions contract workflow is triggered by the new commits. Its result must be checked before describing this change as test-passing.

## Limits and remaining gates

This is a static visual-review layer, not a backend integration or workflow test. It does not certify browser runtime behavior or staging project selection. Owner-side diagnostic confirmation remains pending: the diagnostic must show environment `preview`, project reference `qrpcivhdxobiaofppbkl`, and result `PASS`.

PR #283 remains draft and unmerged. Do not merge, enable authentication, activate GPS, reopen POD, create real assignments, send notifications, or enable payments/settlement as part of this preview work.
