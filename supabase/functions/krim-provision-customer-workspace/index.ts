import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const REQUIRED_POLICY_VERSION = "2026-11-15";

const allowedOrigins = new Set([
  "https://krim-staging.pages.dev",
  "https://rimjhimkrn-web.github.io"
]);

function corsHeadersFor(req: Request) {
  const origin = req.headers.get("Origin");
  const headers: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-request-id",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Cache-Control": "no-store",
    "Vary": "Origin"
  };
  if (origin && allowedOrigins.has(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

function response(status: number, body: Record<string, unknown>, requestId: string, req: Request) {
  return new Response(JSON.stringify({ ...body, request_id: requestId }), {
    status,
    headers: { ...corsHeadersFor(req), "Content-Type": "application/json" }
  });
}

Deno.serve(async (req: Request) => {
  const requestId = req.headers.get("x-request-id") || crypto.randomUUID();
  if (req.method === "OPTIONS") {
    const origin = req.headers.get("Origin");
    if (origin && !allowedOrigins.has(origin)) {
      return new Response("Origin not allowed", { status: 403, headers: { "Vary": "Origin" } });
    }
    return new Response("ok", { headers: corsHeadersFor(req) });
  }
  if (req.method !== "POST") return response(405, { ok: false, error: "POST required" }, requestId, req);

  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer\s+\S+$/i.test(authorization)) {
    return response(401, { ok: false, error: "Authentication required" }, requestId, req);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceRoleKey) {
    console.error("Customer provisioning function is missing server configuration.");
    return response(503, { ok: false, error: "Customer setup is temporarily unavailable" }, requestId, req);
  }

  try {
    const token = authorization.replace(/^Bearer\s+/i, "").trim();
    const userClient = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false }
    });
    // Pass the bearer token explicitly: this client has no persisted browser session.
    const { data: authData, error: authError } = await userClient.auth.getUser(token);
    const user = authData?.user;
    if (authError || !user) return response(401, { ok: false, error: "Invalid or expired session" }, requestId, req);

    if (!user.email_confirmed_at) {
      return response(403, { ok: false, error: "EMAIL_CONFIRMATION_REQUIRED" }, requestId, req);
    }

    const body = await req.json().catch(() => ({}));
    const legalName = typeof body?.legal_name === "string" ? body.legal_name.trim() : "";
    if (legalName.length < 2 || legalName.length > 200) {
      return response(400, { ok: false, error: "Organization name must be between 2 and 200 characters" }, requestId, req);
    }

    // Reject privileged accounts using backend role assignments, never user metadata.
    const serviceClient = createClient(url, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false }
    });

    // Consent must be enforced at this privileged boundary, not only by the
    // browser login flow. A caller can invoke an authenticated Edge Function
    // directly and must not be able to bypass the consent step.
    const { data: consentEvents, error: consentError } = await serviceClient
      .from("krim_user_consent_events")
      .select("id")
      .eq("user_id", user.id)
      .eq("consent_type", "terms_and_privacy")
      .eq("granted", true)
      .eq("policy_version", REQUIRED_POLICY_VERSION)
      .limit(1);
    if (consentError) {
      console.error("Customer provisioning consent check failed:", consentError.message);
      return response(503, { ok: false, error: "CONSENT_STATUS_UNAVAILABLE" }, requestId, req);
    }
    if (!consentEvents?.length) {
      return response(403, { ok: false, error: "CURRENT_TERMS_AND_PRIVACY_ACCEPTANCE_REQUIRED" }, requestId, req);
    }

    const { data: assignments, error: roleError } = await serviceClient
      .from("krim_user_role_assignments")
      .select("is_active,krim_security_roles!inner(role_code)")
      .eq("user_id", user.id)
      .eq("is_active", true);
    if (roleError) {
      console.error("Customer provisioning role check failed:", roleError.message);
      return response(503, { ok: false, error: "Account authorization could not be verified" }, requestId, req);
    }
    const roleCodes = (assignments || []).map((row: any) => {
      const relation = row.krim_security_roles;
      return Array.isArray(relation) ? relation[0]?.role_code : relation?.role_code;
    });
    if (roleCodes.some((code: unknown) => code === "platform_admin" || code === "platform_superadmin")) {
      return response(403, { ok: false, error: "Platform accounts cannot self-provision customer workspaces" }, requestId, req);
    }

    // Ignore any user_id, role, organization_type, or account_type in the request.
    // The only identity passed to the privileged DB primitive is the verified JWT subject.
    const { data: organizationId, error: provisionError } = await serviceClient.rpc(
      "krim_provision_customer_organization_for_user",
      { p_user_id: user.id, p_legal_name: legalName }
    );
    if (provisionError || !organizationId) {
      console.error("Customer organization provisioning failed:", provisionError?.message || "empty organization id");
      const message = provisionError?.message || "";
      if (/different active KRIM workspace|Multiple active customer workspaces|Existing customer workspace membership is not an active owner membership|Existing customer workspace is missing its active organization_owner role assignment/i.test(message)) {
        return response(409, { ok: false, error: "ACCOUNT_WORKSPACE_CONFLICT" }, requestId, req);
      }
      return response(503, { ok: false, error: "Customer workspace could not be created. Please retry or contact KRIM support." }, requestId, req);
    }

    return response(200, {
      ok: true,
      organization_id: organizationId,
      status: "provisioned"
    }, requestId, req);
  } catch (error) {
    console.error("Customer provisioning request failed:", error);
    return response(400, { ok: false, error: "Invalid customer provisioning request" }, requestId, req);
  }
});
