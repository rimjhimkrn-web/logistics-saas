import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const allowedOrigins = new Set([
  "https://krim-staging.pages.dev",
  "https://rimjhimkrn-web.github.io"
]);

function corsHeaders(origin: string | null): Record<string, string> {
  const allowed = origin && allowedOrigins.has(origin) ? origin : "https://krim-staging.pages.dev";
  return {
    "Access-Control-Allow-Origin": allowed,
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-request-id",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
    "Cache-Control": "no-store"
  };
}

function reply(status: number, body: unknown, origin: string | null) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(origin), "Content-Type": "application/json" }
  });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders(origin) });
  if (req.method !== "POST") return reply(405, { error: "POST required" }, origin);

  if (origin && !allowedOrigins.has(origin)) {
    return reply(403, { error: "Origin not permitted" }, origin);
  }

  const requestId = req.headers.get("x-request-id") ?? crypto.randomUUID();
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply(401, { error: "Authentication required", request_id: requestId }, origin);
  }

  const declaredLength = Number(req.headers.get("content-length") ?? "0");
  if (declaredLength > 4096) {
    return reply(413, { error: "Request is too large", request_id: requestId }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return reply(503, { error: "Quote request service is not configured", request_id: requestId }, origin);
  }

  try {
    const body = await req.json();
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return reply(400, { error: "A JSON object is required", request_id: requestId }, origin);
    }
    const requestIdValue = (body as Record<string, unknown>).request_id;
    const serviceRequestId = typeof requestIdValue === "number"
      ? requestIdValue
      : typeof requestIdValue === "string" && /^\d+$/.test(requestIdValue)
        ? Number(requestIdValue)
        : NaN;
    if (!Number.isSafeInteger(serviceRequestId) || serviceRequestId <= 0) {
      return reply(400, { error: "A valid request_id is required", request_id: requestId }, origin);
    }

    // Verify the caller's JWT using the anon client; never accept a user ID
    // supplied in the request body or user metadata as identity evidence.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false }
    });
    const token = authorization.slice("Bearer ".length);
    const { data: authData, error: authError } = await userClient.auth.getUser(token);
    const user = authData.user;
    if (authError || !user) {
      return reply(401, { error: "Invalid authentication", request_id: requestId }, origin);
    }
    if (!user.email_confirmed_at) {
      return reply(403, { error: "Confirm your email before requesting a quote", code: "EMAIL_CONFIRMATION_REQUIRED", request_id: requestId }, origin);
    }

    // The database RPC is service-role-only. Its p_verified_user_id argument
    // comes exclusively from the verified Auth response above.
    const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false }
    });
    const { data, error } = await serviceClient.rpc("krim_internal_request_customer_quote", {
      p_request_id: serviceRequestId,
      p_verified_user_id: user.id
    });

    if (error) {
      console.error("Customer quote request rejected", {
        request_id: requestId,
        code: error.code ?? null,
        message: error.message
      });
      const message = error.message ?? "";
      if (message.includes("Service request not found") ||
          message.includes("One verified customer identity") ||
          message.includes("Active customer workspace") ||
          message.includes("Active customer organization membership")) {
        return reply(404, { error: "The requested customer service request is unavailable", request_id: requestId }, origin);
      }
      if (message.includes("not ready") ||
          message.includes("qualified customer request") ||
          message.includes("request type cannot")) {
        return reply(409, { error: "This request is not yet eligible for quote processing", request_id: requestId }, origin);
      }
      if (message.includes("Platform administrators")) {
        return reply(403, { error: "This account cannot submit customer quote requests", request_id: requestId }, origin);
      }
      return reply(503, { error: "The quote request could not be queued", request_id: requestId }, origin);
    }

    if (!data || !["queued", "already_orchestrated"].includes(data.status)) {
      console.error("Unexpected quote request result", { request_id: requestId });
      return reply(503, { error: "The quote request could not be confirmed", request_id: requestId }, origin);
    }

    return reply(data.status === "queued" ? 202 : 200, {
      success: true,
      status: data.status,
      request_id: data.request_id,
      orchestration_run_id: data.orchestration_run_id,
      run_number: data.run_number,
      next_stage: data.next_stage ?? null,
      message: data.status === "queued"
        ? "Your qualified request has entered the quote-processing queue. This is not a confirmed price or booking."
        : "This request is already in quote processing.",
      request_trace_id: requestId
    }, origin);
  } catch (error) {
    console.error("Customer quote request handler error", {
      request_id: requestId,
      message: error instanceof Error ? error.message : "unknown_error"
    });
    return reply(400, { error: "Invalid quote request", request_id: requestId }, origin);
  }
});
