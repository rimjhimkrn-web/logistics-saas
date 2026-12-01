#!/usr/bin/env python3
"""Read-only source inventory for legacy KRIM shipment/dispatch dependencies.
Emits only relative path, line number and matched token; never source excerpts.
"""
from pathlib import Path
import json, re, sys

ROOT = Path(__file__).resolve().parents[1]
EXTS = {".html", ".js", ".mjs", ".cjs", ".ts", ".tsx", ".jsx", ".sql", ".json", ".yml", ".yaml"}
SKIP = {".git", "node_modules", "dist", "build", ".next", "coverage"}
TOKENS = [
    "shipment_dispatches", "shipment_requests", "dispatch_status", "delivered_at",
    "sync_shipment_status_from_dispatch", "sync_shipment_delivery_time",
    "validate_shipment_status_transition", "accept_partner_shipment",
    "accept_shipment_quote", "krim_dispatch_shipment",
    "krim_internal_dispatch_assigned_shipment", "krim_assign_driver_to_partner_shipment",
    "krim_list_dispatchable_drivers", "krim_record_operational_milestone",
    "krim_driver_record_trip_event", "krim_authorize_leg_dispatch",
    "krim_admin_review_delivery_pod", "krim_driver_submit_delivery_pod",
    "krim_shipment_partner_assignments", "krim_shipment_leg_dispatch_authorizations",
    "krim_pod_records", "krim_events", "krim_get_shipment_tracking",
    "createShipmentRequest", "KRIM_API.insert", "KRIM_API.update", "KRIM_API.upsert",
    "KRIM_API.remove", "KRIM_PLATFORM.api", "krim_create_global_shipment_idempotent",
    "krim_create_global_shipment_from_places", "core/js/site.js", "core/js/portal.js",
    "window.KRIM.api.createShipmentRequest", "KRIM.api.createShipmentRequest",
    "renderCreateRequest"
]
PATTERNS = [(t, re.compile(re.escape(t), re.I)) for t in TOKENS]
hits = []
scanned = 0
for path in ROOT.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in EXTS:
        continue
    if any(part in SKIP for part in path.parts):
        continue
    try:
        text = path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        continue
    scanned += 1
    for lineno, line in enumerate(text.splitlines(), 1):
        for token, pattern in PATTERNS:
            if pattern.search(line):
                hits.append({"path": path.relative_to(ROOT).as_posix(), "line": lineno, "token": token})
result = {
    "scanner": "KRIM legacy shipment/dispatch source dependency inventory",
    "source_files_scanned": scanned,
    "matched_lines": len(hits),
    "unique_paths": len({h["path"] for h in hits}),
    "tokens": TOKENS,
    "matches": sorted(hits, key=lambda h: (h["path"], h["line"], h["token"])),
    "limitations": [
        "Static literal scan only; dynamically assembled names, remote clients, generated bundles and external systems may be missed.",
        "A match indicates a source dependency candidate, not proof of a live runtime caller.",
        "No source line contents, credentials, row data or environment values are emitted."
    ]
}
out = ROOT / "krim-legacy-shipment-dependency-inventory.json"
out.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
md = [
    "# KRIM Legacy Shipment/Dispatch Source Dependency Inventory",
    "",
    f"- Source files scanned: {scanned}",
    f"- Matched lines: {len(hits)}",
    f"- Unique paths: {result['unique_paths']}",
    "",
    "| Path | Line | Matched token |",
    "|---|---:|---|"
]
md += [f"| `{h['path']}` | {h['line']} | `{h['token']}` |" for h in result["matches"]]
md += ["", "## Limitations", *[f"- {x}" for x in result["limitations"]], ""]
(ROOT / "krim-legacy-shipment-dependency-inventory.md").write_text("\n".join(md), encoding="utf-8")
print(f"Scanned {scanned} files; {len(hits)} matched lines across {result['unique_paths']} paths.")
