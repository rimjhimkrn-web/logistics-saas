import assert from "node:assert/strict";
import fs from "node:fs";
import vm from "node:vm";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const configSource = fs.readFileSync(path.resolve(here, "../../config.js"), "utf8");
const PROD = "https://ebltviniygljwwseplph.supabase.co";
const STAGE = "https://qrpcivhdxobiaofppbkl.supabase.co";
const PROD_KEY = "sb_publishable_8xzZUeubYp_nIxVRWEQdiw_2H4RkHAa";
const STAGE_KEY = "sb_publishable_WYEwWxfNmMryQCu-mLAlQg_FRmn4_O3";

function resolve(hostname, override = undefined, meta = undefined) {
  let created;
  const window = {
    location: { hostname, pathname: "/", origin: `https://${hostname}` },
    KRIM_ENVIRONMENT: override,
    supabase: { createClient(url, key) { created = { url, key }; return created; } }
  };
  const document = {
    scripts: [],
    querySelector(selector) {
      return selector === 'meta[name="krim-environment"]' && meta
        ? { content: meta }
        : null;
    }
  };
  vm.runInNewContext(configSource, { window, document, URL, Object, String, Array });
  return { env: window.KRIM_ENVIRONMENT, client: created };
}

const stagingHosts = [
  "krim-staging.pages.dev",
  "audit-branch.krim-staging.pages.dev",
  "856f18c8.krim-staging.pages.dev"
];
for (const host of stagingHosts) {
  const result = resolve(host, "production", "production");
  assert.equal(result.env, "preview", `${host} must override hostile production metadata`);
  assert.equal(result.client.url, STAGE, `${host} must use staging project`);
  assert.equal(result.client.key, STAGE_KEY, `${host} must use staging publishable key`);
  assert.equal(result.client.url === PROD, false);
}

const production = resolve("rimjhimkrn-web.github.io", "production");
assert.equal(production.env, "production");
assert.equal(production.client.url, PROD);
assert.equal(production.client.key, PROD_KEY);

const local = resolve("localhost");
assert.equal(local.env, "development");
assert.equal(local.client.url, STAGE);
assert.equal(local.client.key, STAGE_KEY);

const platformConfig = fs.readFileSync(path.resolve(here, "../../platform/krim-config.js"), "utf8");
assert.match(platformConfig, /hostname === "krim-staging\.pages\.dev"/);
assert.match(platformConfig, /qrpcivhdxobiaofppbkl/);
assert.match(platformConfig, /ebltviniygljwwseplph/);
const platformClient = fs.readFileSync(path.resolve(here, "../../platform/krim-supabase.js"), "utf8");
assert.match(platformClient, /if \(!SUPABASE_URL \|\| !SUPABASE_PUBLISHABLE_KEY\)/);
assert.doesNotMatch(platformClient, /ebltviniygljwwseplph/);

console.log("PASS: staging hostnames override hostile environment metadata and select Staging Supabase.");
console.log("PASS: production hostname selects Production Supabase.");
console.log("PASS: localhost selects Staging Supabase.");
console.log("PASS: shared platform client fails closed instead of hardcoding Production.");

