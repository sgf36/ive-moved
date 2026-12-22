"""
Bring contact.html, privacy.html and terms.html onto the clarity homepage's
look: same top bar (logo tile, Privacy / Terms / Contact / Software products),
same tokens and type, a readable 44rem text column. Page text is untouched.
Idempotent (marker <!-- layout:clarity -->).

Run:  py site/_clarity_subpages.py
"""
from __future__ import annotations

import re
from pathlib import Path

SITE = Path(__file__).resolve().parent
MARK = "<!-- layout:clarity -->"
PAGES = ["contact.html", "privacy.html", "terms.html"]

STYLE = r"""<style>
  :root {
    --ground: #0c0c0e; --band: #131316; --raised: #18181c;
    --ink: #f5f2ec; --body: #dcd6cc; --muted: #aaa49b; --line: #2e2e34; --accent: #d4b27a;
    --serif: Georgia, "Iowan Old Style", Palatino, serif;
    --sans: "Segoe UI", "SF Pro Text", "Helvetica Neue", ui-sans-serif, system-ui, sans-serif;
  }
  * { box-sizing: border-box; }
  html { -webkit-text-size-adjust: 100%; }
  body {
    margin: 0; background: var(--ground); color: var(--body);
    font-family: var(--sans); font-size: 18px; line-height: 1.7; -webkit-font-smoothing: antialiased;
  }
  .wrap { width: min(1180px, calc(100% - 3rem)); margin-inline: auto; }
  a { color: var(--accent); text-underline-offset: 3px; }
  a:focus-visible { outline: 2px solid var(--accent); outline-offset: 3px; border-radius: 4px; }
  strong { font-weight: 650; color: var(--ink); }

  .topbar-band { border-bottom: 1px solid var(--line); }
  .topbar { display: flex; align-items: center; gap: .75rem 1.5rem; flex-wrap: wrap; min-height: 4.25rem; padding-block: .6rem; }
  .brand { display: flex; align-items: center; gap: .65rem; color: var(--ink); text-decoration: none; font-size: 1.2rem; }
  .brand img { width: 34px; height: 34px; border-radius: 8px; display: block; }
  .brand .wordmark { font-family: var(--serif); }
  .brand .moved { font-style: italic; }
  .topbar nav { margin-inline-start: auto; display: flex; flex-wrap: wrap; gap: .25rem .4rem; }
  .topbar nav a { color: var(--body); text-decoration: none; font-size: .95rem; padding: .45rem .65rem; border-radius: 6px; }
  .topbar nav a:hover { color: var(--ink); background: var(--raised); }
  .topbar nav a[aria-current="page"] { color: var(--ink); background: var(--raised); }

  .doc { max-width: 44rem; padding-block: clamp(2.5rem, 6vw, 4.5rem) 1rem; }
  .doc > section + section { margin-top: 3rem; }
  h1, h2 { font-family: var(--serif); font-weight: 400; color: var(--ink); letter-spacing: -0.015em; text-wrap: balance; }
  h1 { font-size: clamp(2.2rem, 5vw, 3rem); line-height: 1.12; margin: 0 0 .5rem; }
  h2 { font-size: clamp(1.35rem, 3vw, 1.7rem); line-height: 1.25; margin: 2.6rem 0 .8rem; }
  p { margin: 0 0 1rem; }
  ul { margin: 0 0 1rem; padding-inline-start: 1.3rem; }
  li { margin-bottom: .5rem; }
  li::marker { color: var(--accent); }
  .updated { color: var(--muted); font-size: .95rem; margin: 0 0 2rem; }
  .doc-head { border-bottom: 1px solid var(--line); margin-bottom: 2rem; }
  .lede { font-size: clamp(1.12rem, 1.8vw, 1.28rem); color: var(--ink); line-height: 1.6; }
  .email { font-size: 1.25rem; }
  .notice { border-inline-start: 3px solid var(--accent); background: var(--band); border-radius: 0 10px 10px 0; padding: 1.1rem 1.35rem; margin-top: 1.5rem; }
  .notice p:last-child { margin-bottom: 0; }
  dl.facts { margin: 0; display: grid; gap: .6rem 1.5rem; grid-template-columns: 1fr; }
  @media (min-width: 40rem) { dl.facts { grid-template-columns: 11rem 1fr; } }
  dl.facts dt { color: var(--muted); font-size: .95rem; }
  dl.facts dd { margin: 0 0 .4rem; }

  footer.site-foot {
    border-top: 1px solid var(--line); margin-top: 4rem; padding-block: 2rem 3rem;
    display: flex; flex-wrap: wrap; gap: .6rem 1.5rem; color: var(--muted); font-size: .95rem;
  }
  @media (max-width: 620px) {
    body { font-size: 17px; }
    .wrap { width: calc(100% - 2rem); }
    .topbar nav { margin-inline: -.65rem 0; width: 100%; }
  }
</style>"""


def topbar(current: str) -> str:
    links = [("/privacy.html", "Privacy"), ("/terms.html", "Terms"), ("/contact.html", "Contact")]
    nav = "\n      ".join(
        f'<a href="{href}"{" aria-current=\"page\"" if href == "/" + current else ""}>{label}</a>'
        for href, label in links)
    return f"""{MARK}
<div class="topbar-band"><div class="wrap topbar">
    <a class="brand" href="/">
      <img src="/mark-tile-1024.png" width="34" height="34" alt="">
      <span class="wordmark">I've <span class="moved">Moved</span></span>
    </a>
    <nav>
      {nav}
      <a href="https://software.spencerfields.com">Software products</a>
    </nav>
</div></div>
<div class="wrap doc">"""


def transform(name: str, html: str) -> str:
    html, n = re.subn(r"<style>.*?</style>", lambda _m: STYLE, html, count=1, flags=re.S)
    assert n == 1, f"{name}: style"
    if name == "contact.html":
        pat = r'<div class="wrap">\s*<div class="topbar">.*?</nav>\s*</div>'
        repl = topbar(name)
    else:
        pat = r'<div class="wrap">\s*<header>\s*<a class="home" href="/">[^<]*</a>'
        repl = topbar(name) + '\n  <header class="doc-head">'
    html, n = re.subn(pat, lambda _m: repl, html, count=1, flags=re.S)
    assert n == 1, f"{name}: top"
    html, n = re.subn(r"<footer>", '<footer class="site-foot">', html, count=1)
    assert n == 1, f"{name}: footer"
    return html


def main() -> int:
    for name in PAGES:
        page = SITE / name
        html = page.read_text(encoding="utf-8")
        if MARK in html:
            continue
        page.write_text(transform(name, html), encoding="utf-8", newline="\n")
        print("updated", name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
