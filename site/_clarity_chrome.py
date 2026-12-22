"""
Translate the homepage chrome that was still English on locale pages
(nav, footer, section headings, store-status labels, language offer), using
_clarity_strings.json. Only exact English strings are replaced, so a page
that already had its own translation keeps it. Idempotent.

Run:  py site/_clarity_chrome.py
"""
from __future__ import annotations

import json
import re
from pathlib import Path

SITE = Path(__file__).resolve().parent
STRINGS = json.loads((SITE / "_clarity_strings.json").read_text(encoding="utf-8"))
COOKIE = json.loads((SITE / "_clarity_cookie_strings.json").read_text(encoding="utf-8"))
EN_PUB = "I&#x27;ve Moved, published by Spencer Fields, a sole trader established in the United Kingdom"


def esc(s: str) -> str:
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def apply(html: str, t: dict) -> str:
    def text(english: str, key: str) -> None:
        nonlocal html
        if key in t:
            html = html.replace(f">{english}<", f">{esc(t[key])}<")

    text("Privacy", "p")
    text("Terms", "t")
    text("Contact", "c")
    text("Software products", "sw")
    text("Get the app", "g")
    text("Inside the app", "i")
    text("Checking store listings…", "ck")
    text("Stay on this page", "st")
    if "pub" in t:
        html = html.replace(f"<span>{EN_PUB}</span>", f"<span>{esc(t['pub'])}</span>")
    if "a" in t:
        html = html.replace("<span>Also:", f"<span>{esc(t['a'])}")
    for attr, key in [("listed", "l"), ("coming", "cs"), ("not-listed", "n"),
                      ("version", "v"), ("error", "e")]:
        if key in t:
            html = re.sub(rf'data-label-{attr}="[^"]*"', f'data-label-{attr}="{esc(t[key])}"', html, count=1) \
                if re.search(rf'data-label-{attr}="(Listed|Coming soon|Not listed yet|Version {{version}}|Could not check right now)"', html) else html
    if "vi" in t:
        html = html.replace('data-tmpl="View in {language}"', f'data-tmpl="{esc(t["vi"])}"')
    if "o" in t:
        before, _, after = t["o"].partition("{lang}")
        html = html.replace(
            "<span>This page is also available in <strong data-lang-name></strong>.</span>",
            f"<span>{esc(before)}<strong data-lang-name></strong>{esc(after)}</span>")
    if "plat" in t:
        plat = esc(t["plat"])
        html = re.sub(r'<p class="eyebrow">.*?</p>', f'<p class="eyebrow">{plat}</p>', html, count=1, flags=re.S)
        html = re.sub(r'(<h2 id="get-heading">[^<]*</h2>)<p>[^<]*</p>', lambda m: m.group(1) + f"<p>{plat}</p>", html, count=1, flags=re.S)
    if "s" in t:
        html = re.sub(r'(<h2 id="shots-heading">[^<]*</h2>)(?!\s*<p>)\s*',
                      lambda m: m.group(1) + f"\n      <p>{esc(t['s'])}</p>\n    ", html, count=1, flags=re.S)
    return html


def cookie_attrs(html: str, c: dict) -> str:
    attrs = (f' data-cookie-text="{esc(c["t"])}" data-cookie-policy="{esc(c["p"])}"'
             f' data-cookie-accept="{esc(c["a"])}" data-cookie-decline="{esc(c["d"])}"'
             f' data-cookie-label="{esc(c["l"])}"')
    return re.sub(r'<script src="([^"]*analytics\.js(?:\?v=\d+)?)"[^>]*></script>',
                  lambda m: f'<script src="{m.group(1)}"{attrs} defer></script>', html, count=1)


def main() -> int:
    for loc, t in STRINGS.items():
        if loc.startswith("_"):
            continue
        page = SITE / "index.html" if loc == "en" else SITE / loc / "index.html"
        html = page.read_text(encoding="utf-8")
        out = apply(html, t)
        if loc in COOKIE:
            out = cookie_attrs(out, COOKIE[loc])
        if out != html:
            page.write_text(out, encoding="utf-8", newline="\n")
            print("updated", loc)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
