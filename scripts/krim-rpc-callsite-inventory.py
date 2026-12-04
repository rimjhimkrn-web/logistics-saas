#!/usr/bin/env python3
"""Inventory literal Supabase RPC and Edge Function invocation names without source excerpts."""
import json
import re
from collections import Counter
from pathlib import Path

EXTENSIONS={".ts",".tsx",".js",".jsx",".mjs",".cjs",".html"}
EXCLUDED={".git","node_modules","vendor","dist","build",".next","coverage"}
RPC=re.compile(r"\.rpc\s*\(\s*(?P<quote>['\"\x60])(?P<name>[^'\"\x60]+)(?P=quote)",re.I)
INVOKE=re.compile(r"\.functions\s*\.invoke\s*\(\s*(?P<quote>['\"\x60])(?P<name>[^'\"\x60]+)(?P=quote)",re.I)
RPC_ANY=re.compile(r"\.rpc\s*\(",re.I)
INVOKE_ANY=re.compile(r"\.functions\s*\.invoke\s*\(",re.I)

records=[]
dynamic=[]
scanned=0
for path in Path(".").rglob("*"):
    if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
        continue
    if any(part in EXCLUDED for part in path.parts):
        continue
    try:
        content=path.read_text(encoding="utf-8",errors="ignore")
    except OSError:
        continue
    scanned+=1
    for line_no,line in enumerate(content.splitlines(),1):
        for kind,regex,any_regex in (("rpc",RPC,RPC_ANY),("edge_function",INVOKE,INVOKE_ANY)):
            matches=list(regex.finditer(line))
            if matches:
                for match in matches:
                    records.append({"kind":kind,"name":match.group("name").strip(),"path":path.as_posix(),"line":line_no})
            elif any_regex.search(line):
                dynamic.append({"kind":kind,"path":path.as_posix(),"line":line_no})

records.sort(key=lambda x:(x["kind"],x["name"].lower(),x["path"],x["line"]))
dynamic.sort(key=lambda x:(x["kind"],x["path"],x["line"]))
summary={
    "scanner":"KRIM literal RPC and Edge Function call-site inventory",
    "scope":"checked-out repository source files",
    "source_files_scanned":scanned,
    "literal_call_sites":len(records),
    "unique_rpc_names":len({x["name"] for x in records if x["kind"]=="rpc"}),
    "unique_edge_function_names":len({x["name"] for x in records if x["kind"]=="edge_function"}),
    "dynamic_or_nonliteral_call_sites":len(dynamic),
    "call_sites":records,
    "dynamic_or_nonliteral_sites":dynamic,
    "limitations":[
        "A literal call-site match does not prove runtime reachability, user role, deployed function existence, or authorization correctness.",
        "Dynamic names, generated code, external repositories, remote configuration and deployed bundles absent from this checkout may be missed.",
        "The inventory intentionally records names, paths and line numbers only; it omits source excerpts and secret values."
    ]
}
Path("krim-rpc-callsite-inventory.json").write_text(json.dumps(summary,indent=2)+"\n")
lines=[
    "# KRIM Literal RPC and Edge Function Call-Site Inventory","",
    f"- Source files scanned: **{scanned}**",
    f"- Literal call sites: **{len(records)}**",
    f"- Unique RPC names: **{summary['unique_rpc_names']}**",
    f"- Unique Edge Function names: **{summary['unique_edge_function_names']}**",
    f"- Dynamic/nonliteral call sites: **{len(dynamic)}**",
    "- Read-only inventory; no database or application changes.",
    "- Literal matches are leads, not proof of runtime reachability or authorization correctness.",""
]
for kind,title in (("rpc","RPC call sites"),("edge_function","Edge Function invocation sites")):
    lines += [f"## {title}","","| Name | File | Line |","|---|---|---:|"]
    lines += [f"| `{x['name']}` | `{x['path']}` | {x['line']} |" for x in records if x["kind"]==kind]
    lines.append("")
lines += ["## Dynamic/nonliteral sites","","| Kind | File | Line |","|---|---|---:|"]
lines += [f"| {x['kind']} | `{x['path']}` | {x['line']} |" for x in dynamic]
lines += ["","## Limitations","",*["- "+x for x in summary["limitations"]]]
Path("krim-rpc-callsite-inventory.md").write_text("\n".join(lines)+"\n")
print(f"Scanned {scanned} files; {len(records)} literal calls; {len(dynamic)} dynamic/nonliteral sites.")
