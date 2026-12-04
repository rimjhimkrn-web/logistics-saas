import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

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
  if (origin && allowedOrigins.has(origin)) headers["Access-Control-Allow-Origin"] = origin;
  return headers;
}

function reply(status: number, body: unknown, requestId: string, req: Request) {
  return new Response(JSON.stringify({ ...body as Record<string, unknown>, request_id: requestId }), {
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
  if (req.method !== "POST") {
    return reply(405, { ok: false, error: "POST required" }, requestId, req);
  }

  const authorization = req.headers.get("Authorization");
  if (!authorization || !/^Bearer\s+\S+$/i.test(authorization)) {
    return reply(401, { ok: false, error: "Authentication required" }, requestId, req);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    console.error("Workspace route function is missing required server configuration.");
    return reply(503, { ok: false, error: "Workspace verification is temporarily unavailable" }, requestId, req);
  }

  try {
    // Validate the bearer token with Supabase Auth before using any privileged client.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false }
    });
    const { data: authData, error: authError } = await userClient.auth.getUser();
    if (authError || !authData.user) {
      return reply(401, { ok: false, error: "Invalid authentication" }, requestId, req);
    }

    // Role data is read only after caller identity is verified. The service key
    // remains server-side and is never returned to the browser.
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false }
    });
    const { data: assignments, error: roleError } = await adminClient
      .from("krim_user_role_assignments")
      .select("role_id,is_active,krim_security_roles!inner(role_code)")
      .eq("user_id", authData.user.id)
      .eq("is_active", true);

    if (roleError) {
      console.error("Workspace route role lookup failed:", roleError.message);
      return reply(503, { ok: false, error: "Workspace authorization could not be verified" }, requestId, req);
    }

    const roleCodes = (assignments || [])
      .map((assignment: any) => {
        const relation = assignment.krim_security_roles;
        return Array.isArray(relation) ? relation[0]?.role_code : relation?.role_code;
      })
      .filter((code: unknown): code is string => typeof code === "string");

    const isPlatformAdmin = roleCodes.includes("platform_admin") ||
      roleCodes.includes("platform_superadmin");

    // Do not enforce AAL2 here: the login UI must first route platform admins
    // through authenticator enrollment/challenge. Protected admin operations
    // independently enforce AAL2 and active platform role authorization.
    return reply(200, {
      ok: true,
      is_platform_admin: isPlatformAdmin
    }, requestId, req);
  } catch (error) {
    console.error("Workspace route verification failed:", error);
    return reply(500, { ok: false, error: "Workspace verification failed" }, requestId, req);
  }
});
