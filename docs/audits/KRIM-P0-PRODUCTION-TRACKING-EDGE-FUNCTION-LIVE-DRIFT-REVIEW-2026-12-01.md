# KRIM P0 — Production tracking Edge Function live-drift review
Date: 2026-12-01

## Scope and method
Read-only comparison of the currently deployed Production Edge Function `index.ts` sources with `main` and the historical `staging/phase00-env-isolation` source tree. Live source retrieved through the Supabase Edge Function read API; repository source retrieved from GitHub. No function was invoked, deployed, disabled, or modified. No secrets were read.

Production deployment inventory confirms:
- `krim-driver-gps-update`: ACTIVE, version 9, JWT verification enabled.
- `krim-driver-tracking-session`: ACTIVE, version 7, JWT verification enabled.
- `public-shipment-tracking`: ACTIVE, version 23, JWT verification disabled by design for secure-token public lookup.
- `global-admin-control`: ACTIVE, version 28, JWT verification enabled.

The deployment `ezbr_sha256` values are platform bundle identifiers, not Git commit SHAs. They cannot establish commit provenance.

## Source crosswalk
- Production `global-admin-control` deployed `index.ts` exactly matches `main` byte-for-byte (15,242 characters).
- The three tracking-related deployed sources differ from `main`.
- For GPS upload, driver tracking session and public shipment tracking, the Phase00 branch has the same Git blob identities as `main`; it does not recover the deployed-only additions.
- Therefore, the three deployed changes remain live-only source drift in the inspected repository refs. No authoritative source commit was recovered in this pass.

## Exact live-only changes identified

### 1. `krim-driver-gps-update` — deployed v9
Five added lines (no removed lines) re-read the canonical `krim_shipments.status` for the assigned shipment and reject GPS uploads unless the shipment itself is `in_transit`. If not in transit, the handler stops the matching active tracking session with reason `shipment_not_in_transit` and returns HTTP 409.

The repository source already checks driver-assignment status; the deployed addition independently checks shipment lifecycle status. Preserve this defense.

### 2. `krim-driver-tracking-session` — deployed v7
Three added lines read the canonical shipment status and reject creation of a tracking session unless the shipment itself is `in_transit`. This supplements the driver assignment and consent checks in the repository version.

### 3. `public-shipment-tracking` — deployed v23
The deployed source adds a server-side GPS legal-launch gate requiring:
- `KRIM_GPS_TRACKING_ENABLED=true`
- `KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION=2026-11-15-v1`

The gate is applied before active tracking sessions are considered for customer-facing GPS exposure. This replaces the repository's weaker candidate-selection expression and prevents stale or previously recorded GPS positions being exposed while GPS tracking is paused.

The GPS upload function also contains `CONSENT_NOTICE_APPROVED=false`; consequently GPS upload remains paused even if environment flags are set. Do not change this constant or enable the environment flags without approved notice, retention, deletion/legal-hold controls and explicit launch approval.

## Security interpretation
These are additive shipment-state and legal-visibility safeguards. Their absence from Git `main` is a deployment reproducibility and source-governance defect, not a reason to redeploy the older repository versions.

Required remediation:
1. Preserve deployed source snapshots as protected recovery evidence, with access-controlled encrypted retention.
2. Reconstruct reviewed source-controlled files that retain the live shipment-in-transit checks and GPS legal-visibility gate.
3. Add contract tests for: shipment not in transit blocks GPS session creation; shipment leaving transit stops/rejects GPS upload; public tracking never returns GPS points while legal gate is closed; terminal shipments never expose GPS; driver/partner/leg identity remains exact.
4. Establish a documented source commit and release manifest before any future deployment.
5. Separately audit deployment dependencies and environment variable *names*; never export secret values.

## Decision
- Production deployed source retrieved for the four reviewed functions: PASS.
- Production global-admin-control parity with main: PASS.
- Tracking/GPS source parity with main: FAIL (three live-only drifted functions).
- Historical Phase00 recovery of those three live-only changes: NOT FOUND in inspected tree.
- Authoritative deployment-to-commit provenance: unresolved.
- No redeployment or code replacement authorized by this audit.
- GPS collection remains disabled; payments, refunds and partner settlement remain NO-GO.

## Safety
No live Edge Function invocation, deployment, deletion, environment-variable read, secret access, database write, Storage change or production setting change occurred.