const authGuard = fs.readFileSync(path.resolve(here, "../../assets/krim-driver-staging-auth-guard.js"), "utf8");
assert.match(authGuard, /hostname\.endsWith\("\.krim-staging\.pages\.dev"\)/);
assert.match(authGuard, /if \(!stagingHost\) return/);
assert.match(authGuard, /stopImmediatePropagation/);
assert.match(authGuard, /select:not\(#filter\):not\(#statusFilter\)/);
assert.match(authGuard, /button:not\(#refresh\):not\(#clearFilters\):not\(#clear\):not\(#previous\):not\(#next\)/);
assert.doesNotMatch(authGuard, /fetch\s*\(|\.rpc\s*\(/);
for (const authPage of ["../../auth/driver-signin.html", "../../auth/driver-signup.html"]) {
  const html = fs.readFileSync(path.resolve(here, authPage), "utf8");
  assert.match(html, /krim-driver-staging-auth-guard\.js/);
  assert.doesNotMatch(html, /<script defer src=.*krim-driver-staging-auth-guard/);
}
console.log("PASS: driver sign-in and registration forms are blocked only on staging preview hosts.");


const mockAuth = {
  async getSession() { return { data: { session: { user: { id: "should-not-leak" } } }, error: null }; },
  async getUser() { return { data: { user: { id: "should-not-leak" } }, error: null }; },
  onAuthStateChange() { throw new Error("original auth listener must not run in preview"); },
  async signInWithPassword() { throw new Error("original sign-in must not run in preview"); },
  async signUp() { throw new Error("original sign-up must not run in preview"); }
};
const stagingGuardWindow = {
  location: { hostname: "fix-driver-staging-supabase.krim-staging.pages.dev", pathname: "/auth/driver-signin.html" },
  KRIM_AUTH_DISABLED: true,
  KRIM_SUPABASE: { auth: mockAuth }
};
const stagingGuardDocument = { readyState: "loading", addEventListener() {} };
vm.runInNewContext(authGuard, { window: stagingGuardWindow, document: stagingGuardDocument });
assert.equal(stagingGuardWindow.KRIM_DRIVER_STAGING_AUTH_GUARD, true);
assert.equal(stagingGuardWindow.KRIM_DRIVER_VISUAL_PREVIEW, true);
assert.equal((await stagingGuardWindow.KRIM_SUPABASE.auth.getSession()).data.session, null);
assert.equal((await stagingGuardWindow.KRIM_SUPABASE.auth.getUser()).data.user, null);
assert.match((await stagingGuardWindow.KRIM_SUPABASE.auth.signInWithPassword()).error.message, /disabled/);
assert.match((await stagingGuardWindow.KRIM_SUPABASE.auth.signUp()).error.message, /disabled/);

const productionAuth = { async getSession() { return { data: { session: "production-session" }, error: null }; } };
const productionGuardWindow = {
  location: { hostname: "rimjhimkrn-web.github.io", pathname: "/auth/driver-signin.html" },
  KRIM_AUTH_DISABLED: false,
  KRIM_SUPABASE: { auth: productionAuth }
};
vm.runInNewContext(authGuard, { window: productionGuardWindow, document: stagingGuardDocument });
assert.equal(productionGuardWindow.KRIM_DRIVER_STAGING_AUTH_GUARD, undefined);
assert.equal((await productionGuardWindow.KRIM_SUPABASE.auth.getSession()).data.session, "production-session");
console.log("PASS: staging preview returns no session and blocks sign-in/sign-up before page scripts run.");
console.log("PASS: production auth behavior remains untouched.");

const driverPreviewPages = [
  [1, "driver-dashboard"], [3, "assignment-details"], [4, "assignment-acceptance"],
  [5, "driver-vehicle-readiness"], [6, "pickup-collection"], [7, "shipment-milestones"],
  [8, "route-stop-management"], [9, "live-tracking"], [10, "exceptions-incidents"],
  [11, "proof-of-delivery"], [12, "failed-delivery-returns"], [13, "delivery-history"],
  [14, "earnings-settlements"], [15, "performance-quality"], [16, "notifications-support"],
  [17, "driver-profile-compliance"], [18, "security-audit"]
];
for (const [number, slug] of driverPreviewPages) {
  const htmlPath = `../../app/driver/staging/page-${String(number).padStart(2, "0")}-${slug}.html`;
  const html = fs.readFileSync(path.resolve(here, htmlPath), "utf8");
  const configAt = html.indexOf('<script src="../../../config.js"></script>');
  const guardAt = html.indexOf('<script src="../../../assets/krim-driver-staging-auth-guard.js"></script>');
  assert.ok(configAt >= 0 && guardAt > configAt && guardAt < html.indexOf("</head>"), `page ${number} must load the guard synchronously after config`);
  assert.match(html, /Public visual preview|PUBLIC VISUAL PREVIEW/);
}
const staticInbox = fs.readFileSync(path.resolve(here, "../../app/driver/staging/page-02-assignment-inbox.html"), "utf8");
assert.match(staticInbox, /krim-driver-staging-auth-guard\.js/);
assert.doesNotMatch(staticInbox, /supabase-js|auth\.getSession|\.rpc\s*\(/i);
console.log("PASS: all 17 authenticated driver pages load the staging guard before inline page logic.");
console.log("PASS: the static assignment inbox remains independent of Supabase.");

const staticGuardWindow = {
  location: { hostname: "fix-driver-staging-supabase.krim-staging.pages.dev", pathname: "/app/driver/staging/page-02-assignment-inbox.html" },
  KRIM_SUPABASE: null
};
vm.runInNewContext(authGuard, { window: staticGuardWindow, document: stagingGuardDocument });
assert.equal(staticGuardWindow.KRIM_DRIVER_STAGING_AUTH_GUARD, true);
console.log("PASS: static driver inbox is guarded on staging without adding Supabase.");

const syntheticFixture = fs.readFileSync(path.resolve(here, "../../assets/krim-driver-synthetic-preview.js"), "utf8");
assert.match(syntheticFixture, /SYNTHETIC · NOT LIVE DATA/);
assert.match(syntheticFixture, /Fictional demonstration values/);
assert.doesNotMatch(syntheticFixture, /fetch\s*\(|\.rpc\s*\(|storage\.from|navigator\.geolocation|createClient/i);
for (const [number, slug] of driverPreviewPages) {
  const htmlPath = `../../app/driver/staging/page-${String(number).padStart(2, "0")}-${slug}.html`;
  const html = fs.readFileSync(path.resolve(here, htmlPath), "utf8");
  assert.match(html, /krim-driver-synthetic-preview\.js/, `page ${number} must load its synthetic fixture`);
}
const fixturePage02 = fs.readFileSync(path.resolve(here, "../../app/driver/staging/page-02-assignment-inbox.html"), "utf8");
assert.match(fixturePage02, /krim-driver-synthetic-preview\.js/);
console.log("PASS: all 18 Driver OS pages load a page-specific, disconnected synthetic fixture.");
console.log("PASS: fixture code contains no Supabase, RPC, Storage, network fetch or GPS integration.");

const trackingPage = fs.readFileSync(path.resolve(here, "../../app/driver/staging/page-09-live-tracking.html"), "utf8");
assert.match(trackingPage, /GPS coordinates are not displayed while tracking is paused/);
assert.doesNotMatch(trackingPage, /latitude,longitude|Recorded coordinates|e\.latitude|e\.longitude/);
console.log("PASS: driver tracking review does not select or render stored GPS coordinates while tracking is paused.");

for (const file of [
  "../../public/partner/driver-invitations.html",
  "../../app/partner/driver-vehicle-assignment.html",
  "../../app/partner/vehicle-registry.html"
]) {
  const source = fs.readFileSync(path.resolve(here, file), "utf8");
  assert.ok(source.includes('location.hostname.endsWith(".krim-staging.pages.dev")'), `${file} must recognize Cloudflare branch preview subdomains`);
  assert.doesNotMatch(source, /hostname\s*===\s*["']krim-staging\.pages\.dev["']\s*;/, `${file} must not use apex-only staging detection`);
}
console.log("PASS: driver invitation, driver-vehicle binding and vehicle registry previews recognize Cloudflare branch subdomains.");



