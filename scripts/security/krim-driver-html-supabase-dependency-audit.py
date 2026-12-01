#!/usr/bin/env python3
"""Read-only static audit of driver HTML entrypoints and loaded JS for Supabase targets."""
from pathlib import Path
from html.parser import HTMLParser
import re, json

ROOT = Path(__file__).resolve().parents[2]
DRIVER_PATH = re.compile(r"(^|/)(driver|drivers)(/|[-_.])|(^|/)app/driver/", re.I)
HTML_FILES = [p for p in ROOT.rglob("*.html") if ".git" not in p.parts and DRIVER_PATH.search(p.relative_to(ROOT).as_posix())]
PROJECT_RE = re.compile(r"https://([a-z0-9-]+)\.supabase\.co", re.I)
CREATE_RE = re.compile(r"createClient\s*\(|supabase\.co|SUPABASE_URL|SUPABASE_PUBLISHABLE_KEY", re.I)

class Scripts(HTMLParser):
    def __init__(self):
        super().__init__()
        self.srcs=[]
    def handle_starttag(self, tag, attrs):
        if tag.lower()=="script":
            src=dict(attrs).get("src")
            if src: self.srcs.append(src)

def resolve_script(html_path, src):
    if src.startswith(("https://","http://","//","data:")): return None
    clean=src.split("?",1)[0].split("#",1)[0]
    if clean.startswith("/"): candidate=ROOT/clean.lstrip("/")
    else: candidate=html_path.parent/clean
    try: return candidate.resolve().relative_to(ROOT.resolve())
    except Exception: return None

rows=[]
for html in sorted(HTML_FILES):
    parser=Scripts()
    try: parser.feed(html.read_text(encoding="utf-8", errors="replace"))
    except Exception: pass
    loaded=[]
    for src in parser.srcs:
        p=resolve_script(html,src)
        if p and (ROOT/p).is_file(): loaded.append((src,p))
    js_hits=[]
    direct_urls=set(PROJECT_RE.findall(html.read_text(encoding="utf-8",errors="replace")))
    for src,p in loaded:
        text=(ROOT/p).read_text(encoding="utf-8",errors="replace")
        refs=set(PROJECT_RE.findall(text))
        if refs or CREATE_RE.search(text):
            js_hits.append({"script":p.as_posix(),"project_refs":sorted(refs),"supabase_client_markers":bool(CREATE_RE.search(text))})
        direct_urls.update(refs)
    rows.append({"html":html.relative_to(ROOT).as_posix(),"script_count":len(parser.srcs),"resolved_local_scripts":len(loaded),"direct_project_refs":sorted(direct_urls),"loaded_client_scripts":js_hits})

summary={
 "html_pages_scanned":len(rows),
 "pages_with_supabase_project_refs":sum(bool(r["direct_project_refs"]) for r in rows),
 "pages_loading_scripts_with_supabase_markers":sum(bool(r["loaded_client_scripts"]) for r in rows),
 "production_project_ref_occurrences":sum("ebltviniygljwwseplph" in r["direct_project_refs"] for r in rows),
 "staging_project_ref_occurrences":sum("qrpcivhdxobiaofppbkl" in r["direct_project_refs"] for r in rows),
 "unresolved_or_external_script_srcs":sum(r["script_count"]-r["resolved_local_scripts"] for r in rows)
}
print(json.dumps({"summary":summary,"pages":rows},indent=2))
