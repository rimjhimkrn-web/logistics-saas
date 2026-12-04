/* KRIM public driver review guard — staging only. Never grants an authenticated session. */
(function () {
  "use strict";

  const hostname = String(window.location.hostname || "").toLowerCase();
  const stagingHost =
    hostname === "krim-staging.pages.dev" ||
    hostname.endsWith(".krim-staging.pages.dev");

  if (!stagingHost) return;

  window.KRIM_DRIVER_STAGING_AUTH_GUARD = true;
  window.KRIM_DRIVER_VISUAL_PREVIEW = true;

  // Prevent even an existing browser session from being loaded in public review mode.
  // This returns an unauthenticated result; it never fabricates a user or session.
  const client = window.KRIM_SUPABASE || window.supabaseClient;
  if (client && client.auth) {
    try {
      client.auth.getSession = async () => ({ data: { session: null }, error: null });
      client.auth.getUser = async () => ({ data: { user: null }, error: null });
      client.auth.onAuthStateChange = () => ({
        data: { subscription: { unsubscribe() {} } }
      });
      const blocked = async () => ({
        data: { user: null, session: null },
        error: new Error("Authentication is disabled in the public KRIM staging review.")
      });
      for (const method of [
        "signInWithPassword", "signInWithOtp", "signInWithOAuth",
        "signUp", "exchangeCodeForSession", "setSession", "refreshSession"
      ]) {
        if (typeof client.auth[method] === "function") client.auth[method] = blocked;
      }
    } catch (_) {
      // If the SDK does not allow safe interception, the page remains visibly guarded.
    }
  }

  const isDriverAuthPage = /\/auth\/driver-(signin|signup)\.html$/i.test(window.location.pathname || "");

  function showNotice() {
    if (document.getElementById("krim-driver-staging-auth-guard")) return;

    const banner = document.createElement("section");
    banner.id = "krim-driver-staging-auth-guard";
    banner.setAttribute("role", "status");
    banner.setAttribute("aria-live", "polite");
    banner.style.cssText = [
      "position:relative","z-index:9999","padding:14px 18px",
      "background:#eaf5fb","border:1px solid #b9d8ea",
      "border-radius:12px","color:#123b5b",
      "font:600 13px/1.6 system-ui,sans-serif",
      "margin:12px auto","width:min(1080px,calc(100% - 24px))"
    ].join(";");

    const heading = document.createElement("strong");
    heading.textContent = "KRIM public staging review mode";
    const message = document.createElement("p");
    message.textContent = isDriverAuthPage
      ? "Sign-in and registration are disabled on this preview. Return to the Driver OS to review the interface without an account."
      : "No sign-in is required for visual review. Private driver records are hidden and all operational actions are disabled.";
    message.style.cssText = "margin:5px 0 0;font-weight:400";
    banner.append(heading, message);
    document.body.prepend(banner);

    document.querySelectorAll("form").forEach((form) => {
      form.setAttribute("aria-disabled", "true");
      form.addEventListener("submit", (event) => {
        event.preventDefault();
        event.stopImmediatePropagation();
        message.textContent = "Authentication and registration are disabled in this public staging review.";
      }, true);
    });

    const controls = isDriverAuthPage
      ? "input,select,textarea,button"
      : "main input:not([type=search]),main select:not(#filter):not(#statusFilter),main textarea,main button:not(#refresh):not(#clearFilters):not(#clear):not(#previous):not(#next)";
    document.querySelectorAll(controls).forEach((control) => {
      control.disabled = true;
      control.setAttribute("aria-disabled", "true");
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", showNotice, { once: true });
  } else {
    showNotice();
  }
})();
