import fs from "node:fs";
import assert from "node:assert/strict";

const read = (path) => fs.readFileSync(path, "utf8");
const customerWeb = read("public/customer-os/customer-services/booking-request.html");
const shipperWeb = read("public/shipper/booking-request.html");
const customerMobile = read("mobile/krim-customer/src/CustomerWorkspace.tsx");
const corePlatform = read("core/js/platform.js");
const genericPlatform = read("platform/krim-platform.js");
const portal = read("core/js/portal.js");
const fieldPage = read("app/field/index.html");

for (const [name, source] of [["Customer OS booking", customerWeb], ["Shipper booking", shipperWeb], ["Customer mobile booking", customerMobile]]) {
  assert.ok(source.includes("krim_create_global_shipment_idempotent"), name + " must use the canonical idempotent shipment-creation RPC");
  assert.ok(!/from\(["']shipment_requests["']\)\.insert/.test(source), name + " must not insert into legacy shipment_requests");
}

for (const [name, source] of [["Customer OS booking", customerWeb], ["Shipper booking", shipperWeb]]) {
  assert.ok(source.includes("p_booking_request_id"), name + " must bind retries to a booking request UUID");
  assert.ok(source.includes("p_customer_organization_id"), name + " must pass an organization ID for server-side membership authorization");
  assert.ok(source.includes("BOOKING_CREATION_RELEASED = false"), name + " must remain paused until backend RPC/corridor verification is complete");
}

assert.ok(customerWeb.includes('from("krim_organization_members")'), "Customer OS must resolve active organization membership");
assert.ok(customerWeb.includes("isCustomerMembership"), "Customer OS must filter for customer/shipper membership");
assert.ok(customerMobile.includes("krim_customer_booking_request_"), "Mobile booking must persist its idempotency key across retries");

assert.ok(corePlatform.includes('client.from("shipment_requests").insert([payload])'), "Legacy adapter presence must remain visible to this guard until safely retired");
assert.ok(genericPlatform.includes('"shipment_requests"'), "Legacy generic facade adapter must remain visible to this guard until safely retired");
assert.ok(portal.includes('selected[0] === "create" && role === "customer"'), "Legacy portal create route must remain customer-role gated");
assert.ok(fieldPage.includes('data-portal="field"'), "Field workspace must not be treated as customer intake");

console.log("KRIM customer intake contract checks passed. Canonical booking clients use idempotent RPC; live web booking remains intentionally disabled; legacy adapters remain identified for controlled retirement.");
