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
