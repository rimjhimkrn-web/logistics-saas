import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const allowedOrigins = new Set([
  "https://krim-staging.pages.dev",
  "https://rimjhimkrn-web.github.io"
]);

function corsHeaders(origin: string | null): Record<string, string> {
  const headers: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-request-id, x-retry-count",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
    "Cache-Control": "no-store"
  };
  if (origin && allowedOrigins.has(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

function reply(status: number, body: unknown, origin: string | null) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(origin), "Content-Type": "application/json" }
  });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (origin && !allowedOrigins.has(origin)) {
    return reply(403, { error: "Origin not permitted" }, origin);
  }
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders(origin) });
  }
  if (req.method !== "POST") return reply(405, { error: "POST required" }, origin);

  const suppliedRequestId = req.headers.get("x-request-id");
  const requestId = suppliedRequestId && /^[A-Za-z0-9._:-]{1,80}$/.test(suppliedRequestId)
    ? suppliedRequestId
    : crypto.randomUUID();
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply(401, { error: "Authentication required", request_id: requestId }, origin);
  }

  const declaredLength = req.headers.get("content-length");
  if (declaredLength !== null &&
      (!/^\d+$/.test(declaredLength) || Number(declaredLength) > 4096)) {
    return reply(413, { error: "Request is too large", request_id: requestId }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return reply(503, { error: "Quote request service is not configured", request_id: requestId }, origin);
  }

  try {
    const contentType = req.headers.get("content-type") ?? "";
    if (!/^application\\/json(?:\\s*;|$)/i.test(contentType)) {
      return reply(415, { error: "Content-Type must be application/json", request_id: requestId }, origin);
    }

    const reader = req.body?.getReader();
    if (!reader) {
      return reply(400, { error: "A JSON request body is required", request_id: requestId }, origin);
    }
    const chunks: Uint8Array[] = [];
    let totalBytes = 0;
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      totalBytes += value.byteLength;
      if (totalBytes > 4096) {
        await reader.cancel();
        return reply(413, { error: "Request is too large", request_id: requestId }, origin);
      }
      chunks.push(value);
    }
    const bodyBytes = new Uint8Array(totalBytes);
    let offset = 0;
    for (const chunk of chunks) {
      bodyBytes.set(chunk, offset);
      offset += chunk.byteLength;
    }
    const rawBody = new TextDecoder().decode(bodyBytes);
    let body: unknown;
    try {
      body = JSON.parse(rawBody);
    } catch {
      return reply(400, { error: "A valid JSON object is required", request_id: requestId }, origin);
    }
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
        ? "Your qualified request has been recorded for quote processing. No price, provider match or booking has been generated."
        : "This request already has an orchestration record. No price or booking is confirmed.",
      request_trace_id: requestId
    }, origin);
  } catch (error) {
    console.error("Customer quote request handler error", {
      request_id: requestId,
      message: error instanceof Error ? error.message : "unknown_error"
    });
    return reply(503, { error: "The quote request service is temporarily unavailable", request_id: requestId }, origin);
  }
});
