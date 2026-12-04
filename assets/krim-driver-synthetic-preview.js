/* KRIM Driver OS — disconnected synthetic visual-review fixtures.
 * No Supabase client, fetch, RPC, storage, GPS, or operational action is used here.
 * Every value is fictional and must never be interpreted as a KRIM business record.
 */
(function () {
  "use strict";
  const host = String(window.location.hostname || "").toLowerCase();
  if (!(host === "krim-staging.pages.dev" || host.endsWith(".krim-staging.pages.dev"))) return;

  const fixtures = {
    1: ["Dashboard snapshot", [
      ["Demo assignment", "DEMO-SHP-0001 · Offered"],
      ["Sample route", "Ranchi → Jamshedpur · Road"],
      ["Next step", "Review assignment details · No action available"]
    ]],
    2: ["Assignment inbox sample", [
      ["DEMO-SHP-0001", "Offered · Sample lane · Review only"],
      ["DEMO-SHP-0002", "Awaiting partner response · Illustrative"],
      ["Inbox state", "No live assignments are loaded"]
    ]],
    3: ["Assignment detail sample", [
      ["Reference", "DEMO-SHP-0001 · Fictional"],
      ["Cargo / mode", "General cargo · Road · Sample only"],
      ["Assignment state", "Offered · Not accepted"]
    ]],
    4: ["Acceptance flow sample", [
      ["Offer", "DEMO-SHP-0001 · Fictional partner offer"],
      ["Decision", "No acceptance submitted"],
      ["Safety gate", "Real acceptance requires authenticated partner and driver eligibility checks"]
    ]],
    5: ["Readiness sample", [
      ["Driver profile", "Demo Driver A · Not a real person"],
      ["Licence review", "Sample status: pending review"],
      ["Vehicle readiness", "Sample vehicle · Not approved for dispatch"]
    ]],
    6: ["Pickup sample", [
      ["Shipment", "DEMO-SHP-0001 · Sample only"],
      ["Collection stage", "Not started"],
      ["Evidence", "No pickup evidence selected or uploaded"]
    ]],
    7: ["Milestone sample", [
      ["Current milestone", "Awaiting pickup · Illustrative"],
      ["Next milestone", "Pickup confirmed by authorized workflow"],
      ["Delivery rule", "A driver milestone cannot mark a shipment delivered"]
    ]],
    8: ["Route and stop sample", [
      ["Sample route", "Ranchi → Jamshedpur · Fictional lane"],
      ["Stops", "1 origin · 1 destination · No live navigation"],
      ["Route changes", "Disabled in public visual preview"]
    ]],
    9: ["Tracking preview sample", [
      ["Tracking state", "GPS paused · No live location displayed"],
      ["Sample progress", "Dispatch preparation · Illustrative only"],
      ["Privacy", "No coordinates, device data, or tracking session is loaded"]
    ]],
    10: ["Incident sample", [
      ["Reference", "DEMO-INC-0001 · Fictional"],
      ["Category", "Delay risk · Sample classification"],
      ["Submission", "No incident report has been created"]
    ]],
    11: ["Proof of delivery sample", [
      ["Shipment", "DEMO-SHP-0001 · Fictional"],
      ["POD state", "Not submitted · Not verified"],
      ["Evidence", "No file, signature, recipient or delivery confirmation exists"]
    ]],
    12: ["Failed delivery sample", [
      ["Attempt", "DEMO-SHP-0002 · Illustrative only"],
      ["Reason", "Recipient unavailable · Sample scenario"],
      ["Return workflow", "Not initiated; no shipment state changed"]
    ]],
    13: ["Delivery history sample", [
      ["DEMO-SHP-0003", "Sample completed scenario · Not a KRIM shipment"],
      ["DEMO-SHP-0004", "Sample exception scenario · Not a KRIM shipment"],
      ["Record source", "Static fixture only · No database history loaded"]
    ]],
    14: ["Earnings and settlement sample", [
      ["Illustrative earning", "₹0.00 · No payable balance"],
      ["Settlement state", "Not initiated · Partner settlement disabled"],
      ["Financial records", "No payment, invoice, payout or bank reference exists"]
    ]],
    15: ["Performance sample", [
      ["Sample measure", "On-time milestone tracking · Not calculated"],
      ["Evidence quality", "No real POD or incident evidence"],
      ["Score", "Not available · No performance rating is assigned"]
    ]],
    16: ["Notifications and support sample", [
      ["Service alert", "Sample: assignment status changed · Not delivered"],
      ["Support ticket", "DEMO-TKT-0001 · Not created or sent"],
      ["Delivery state", "No email, SMS, push or WhatsApp message was sent"]
    ]],
    17: ["Profile and compliance sample", [
      ["Profile", "Demo Driver A · Fictional"],
      ["Verification", "Pending sample state · Not verified"],
      ["Documents", "No licence, identity or vehicle documents are stored"]
    ]],
    18: ["Security and audit sample", [
      ["Session", "No authenticated session in public preview"],
      ["Security event", "DEMO-AUD-0001 · Static illustrative event"],
      ["Audit integrity", "No real account, access event or security log is exposed"]
    ]]
  };

  function addFixture() {
    if (document.getElementById("krim-driver-synthetic-preview")) return;
    const match = String(window.location.pathname || "").match(/page-(\d{2})-/);
    const pageNumber = match ? Number(match[1]) : 0;
    const fixture = fixtures[pageNumber];
    const main = document.querySelector("main");
    if (!fixture || !main) return;

    const section = document.createElement("section");
    section.id = "krim-driver-synthetic-preview";
    section.setAttribute("aria-label", "Synthetic driver preview data");
    section.style.cssText = "margin:16px 0 20px;padding:18px;border:1px solid #b9d8ea;border-radius:16px;background:#f5fbff;color:#173b58;box-shadow:0 8px 24px rgba(8,35,62,.05)";
    const top = document.createElement("div");
    top.style.cssText = "display:flex;gap:10px;align-items:center;justify-content:space-between;flex-wrap:wrap";
    const heading = document.createElement("h2");
    heading.textContent = fixture[0];
    heading.style.cssText = "margin:0;font-size:17px;color:#0b3453";
    const badge = document.createElement("span");
    badge.textContent = "SYNTHETIC · NOT LIVE DATA";
    badge.style.cssText = "display:inline-block;padding:5px 9px;border-radius:99px;background:#dceefa;color:#075c91;font-size:10px;font-weight:900;letter-spacing:.06em";
    top.append(heading, badge);
    const note = document.createElement("p");
    note.textContent = "Fictional demonstration values for visual review only. This panel is disconnected from Supabase and does not create or change any record, notification, payment, location, evidence or workflow.";
    note.style.cssText = "margin:8px 0 13px;font-size:11px;line-height:1.65;color:#45647d";
    const grid = document.createElement("div");
    grid.style.cssText = "display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,210px),1fr));gap:9px";
    fixture[1].forEach(([label, value]) => {
      const card = document.createElement("article");
      card.style.cssText = "min-width:0;padding:12px;border:1px solid #d6e6f0;border-radius:11px;background:#fff";
      const name = document.createElement("div");
      name.textContent = label;
      name.style.cssText = "font-size:10px;font-weight:850;letter-spacing:.06em;text-transform:uppercase;color:#607b91";
      const detail = document.createElement("div");
      detail.textContent = value;
      detail.style.cssText = "margin-top:5px;font-size:12px;font-weight:750;line-height:1.55;color:#173b58;overflow-wrap:anywhere";
      card.append(name, detail);
      grid.append(card);
    });
    section.append(top, note, grid);
    const hero = main.querySelector(".hero");
    if (hero && hero.parentNode === main) hero.insertAdjacentElement("afterend", section);
    else main.prepend(section);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", addFixture, { once: true });
  } else {
    addFixture();
  }
})();