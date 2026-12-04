#!/usr/bin/env python3
"""Read-only recursive driver HTML/JS Supabase dependency audit."""
from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlparse
import re, json

ROOT=Path(__file__).resolve().parents[2]
DRIVER_PATH=re.compile(r"(^|/)(driver|drivers)(/|[-_.])|(^|/)app/driver/",re.I)
HTML_FILES=sorted(p for p in ROOT.rglob("*.html") if ".git" not in p.parts and DRIVER_PATH.search(p.relative_to(ROOT).as_posix()))
PROJECT_RE=re.compile(r"https://([a-z0-9-]+)\.supabase\.co",re.I)
CLIENT_RE=re.compile(r"createClient\s*\(|supabase\.co|SUPABASE_URL|SUPABASE_PUBLISHABLE_KEY|KRIM_SUPABASE",re.I)
IMPORT_RE=re.compile(r"(?:\bimport\s+(?:[^;]*?\s+from\s+)?|\bexport\s+[^;]*?\s+from\s+|\bimport\s*\()(['\"])([^'\"]+)\1|\bimportScripts\s*\(\s*(['\"])([^'\"]+)\3",re.I)
SW_RE=re.compile(r"serviceWorker\.register\s*\(\s*(['\"])([^'\"]+)\1",re.I)

class HTMLScripts(HTMLParser):
    def __init__(self):
        super().__init__(); self.srcs=[]; self.inline=[]; self._in_script=False; self._current=[]
    def handle_starttag(self,tag,attrs):
        if tag.lower()=="script":
            self._in_script=True; self._current=[]
            attrs=dict(attrs)
            if attrs.get("src"): self.srcs.append(attrs["src"])
    def handle_data(self,data):
        if self._in_script: self._current.append(data)
    def handle_endtag(self,tag):
        if tag.lower()=="script" and self._in_script:
            if self._current: self.inline.append("\n".join(self._current))
            self._in_script=False; self._current=[]

def resolve_local(base,ref):
    if ref.startswith(("https://","http://","//","data:","blob:")): return None
    clean=ref.split("?",1)[0].split("#",1)[0]
    if clean.startswith("/"):
        candidates=[ROOT/clean.lstrip("/")]
        if clean.startswith("/logistics-saas/"): candidates.append(ROOT/clean[len("/logistics-saas/"):])
    else: candidates=[base/clean]
    for c in candidates:
        try:
            p=c.resolve().relative_to(ROOT.resolve())
            if (ROOT/p).is_file(): return p
        except Exception: pass
    return None

def external_host(ref):
    if ref.startswith("//"): return urlparse("https:"+ref).netloc
    if ref.startswith(("https://","http://")): return urlparse(ref).netloc
    return None

rows=[]
for html in HTML_FILES:
    parser=HTMLScripts()
    source=html.read_text(encoding="utf-8",errors="replace")
    try: parser.feed(source)
    except Exception: pass
    queue=[]; external=[]; unresolved=[]; inline_hits=[]
    for src in parser.srcs:
        p=resolve_local(html.parent,src)
        if p: queue.append(p.as_posix())
        elif external_host(src): external.append({"url":src,"host":external_host(src)})
        else: unresolved.append({"from":html.relative_to(ROOT).as_posix(),"ref":src})
    for i,inline in enumerate(parser.inline):
        refs=set(PROJECT_RE.findall(inline))
        if CLIENT_RE.search(inline): inline_hits.append({"index":i,"project_refs":sorted(refs),"client_marker":True})
        for ref in SW_RE.findall(inline):
            sw=resolve_local(html.parent,ref[1])
            if sw: queue.append(sw.as_posix())
            elif external_host(ref[1]): external.append({"url":ref[1],"host":external_host(ref[1])})
            else: unresolved.append({"from":html.relative_to(ROOT).as_posix(),"ref":ref[1]})
    visited=set(); js_hits=[]; project_refs=set(PROJECT_RE.findall(source)); production_only=[]
    while queue:
        rel=queue.pop()
        if rel in visited: continue
        visited.add(rel)
        p=ROOT/rel
        if not p.is_file(): continue
        text=p.read_text(encoding="utf-8",errors="replace")
        refs=set(PROJECT_RE.findall(text)); project_refs.update(refs)
        client=bool(CLIENT_RE.search(text))
        if refs or client: js_hits.append({"file":rel,"project_refs":sorted(refs),"client_marker":client})
        if "ebltviniygljwwseplph" in refs and "qrpcivhdxobiaofppbkl" not in refs: production_only.append(rel)
        for match in IMPORT_RE.finditer(text):
            ref=match.group(2) or match.group(4)
            target=resolve_local(p.parent,ref)
            if target: queue.append(target.as_posix())
            elif external_host(ref): external.append({"url":ref,"host":external_host(ref)})
            elif not ref.startswith(("node:","\0")): unresolved.append({"from":rel,"ref":ref})
        for match in SW_RE.finditer(text):
            ref=match.group(2); target=resolve_local(p.parent,ref)
            if target: queue.append(target.as_posix())
            elif external_host(ref): external.append({"url":ref,"host":external_host(ref)})
            else: unresolved.append({"from":rel,"ref":ref})
    rows.append({
      "html":html.relative_to(ROOT).as_posix(),
      "script_src_count":len(parser.srcs),
      "inline_script_blocks":len(parser.inline),
      "local_js_dependency_files_scanned":len(visited),
      "project_refs":sorted(project_refs),
      "client_dependency_files":js_hits,
      "inline_client_markers":inline_hits,
      "production_only_client_files":production_only,
      "external_script_dependencies":external,
      "unresolved_local_dependencies":unresolved
    })

summary={
 "html_pages_scanned":len(rows),
 "pages_with_supabase_project_refs":sum(bool(r["project_refs"]) for r in rows),
 "pages_with_client_dependency_markers":sum(bool(r["client_dependency_files"] or r["inline_client_markers"]) for r in rows),
 "production_only_client_file_occurrences":sum(len(r["production_only_client_files"]) for r in rows),
 "staging_project_ref_pages":sum("qrpcivhdxobiaofppbkl" in r["project_refs"] for r in rows),
 "local_js_dependency_files_scanned":sum(r["local_js_dependency_files_scanned"] for r in rows),
 "external_dependency_occurrences":sum(len(r["external_script_dependencies"]) for r in rows),
 "unresolved_local_dependency_occurrences":sum(len(r["unresolved_local_dependencies"]) for r in rows)
}
print(json.dumps({"summary":summary,"pages":rows},indent=2))
