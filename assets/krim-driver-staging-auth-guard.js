/* KRIM public driver review guard — staging only. No auth bypass. */
(function () {
  "use strict";

  const hostname = String(window.location.hostname || "").toLowerCase();
  const stagingHost =
    hostname === "krim-staging.pages.dev" ||
    hostname.endsWith(".krim-staging.pages.dev");

  if (!stagingHost || window.KRIM_AUTH_DISABLED !== true) return;

  window.KRIM_DRIVER_STAGING_AUTH_GUARD = true;

  function showNotice() {
    if (document.getElementById("krim-driver-staging-auth-guard")) return;

    const banner = document.createElement("section");
    banner.id = "krim-driver-staging-auth-guard";
    banner.setAttribute("role", "status");
    banner.setAttribute("aria-live", "polite");
    banner.style.cssText = [
      "position:relative",
      "z-index:9999",
      "padding:14px 18px",
      "background:#eaf5fb",
      "border:1px solid #b9d8ea",
      "border-radius:12px",
      "color:#123b5b",
      "font:600 13px/1.6 system-ui,sans-serif",
      "margin:12px auto",
      "width:min(1080px,calc(100% - 24px))"
    ].join(";");

    const heading = document.createElement("strong");
    heading.textContent = "KRIM public staging review mode";
    const message = document.createElement("p");
    message.textContent =
      "Sign-in and registration are disabled on this preview. Browse the Driver OS without creating an account or accessing private driver records.";
    message.style.cssText = "margin:5px 0 0;font-weight:400";

    banner.append(heading, message);
    document.body.prepend(banner);

    document.querySelectorAll("form").forEach((form) => {
      form.setAttribute("aria-disabled", "true");
      form.addEventListener("submit", (event) => {
        event.preventDefault();
        event.stopImmediatePropagation();
        message.textContent =
          "This public staging preview does not accept sign-in or registration. Return to the Driver OS preview.";
      }, true);
    });

    document.querySelectorAll("input,select,textarea,button").forEach((control) => {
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
