import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const root = new URL("../../recovery/production-edge-functions/", import.meta.url);
const read = (slug) => readFileSync(new URL(`${slug}/index.ts`, root), "utf8");
const gps = read("krim-driver-gps-update");
const session = read("krim-driver-tracking-session");
const tracking = read("public-shipment-tracking");

// GPS ingestion must remain closed until both the code-level approval and
// deployment-level legal approval gates are opened.
assert.match(gps, /const CONSENT_NOTICE_APPROVED = false;/);
assert.match(gps, /KRIM_GPS_TRACKING_ENABLED[\"']?\)\s*===\s*[\"']true/);
assert.match(gps, /KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION[\"']?\)\s*===\s*CONSENT_NOTICE_VERSION/);
assert.match(gps, /if\(!gpsLaunchApproved\|\|!CONSENT_NOTICE_APPROVED\)return reply\(503/);
assert.match(gps, /String\\(shipmentState\\.status\\|\\|""\\)\\.toLowerCase\\(\\)!=="in_transit"/);
assert.match(gps, /String\\(driver\\.status\\|\\|""\\)\\.toLowerCase\\(\\)!=="in_transit"/);
assert.match(gps, /stop_reason:[\"']shipment_not_in_transit[\"']/);
assert.match(gps, /stop_reason:[\"']assignment_not_in_transit[\"']/);
assert.match(gps, /\.eq\(\"user_id\",authData\.user\.id\)/);
assert.match(gps, /consent_notice_sha256/);
assert.match(gps, /elapsed<15000/);

// Session start is gated, but a driver must still be able to stop a session.
// The start path independently validates transit, identity, membership,
// assignment/leg identity, native platform and the exact consent notice.
assert.match(session, /const CONSENT_NOTICE_APPROVED = false;/);
assert.match(session, /if\(action===\"start\"&&\(!gpsLaunchApproved\|\|!CONSENT_NOTICE_APPROVED\)\)return reply\(503/);
assert.match(session, /if\(action===\"stop\"\)/);
assert.match(session, /String\\(shipmentState\\.status\\|\\|""\\)\\.toLowerCase\\(\\)!=="in_transit"/);
assert.match(session, /String\\(driver\\.status\\)\\.toLowerCase\\(\\)!=="in_transit"/);
assert.match(session, /verification_status/);
assert.match(session, /licence_number/);
assert.match(session, /role[\"']\)\.eq\([\"']driver/);
assert.match(session, /driver\.shipment_leg_id[\s\S]{0,100}partner\.shipment_leg_id/);
assert.match(session, /consent_notice_sha256/);
assert.match(session, /consent_notice_text/);

// Public tracking has no user JWT by design, so its token and server-side
// authorization gates must not be weakened. GPS must remain hidden when the
// legal launch gate is closed, the shipment is terminal, or session checks fail.
assert.match(tracking, /\^\[A-F0-9\]\{32\}\$/);
assert.match(tracking, /KRIM_GPS_TRACKING_ENABLED/);
assert.match(tracking, /KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION/);
assert.match(tracking, /terminalShipment\s*\|\|\s*!gpsLaunchApproved/);
assert.match(tracking, /neq\(\"source_type\", \"gps\"\)/);
assert.match(tracking, /neq\(\"event_type\", \"gps_position\"\)/);
assert.match(tracking, /session\.consent_notice_sha256/);
assert.match(tracking, /partnerActive && driverInTransit && driverVerified && membershipActive && nativePlatform && consentValid/);
assert.match(tracking, /terminalShipment \? \"completed\"/);

console.log("PASS: archived production GPS, tracking-session and public-tracking safety contracts.");
