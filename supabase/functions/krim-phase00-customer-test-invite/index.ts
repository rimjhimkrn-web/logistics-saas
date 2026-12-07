import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const PROJECT_ID = "qrpcivhdxobiaofppbkl";
const STAGING_AUTH_CALLBACK = "https://krim-staging.pages.dev/auth/auth-callback.html";
const ALLOWED_ORIGINS = new Set([
  "https://krim-staging.pages.dev",
  "https://rimjhimkrn-web.github.io",
]);
const originAllowed = (origin: string | null) => !!origin && (
  ALLOWED_ORIGINS.has(origin) ||
  /^https:\/\/[a-z0-9-]+\.krim-staging\.pages\.dev$/.test(origin)
);
const cors = (origin: string | null) => ({
  "Access-Control-Allow-Origin": originAllowed(origin) ? origin! : "null",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store",
  "Content-Type": "application/json",
});
const reply = (body: unknown, status: number, origin: string | null) =>
  new Response(JSON.stringify(body), { status, headers: cors(origin) });

function tokenAal(token: string): string | null {
  try {
    const part = token.split(".")[1];
    if (!part) return null;
    const normalized = part.replace(/-/g, "+").replace(/_/g, "/");
    const claims = JSON.parse(atob(normalized + "=".repeat((4 - normalized.length % 4) % 4)));
    return typeof claims.aal === "string" ? claims.aal : null;
  } catch {
    return null;
  }
}

function isUuidV4(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin");
  if (req.method === "OPTIONS") {
    if (!originAllowed(origin)) return reply({ ok: false, error: "Origin denied." }, 403, origin);
    return new Response(null, { status: 204, headers: cors(origin) });
  }
  if (req.method !== "POST" || !originAllowed(origin)) {
    return reply({ ok: false, error: "Origin or method denied." }, 403, origin);
  }

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply({ ok: false, error: "Authentication required." }, 401, origin);
  }

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (url !== "https://qrpcivhdxobiaofppbkl.supabase.co" || !anonKey || !serviceKey) {
    return reply({ ok: false, error: "Exact Staging project guard failed." }, 503, origin);
  }

  const token = authorization.slice("Bearer ".length);
  const userClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser(token);
  const caller = authData.user;
  if (authError || !caller?.email_confirmed_at) {
    return reply({ ok: false, error: "A confirmed Staging owner session is required." }, 401, origin);
  }
  if (tokenAal(token) !== "aal2") {
    return reply({ ok: false, error: "Verified AAL2 session required.", code: "MFA_REQUIRED" }, 403, origin);
  }

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: superRole, error: roleError } = await admin.from("krim_security_roles")
    .select("id").eq("role_code", "platform_superadmin").single();
  if (roleError || !superRole) {
    return reply({ ok: false, error: "Staging owner role is unavailable." }, 503, origin);
  }
  const { data: assignments, error: assignmentError } = await admin.from("krim_user_role_assignments")
    .select("user_id").eq("role_id", superRole.id).eq("is_active", true);
  if (assignmentError) {
    return reply({ ok: false, error: "Owner authorization lookup failed." }, 500, origin);
  }
  const ownerIds = [...new Set((assignments ?? []).map((row: { user_id: string }) => row.user_id).filter(Boolean))];
  if (ownerIds.length !== 1 || ownerIds[0] !== caller.id) {
    return reply({ ok: false, error: "Only the single designated Staging owner may invite a customer test identity." }, 403, origin);
  }

  const contentType = req.headers.get("content-type") ?? "";
  if (!/^application\\/json(?:\\s*;|$)/i.test(contentType)) {
    return reply({ ok: false, error: "Content-Type must be application/json." }, 415, origin);
  }
  const contentLength = req.headers.get("content-length");
  if (contentLength !== null &&
      (!/^\\d+$/.test(contentLength) || Number(contentLength) > 2048)) {
    return reply({ ok: false, error: "Request body too large." }, 413, origin);
  }
  const reader = req.body?.getReader();
  if (!reader) return reply({ ok: false, error: "JSON request body required." }, 400, origin);
  const chunks: Uint8Array[] = [];
  let totalBytes = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    totalBytes += value.byteLength;
    if (totalBytes > 2048) {
      await reader.cancel();
      return reply({ ok: false, error: "Request body too large." }, 413, origin);
    }
    chunks.push(value);
  }
  const bytes = new Uint8Array(totalBytes);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  let body: unknown;
  try {
    body = JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return reply({ ok: false, error: "Valid JSON body required." }, 400, origin);
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return reply({ ok: false, error: "JSON object required." }, 400, origin);
  }

  const input = body as Record<string, unknown>;
  const runId = input.run_id;
  const emailValue = input.email;
  if (!isUuidV4(runId)) return reply({ ok: false, error: "A UUID v4 run_id is required." }, 400, origin);
  if (typeof emailValue !== "string" || emailValue.length > 254 ||
      !/^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(emailValue.trim())) {
    return reply({ ok: false, error: "A valid customer test email address is required." }, 400, origin);
  }
  const email = emailValue.trim().toLowerCase();

  const { data: users, error: listError } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
  if (listError) return reply({ ok: false, error: "Could not safely check existing Staging accounts." }, 500, origin);
  const existing = users.users.find((user) => user.email?.toLowerCase() === email);
  if (existing) {
    const meta = existing.app_metadata ?? {};
    if (meta.krim_phase00_customer_fixture === true &&
        meta.krim_fixture_run_id === runId &&
        meta.krim_fixture_role === "customer") {
      return reply({
        ok: true,
        staging_project: PROJECT_ID,
        run_id: runId,
        invitation: { status: "already_invited", user_id: existing.id },
        next_step: "The invite email opens the Staging authentication callback. Complete password setup if prompted, then sign in and grant the current Terms and Privacy consent.",
      }, 200, origin);
    }
    return reply({ ok: false, error: "This email already belongs to an existing Staging account. No account was adopted or changed." }, 409, origin);
  }

  const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    redirectTo: STAGING_AUTH_CALLBACK,
    data: {
      krim_account_type: "customer",
      krim_phase00_customer_fixture: true,
      krim_fixture_run_id: runId,
      krim_fixture_role: "customer",
      krim_fixture_label: "KRIM STAGING TEST ONLY",
    },
  });
  if (inviteError || !invited.user) {
    return reply({ ok: false, error: "Customer test invitation could not be sent.", detail: inviteError?.message ?? null }, 502, origin);
  }

  const { error: tagError } = await admin.auth.admin.updateUserById(invited.user.id, {
    app_metadata: {
      krim_phase00_customer_fixture: true,
      krim_fixture_run_id: runId,
      krim_fixture_role: "customer",
    },
  });
  if (tagError) {
    return reply({
      ok: false,
      error: "Invitation was sent but the server-side test marker could not be saved. Stop and reconcile this run before retrying.",
      user_id: invited.user.id,
    }, 500, origin);
  }

  return reply({
    ok: true,
    staging_project: PROJECT_ID,
    run_id: runId,
    invitation: { status: "invited", user_id: invited.user.id },
    next_step: "Open the invitation link to the Staging authentication callback, then sign in and grant the current Terms and Privacy consent. This function does not create an organization, shipment, quote, or booking.",
  }, 200, origin);
});
