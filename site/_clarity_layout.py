"""
Clarity redesign of the I've Moved homepage, applied to every locale page.

Why: the IO-style layout (22 Dec) buried what the product does in grey text at
the foot of the page, showed screenshots as unreadable thumbnails with captions
painted over them, and left a floating language pill plus a large dead band
above the hero. This rebuild reorders the page into the order a visitor needs:
what it is -> what it does -> how it works (numbered, large screenshots,
captions beside the image, never on it) -> price/privacy/AI facts -> where to
get it. It uses ONLY strings already present in each locale page, so no
language falls back to English and no translation run is needed.

Idempotent: a page already carrying the clarity marker is skipped.
Run:  py site/_clarity_layout.py          (all pages)
      py site/_clarity_layout.py --check  (report only)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

SITE = Path(__file__).resolve().parent
MARK = "<!-- layout:clarity -->"

STYLE = r"""<style>
  :root {
    --ground:  #0c0c0e;
    --band:    #131316;
    --raised:  #18181c;
    --ink:     #f5f2ec;
    --body:    #dcd6cc;
    --muted:   #aaa49b;
    --line:    #2e2e34;
    --accent:  #d4b27a;
    --accent-ink: #1a140c;
    --max:     1180px;
    --text:    40rem;
    --serif:   Georgia, "Iowan Old Style", Palatino, serif;
    --sans:    "Segoe UI", "SF Pro Text", "Helvetica Neue", ui-sans-serif, system-ui, sans-serif;
  }
  * { box-sizing: border-box; }
  html { -webkit-text-size-adjust: 100%; scroll-behavior: smooth; }
  @media (prefers-reduced-motion: reduce) { html { scroll-behavior: auto; } }
  body {
    margin: 0; background: var(--ground); color: var(--body);
    font-family: var(--sans); font-size: 18px; line-height: 1.65;
    -webkit-font-smoothing: antialiased;
  }
  body.font-cjk { font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", var(--sans); }
  body.font-ja { font-family: "Yu Gothic", "Hiragino Sans", "Noto Sans CJK JP", var(--sans); }
  body.font-ko { font-family: "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", var(--sans); }
  body.font-indic { font-family: "Nirmala UI", "Noto Sans Devanagari", var(--sans); }
  body.font-thai { font-family: "Leelawadee UI", "Noto Sans Thai", var(--sans); }
  body.font-arabic { font-family: "Noto Sans Arabic", "Segoe UI", "Tahoma", sans-serif; }
  body.font-hebrew { font-family: "Noto Sans Hebrew", "Segoe UI", "Tahoma", sans-serif; }

  .wrap { width: min(var(--max), calc(100% - 3rem)); margin-inline: auto; }
  a { color: var(--accent); text-underline-offset: 3px; }
  a:focus-visible, summary:focus-visible, button:focus-visible {
    outline: 2px solid var(--accent); outline-offset: 3px; border-radius: 4px;
  }
  strong { font-weight: 650; color: var(--ink); }
  h1, h2, h3 {
    font-family: var(--serif); font-weight: 400; color: var(--ink);
    letter-spacing: -0.015em; line-height: 1.15; text-wrap: balance; margin: 0;
  }
  h1 { font-size: clamp(2.6rem, 6vw, 4.2rem); }
  h1 .moved { font-style: italic; }
  h2 { font-size: clamp(1.75rem, 3.4vw, 2.4rem); }
  h3 { font-size: clamp(1.3rem, 2.2vw, 1.6rem); }
  .skip {
    position: absolute; inset-inline-start: 1rem; top: -3rem; z-index: 50;
    background: var(--ink); color: var(--ground); padding: .5rem .9rem; border-radius: 6px;
  }
  .skip:focus { top: 1rem; }

  /* Top bar: brand, links and language all on one line */
  .topbar-band { border-bottom: 1px solid var(--line); background: var(--ground); }
  .topbar {
    display: flex; align-items: center; gap: .75rem 1.5rem; flex-wrap: wrap;
    min-height: 4.25rem; padding-block: .6rem;
  }
  .brand {
    display: flex; align-items: center; gap: .65rem;
    color: var(--ink); text-decoration: none; font-size: 1.2rem;
  }
  .brand img.brand-mark { width: 34px; height: 34px; border-radius: 8px; display: block; }
  .brand .wordmark { font-family: var(--serif); }
  .brand .moved { font-style: italic; }
  .topbar nav {
    margin-inline-start: auto; display: flex; flex-wrap: wrap; align-items: center; gap: .25rem .4rem;
  }
  .topbar nav a {
    color: var(--body); text-decoration: none; font-size: .95rem;
    padding: .45rem .65rem; border-radius: 6px;
  }
  .topbar nav a:hover { color: var(--ink); background: var(--raised); }

  .i18n-picker { position: relative; font-size: .95rem; }
  .i18n-picker summary {
    list-style: none; cursor: pointer; color: var(--body);
    border: 1px solid var(--line); border-radius: 6px; padding: .4rem .7rem;
    display: inline-flex; align-items: center; gap: .45rem; user-select: none; min-height: 2.4rem;
  }
  .i18n-picker summary::-webkit-details-marker { display: none; }
  .i18n-picker summary::after { content: "\25BE"; font-size: .8em; color: var(--muted); }
  .i18n-picker summary:hover, .i18n-picker[open] summary { color: var(--ink); border-color: var(--accent); }
  .i18n-picker ul {
    position: absolute; inset-inline-end: 0; z-index: 30; margin: .4rem 0 0; padding: .4rem;
    list-style: none; background: var(--raised); border: 1px solid var(--line);
    border-radius: 10px; max-height: min(70vh, 24rem); overflow: auto; min-width: 13rem;
    box-shadow: 0 18px 44px rgba(0,0,0,.5);
  }
  .i18n-picker a, .i18n-current {
    display: block; padding: .4rem .6rem; color: var(--body); text-decoration: none; border-radius: 6px;
  }
  .i18n-picker a:hover { color: var(--ink); background: #222228; }
  .i18n-current { color: var(--accent); font-weight: 600; }

  .lang-offer {
    display: flex; flex-wrap: wrap; gap: .75rem 1.25rem; align-items: center;
    background: var(--raised); border: 1px solid var(--line); border-radius: 10px;
    padding: .85rem 1.1rem; margin-top: 1.25rem; font-size: .98rem;
  }
  .lang-offer[hidden] { display: none !important; }
  .lang-offer button, .lang-offer a.btn {
    font: 600 .95rem var(--sans); padding: .55rem 1rem; border-radius: 999px; cursor: pointer;
  }
  .lang-offer button { background: transparent; color: var(--ink); border: 1px solid var(--line); }
  .lang-offer a.btn { background: var(--ink); color: var(--ground); text-decoration: none; }

  /* Buttons */
  .button, .button-ghost {
    display: inline-flex; align-items: center; justify-content: center; gap: .5rem;
    min-height: 3rem; padding: .75rem 1.35rem; border-radius: 999px; text-decoration: none;
    font: 650 1rem var(--sans); line-height: 1.2;
  }
  .button { background: var(--accent); color: var(--accent-ink); border: 1px solid var(--accent); }
  .button:hover { background: #e2c38e; }
  .button-ghost { color: var(--ink); border: 1px solid #4a4a52; }
  .button-ghost:hover { border-color: var(--accent); color: var(--accent); }

  /* Hero */
  .hero {
    display: grid; grid-template-columns: minmax(0, 5fr) minmax(0, 7fr);
    gap: clamp(2rem, 4.5vw, 4rem); align-items: center;
    padding-block: clamp(2.5rem, 6vw, 5rem) clamp(2.5rem, 5vw, 4rem);
  }
  .eyebrow {
    display: inline-block; margin: 0 0 1.1rem; padding: .3rem .75rem;
    border: 1px solid var(--line); border-radius: 999px;
    font-size: .9rem; color: var(--body); background: var(--raised);
  }
  .hero .lede {
    margin: 1.1rem 0 0; font-size: clamp(1.2rem, 2.1vw, 1.45rem); line-height: 1.45;
    color: var(--ink); max-width: 30rem;
  }
  .hero-actions { display: flex; flex-wrap: wrap; gap: .75rem; margin-top: 2rem; }
  .frame {
    display: block; margin: 0; background: #000; border: 1px solid var(--line);
    border-radius: 12px; overflow: hidden; box-shadow: 0 30px 70px rgba(0,0,0,.55);
  }
  .frame img { display: block; width: 100%; height: auto; }
  a.frame:hover { border-color: #4a4a52; }

  /* Sections */
  .section { padding-block: clamp(3.5rem, 8vw, 6rem); border-top: 1px solid var(--line); }
  .section-head { max-width: var(--text); margin-bottom: clamp(2rem, 4vw, 3rem); }
  .section-head p { margin: .8rem 0 0; color: var(--body); font-size: 1.1rem; }

  /* What it does */
  .intro {
    max-width: 46rem; margin: 0; font-size: clamp(1.15rem, 1.9vw, 1.35rem); line-height: 1.6;
    color: var(--ink); padding-inline-start: 1.4rem; border-inline-start: 3px solid var(--accent);
  }

  /* How it works: numbered steps, caption beside the picture */
  .steps { list-style: none; margin: 0; padding: 0; display: grid; gap: clamp(3.5rem, 8vw, 6rem); counter-reset: step; }
  .step { counter-increment: step; display: grid; gap: 1.5rem; }
  .step-text {
    display: grid; grid-template-columns: auto minmax(0, 1fr); column-gap: 1.1rem; align-items: baseline;
    max-width: 48rem;
  }
  .step-text::before {
    content: counter(step); grid-row: span 2; align-self: start; display: grid; place-items: center;
    width: 2.6rem; height: 2.6rem; border-radius: 50%;
    background: var(--accent); color: var(--accent-ink); font: 700 1.15rem var(--sans);
  }
  .step-text p { margin: .45rem 0 0; font-size: 1.12rem; color: var(--body); }

  /* Facts */
  .facts { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1.25rem; }
  .fact {
    background: var(--band); border: 1px solid var(--line); border-radius: 12px;
    padding: clamp(1.4rem, 3vw, 2rem); margin: 0; font-size: 1.05rem;
  }
  .fact.key { border-color: #5a4a2e; background: linear-gradient(180deg, #1a1712, var(--band)); color: var(--ink); }

  .features { list-style: none; margin: 0; padding: 0; display: grid; gap: .8rem; }
  .features li { position: relative; padding-inline-start: 1.9rem; }
  .features li::before {
    content: "\2713"; position: absolute; inset-inline-start: 0; top: .05em;
    color: var(--accent); font-weight: 700;
  }
  /* Stores */
  .store-grid {
    display: grid; gap: 1rem; grid-template-columns: repeat(4, minmax(0, 1fr));
    list-style: none; margin: 0; padding: 0;
  }
  .store-card {
    background: var(--band); border: 1px solid var(--line); border-radius: 12px;
    padding: 1.25rem; display: flex; flex-direction: column; gap: .35rem;
  }
  .store-card.is-listed { border-color: #4a4a52; }
  .store-name { margin: 0; font-size: 1.05rem; color: var(--ink); font-weight: 650; }
  .store-meta { margin: 0 0 .75rem; font-size: .95rem; color: var(--muted); min-height: 1.5em; }
  .store-card.is-listed .store-meta { color: #9fd3a8; }
  .store-badge {
    display: flex; align-items: center; justify-content: center; margin-top: auto;
    height: 3.25rem; border-radius: 8px; padding: .45rem; background: #000; border: 1px solid var(--line);
  }
  a.store-badge:hover { border-color: var(--accent); }
  .store-badge img { display: block; max-width: 100%; height: 100%; object-fit: contain; }
  .store-card.is-unlisted { background: transparent; border-style: dashed; }
  .store-badge.is-disabled { pointer-events: none; opacity: .35; filter: grayscale(1); }

  footer.site-foot {
    border-top: 1px solid var(--line); padding-block: 2rem 3rem;
    display: flex; flex-wrap: wrap; gap: .6rem 1.5rem; color: var(--muted); font-size: .95rem;
  }
  footer.site-foot > span:first-child { flex-basis: 100%; color: var(--body); }

  @media (max-width: 960px) {
    .hero { grid-template-columns: 1fr; }
    .hero .lede { max-width: none; }
    .store-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  }
  @media (max-width: 620px) {
    body { font-size: 17px; }
    .wrap { width: calc(100% - 2rem); }
    .topbar nav { margin-inline-start: 0; width: 100%; order: 3; margin-inline: -.65rem; }
    .i18n-picker { margin-inline-start: auto; }
    .facts { grid-template-columns: 1fr; }
    .store-grid { grid-template-columns: 1fr; }
    .hero-actions .button, .hero-actions .button-ghost { flex: 1 1 100%; }
  }
</style>"""


def one(pattern: str, text: str, name: str, flags=re.S) -> re.Match:
    found = list(re.finditer(pattern, text, flags))
    if len(found) != 1:
        raise ValueError(f"{name}: expected 1 match, got {len(found)}")
    return found[0]


def transform(html: str) -> str:
    style = one(r"<style>.*?</style>", html, "style")
    html = html[: style.start()] + STYLE + html[style.end():]

    picker = one(r"<!-- i18n:begin -->.*?<!-- i18n:end -->", html, "picker").group(0)
    topbar = one(r'<div class="topbar">.*?</nav>\s*</div>', html, "topbar")
    nav = one(r"<nav>.*?</nav>", topbar.group(0), "nav").group(0)
    brand = one(r'<a class="brand".*?</a>\s*(?=<nav>)', topbar.group(0), "brand").group(0).strip()

    hero = one(r'<header class="hero">.*?</header>', html, "hero").group(0)
    eyebrow = one(r'<p class="eyebrow">(.*?)</p>', hero, "eyebrow").group(1)
    h1 = one(r"<h1>.*?</h1>", hero, "h1").group(0)
    lede = one(r'<p class="lede">(.*?)</p>', hero, "lede").group(1)
    get_label = one(r'<a class="button" href="#get">(.*?)</a>', hero, "cta").group(1)
    shots_label = one(r'<a class="button-ghost" href="#shots">(.*?)</a>', hero, "cta2").group(1)

    get_sec = one(r'<section id="get".*?</section>', html, "get").group(0)
    get_sec = get_sec.replace('<section id="get"', '<section class="section" id="get"', 1)
    get_sec = re.sub(r'<div class="section-head">\s*(<h2[^>]*>.*?</h2>)\s*<p>(.*?)</p>\s*</div>',
                     r'<div class="section-head">\1<p>\2</p></div>', get_sec, flags=re.S)

    shots = one(r'<section id="shots".*?</section>', html, "shots").group(0)
    shots_h2 = one(r'<h2 id="shots-heading">(.*?)</h2>', shots, "shots-h2").group(1)
    sub = re.search(r'<div class="section-head">.*?<p>(.*?)</p>', shots, re.S)
    shots_sub = f"\n      <p>{sub.group(1)}</p>" if sub else ""
    items = re.findall(
        r'<img src="([^"]*shots/[a-z]+\.png)"[^>]*>\s*<figcaption><em>.*?</em>'
        r'<strong class="shot-title">(.*?)</strong><span class="shot-body">(.*?)</span>',
        shots, re.S)
    if len(items) != 4:
        raise ValueError(f"shots: expected 4, got {len(items)}")

    more = one(r'<div class="more">(.*?)</div>', html, "more").group(1)
    paras = re.findall(r"<p[^>]*>(.*?)</p>", more, re.S)
    if len(paras) != 3:
        raise ValueError(f"more: expected 3 paragraphs, got {len(paras)}")
    what, ai, facts = paras

    steps = "\n".join(
        f'      <li class="step">\n'
        f'        <div class="step-text"><h3>{title}</h3><p>{body}</p></div>\n'
        f'        <a class="frame" href="{src}"><img src="{src}" width="1440" height="900" alt="{title}" loading="lazy"></a>\n'
        f'      </li>'
        for src, title, body in items)

    main = f"""{MARK}
  <main id="main">
  <header class="hero">
    <div class="hero-copy">
      <p class="eyebrow">{eyebrow}</p>
      {h1}
      <p class="lede">{lede}</p>
      <div class="hero-actions">
        <a class="button" href="#get">{get_label}</a>
        <a class="button-ghost" href="#shots">{shots_label}</a>
      </div>
    </div>
    <a class="frame" href="#shots"><img src="{items[2][0]}" width="1440" height="900" alt="{items[2][1]}"></a>
  </header>

  <div class="section">
    <p class="intro">{what}</p>
  </div>

  <section class="section" id="shots" aria-labelledby="shots-heading">
    <div class="section-head">
      <h2 id="shots-heading">{shots_h2}</h2>
{shots_sub}
    </div>
    <ol class="steps">
{steps}
    </ol>
  </section>

  <div class="section">
    <div class="facts">
      <p class="fact key">{facts}</p>
      <p class="fact">{ai}</p>
    </div>
  </div>

  {get_sec}
  </main>
"""

    lang_offer = one(r'<div id="lang-offer".*?</div>', html, "lang-offer").group(0)

    body_start = one(r'<body class="[^"]*">\s*<div class="wrap">', html, "body")
    foot = one(r"<footer>", html, "footer")
    new_top = (
        body_start.group(0).replace('<div class="wrap">', "")
        + '\n<div class="topbar-band"><div class="wrap topbar">\n    '
        + brand + "\n    " + nav + "\n    " + picker + "\n</div></div>\n"
        + '<div class="wrap">\n  ' + lang_offer + "\n\n  " + main + "\n"
    )
    html = html[: body_start.start()] + new_top + html[foot.start():]
    html = html.replace("<footer>", '<footer class="site-foot">', 1)
    return html


def pages() -> list[Path]:
    return [SITE / "index.html"] + sorted(SITE.glob("*/index.html"))


def main() -> int:
    check = "--check" in sys.argv
    done = skipped = 0
    for p in pages():
        html = p.read_text(encoding="utf-8")
        if MARK in html:
            skipped += 1
            continue
        try:
            out = transform(html)
        except ValueError as e:
            print(p.relative_to(SITE), e)
            continue
        if not check:
            p.write_text(out, encoding="utf-8", newline="\n")
        done += 1
    print(f"{'would rewrite' if check else 'rewrote'} {done}, already done {skipped}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
