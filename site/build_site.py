"""Build I've Moved homepage HTML for every listings.json locale.

Product copy comes only from packaging/store_app/listings.json.
UI chrome comes from site/i18n/ui.json (English fallback).
Privacy/terms/contact stay English at the site root.

    py site/build_site.py
"""
from __future__ import annotations

import html
import json
import re
from pathlib import Path

SITE = Path(__file__).resolve().parent
ROOT = SITE.parent
LISTINGS = json.loads(
    (ROOT / "packaging" / "store_app" / "listings.json").read_text(encoding="utf-8")
)["listings"]
META = json.loads((SITE / "i18n" / "locale_meta.json").read_text(encoding="utf-8"))
UI_PATH = SITE / "i18n" / "ui.json"
EN_UI = json.loads((SITE / "i18n" / "ui.en.json").read_text(encoding="utf-8"))
UI_ALL = json.loads(UI_PATH.read_text(encoding="utf-8")) if UI_PATH.is_file() else {"en-us": EN_UI}

PUBLIC = "https://ivemoved.spencerfields.com"
APPLE_ID = "6848817079"
MS_ID = "9MW1D42X75SR"
PLAY_ID = "com.ivemoved.app"
PT = "129201947"


def esc(s: str) -> str:
    return html.escape(s, quote=True)


def ui_for(loc: str) -> dict[str, str]:
    base = dict(EN_UI)
    base.update(UI_ALL.get(loc) or {})
    return base


def listing_for(loc: str) -> dict:
    if loc in LISTINGS:
        return LISTINGS[loc]
    if loc == "en-us" and "en-US" in LISTINGS:
        return LISTINGS["en-US"]
    # listings.json keys are lowercase pack keys
    for k, v in LISTINGS.items():
        if k.lower() == loc.lower():
            return v
    return LISTINGS["en-us"]


def asset_prefix(folder: str) -> str:
    return "/" if not folder else "../"


def locale_url(folder: str) -> str:
    return f"{PUBLIC}/" if not folder else f"{PUBLIC}/{folder}/"


def campaign_urls(placement: str) -> dict[str, str]:
    ct = f"site-ivemoved-{placement}"
    apple = (
        f"https://apps.apple.com/app/apple-store/id{APPLE_ID}"
        f"?pt={PT}&ct={ct}&mt=8"
    )
    play_ref = (
        f"utm_source%3Divemoved-site%26utm_medium%3Dweb%26utm_campaign%3D{ct}"
    )
    play = (
        f"https://play.google.com/store/apps/details?id={PLAY_ID}"
        f"&referrer={play_ref}"
    )
    ms = f"https://apps.microsoft.com/detail/{MS_ID}?cid={ct}"
    return {"apple": apple, "mac": apple, "play": play, "microsoft": ms}


def hreflang_links() -> str:
    parts = [
        f'<link rel="alternate" hreflang="x-default" href="{PUBLIC}/">',
    ]
    for loc, meta in META.items():
        href = locale_url(meta["folder"])
        parts.append(
            f'<link rel="alternate" hreflang="{esc(meta["hreflang"])}" href="{href}">'
        )
    return "".join(parts)


def lang_picker(current: str, prefix: str, u: dict[str, str]) -> str:
    items = []
    for loc, meta in META.items():
        folder = meta["folder"]
        href = f"{prefix}" if not folder else f"{prefix}{folder}/"
        if current == "en-us" and folder:
            href = f"{folder}/"
        elif current != "en-us" and not folder:
            href = "../"
        elif current != "en-us" and folder:
            href = f"../{folder}/"
        label = meta["name"]
        if loc == current:
            items.append(
                f'<li><span aria-current="true" class="i18n-current">{esc(label)}</span></li>'
            )
        else:
            items.append(
                f'<li><a href="{esc(href)}" lang="{esc(meta["bcp47"])}" '
                f'hreflang="{esc(meta["hreflang"])}">{esc(label)}</a></li>'
            )
    current_name = META[current]["name"]
    return (
        f'<details class="i18n-picker">'
        f'<summary><span class="i18n-summary-label">{esc(u["lang_label"])}</span>'
        f' <span class="i18n-summary-name">{esc(current_name)}</span></summary>'
        f'<ul>{"".join(items)}</ul></details>'
    )


def lang_offer_data() -> str:
    data = {}
    for loc, meta in META.items():
        data[loc] = {
            "name": meta["name"],
            "href": "/" if not meta["folder"] else f"/{meta['folder']}/",
        }
    return esc(json.dumps(data, ensure_ascii=False))


def description_paragraphs(desc: str) -> list[str]:
    parts = [p.strip() for p in re.split(r"\n+", desc) if p.strip()]
    return parts


def font_stack_class(loc: str) -> str:
    code = loc.split("-")[0]
    if loc in ("zh-hans", "zh-hant") or code == "zh":
        return "font-cjk"
    if code == "ja":
        return "font-ja"
    if code == "ko":
        return "font-ko"
    if code in ("hi", "ne", "bn", "ta"):
        return "font-indic"
    if code == "th":
        return "font-thai"
    if code in ("ar", "fa", "ur"):
        return "font-arabic"
    if code == "he":
        return "font-hebrew"
    return ""


CSS = r"""
  :root {
    --ground:  #09090b;
    --raised:  #161618;
    --ink:     #f3f0ea;
    --body:    #c8c2b8;
    --muted:   #9a948c;
    --line:    #2c2c31;
    --accent:  #c6a36a;
    --gold:    #c6a36a;
    --hover:   #1e1e22;
  }
  * { box-sizing: border-box; }
  html { -webkit-text-size-adjust: 100%; scroll-behavior: smooth; }
  body {
    margin: 0;
    background:
      radial-gradient(ellipse 80% 50% at 12% 0%, rgba(198, 163, 106, 0.10), transparent 55%),
      radial-gradient(ellipse 60% 40% at 95% 90%, rgba(231, 163, 148, 0.06), transparent 50%),
      var(--ground);
    color: var(--body);
    font-family: "Segoe UI", "SF Pro Text", "Helvetica Neue", ui-sans-serif, system-ui, sans-serif;
    font-size: 17px;
    line-height: 1.65;
    -webkit-font-smoothing: antialiased;
  }
  body.font-cjk { font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Segoe UI", sans-serif; }
  body.font-ja { font-family: "Yu Gothic", "Hiragino Sans", "Noto Sans CJK JP", "Segoe UI", sans-serif; }
  body.font-ko { font-family: "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Segoe UI", sans-serif; }
  body.font-indic { font-family: "Nirmala UI", "Noto Sans Devanagari", "Segoe UI", sans-serif; }
  body.font-thai { font-family: "Leelawadee UI", "Noto Sans Thai", "Segoe UI", sans-serif; }
  body.font-arabic { font-family: "Noto Sans Arabic", "Segoe UI", "Tahoma", sans-serif; }
  body.font-hebrew { font-family: "Noto Sans Hebrew", "Segoe UI", "Tahoma", sans-serif; }
  .wrap {
    max-width: 60rem;
    margin: 0 auto;
    padding: clamp(2rem, 6vw, 3.5rem) clamp(1.25rem, 5vw, 2rem) 4rem;
    display: flex;
    flex-direction: column;
    gap: clamp(2.25rem, 5vw, 3.25rem);
  }
  .topbar {
    display: flex; align-items: center; gap: 1rem; flex-wrap: wrap;
    border-bottom: 1px solid var(--line); padding-bottom: 1rem;
  }
  .brand {
    display: flex; align-items: center; gap: .6rem;
    font-weight: 700; color: var(--ink); text-decoration: none; font-size: 1.05rem;
  }
  .brand img.brand-mark {
    width: 30px; height: 30px; border-radius: 8px; display: block; object-fit: cover;
  }
  .brand .wordmark { font-family: Georgia, "Iowan Old Style", serif; font-weight: 400; }
  .brand .moved { font-style: italic; }
  .topbar nav { margin-left: auto; display: flex; flex-wrap: wrap; gap: .35rem 1.1rem; align-items: center; }
  .topbar nav a { color: var(--muted); text-decoration: none; font-size: .93rem; }
  .topbar nav a:hover { color: var(--accent); }
  .i18n-picker { position: relative; }
  .i18n-picker summary {
    list-style: none; cursor: pointer; color: var(--muted); font-size: .93rem;
    border: 1px solid var(--line); border-radius: 2px; padding: .25rem .55rem;
  }
  .i18n-picker summary::-webkit-details-marker { display: none; }
  .i18n-picker[open] summary { color: var(--ink); border-color: var(--accent); }
  .i18n-picker ul {
    position: absolute; right: 0; z-index: 20; margin: .35rem 0 0; padding: .4rem;
    list-style: none; background: var(--raised); border: 1px solid var(--line);
    border-radius: 2px; max-height: 18rem; overflow: auto; min-width: 12rem;
  }
  html[dir="rtl"] .i18n-picker ul { right: auto; left: 0; }
  .i18n-picker a, .i18n-current {
    display: block; padding: .3rem .55rem; color: var(--body); text-decoration: none; font-size: .9rem;
  }
  .i18n-picker a:hover { color: var(--accent); background: var(--hover); }
  .i18n-current { color: var(--gold); }
  .lang-offer {
    display: flex; flex-wrap: wrap; gap: .75rem 1.25rem; align-items: center;
    background: var(--raised); border: 1px solid var(--line); border-radius: 2px;
    padding: .85rem 1.1rem; font-size: .95rem;
  }
  .lang-offer[hidden] { display: none !important; }
  .lang-offer button {
    font: 600 .9rem inherit; padding: .45rem .9rem; border-radius: 2px; cursor: pointer;
    background: transparent; color: var(--ink); border: 1px solid var(--line);
  }
  .lang-offer a.btn {
    font: 600 .9rem inherit; padding: .45rem .9rem; border-radius: 2px;
    background: var(--ink); color: var(--ground); text-decoration: none;
  }
  h1 {
    font-family: Georgia, "Iowan Old Style", serif; font-weight: 400;
    font-size: clamp(2rem, 6.5vw, 3rem); line-height: 1.08;
    letter-spacing: -0.02em; margin: 0; color: var(--ink); text-wrap: balance;
  }
  h1 .moved { font-style: italic; }
  h2 {
    font-family: Georgia, "Iowan Old Style", serif; font-weight: 400;
    font-size: clamp(1.35rem, 4vw, 1.75rem); line-height: 1.2;
    margin: 0 0 .75rem; color: var(--ink); text-wrap: balance;
  }
  .tagline {
    font-family: Georgia, "Iowan Old Style", serif; font-style: italic;
    font-size: clamp(1.1rem, 3.2vw, 1.35rem); color: var(--gold); margin: 0;
  }
  .lede { font-size: 1.08rem; max-width: 44rem; margin: 0; }
  .prose { display: flex; flex-direction: column; gap: 1.1rem; }
  .prose > p { max-width: 44rem; margin: 0; }
  a { color: var(--accent); text-underline-offset: 3px; }
  a:focus-visible { outline: 2px solid var(--gold); outline-offset: 3px; border-radius: 2px; }
  strong { font-weight: 650; color: var(--ink); }
  .hero { display: flex; align-items: flex-start; gap: clamp(1rem, 4vw, 2rem); flex-wrap: wrap; }
  .hero-mark { width: clamp(84px, 18vw, 116px); height: auto; border-radius: 18%; flex: none; display: block; }
  .hero-text { flex: 1 1 22rem; display: flex; flex-direction: column; gap: 1.1rem; }
  .platforms { color: var(--muted); font-size: .95rem; margin: 0; }
  .store-grid {
    display: grid; gap: 1rem;
    grid-template-columns: 1fr;
    list-style: none; margin: 0; padding: 0;
  }
  @media (min-width: 40rem) {
    .store-grid { grid-template-columns: repeat(2, 1fr); }
  }
  .store-card {
    background: var(--raised); border: 1px solid var(--line); border-radius: 2px;
    padding: 1rem 1.15rem; display: flex; flex-direction: column; gap: .65rem;
    min-height: 7.5rem;
  }
  .store-card.is-listed { border-color: #3a3a42; }
  .store-card.is-unlisted { opacity: .72; }
  .store-name { margin: 0; font-size: .95rem; color: var(--ink); font-weight: 650; }
  .store-meta { margin: 0; font-size: .88rem; color: var(--muted); min-height: 1.3em; }
  .store-badge {
    display: inline-flex; align-items: center; margin-top: auto; width: fit-content;
  }
  .store-badge img { display: block; height: 44px; width: auto; }
  .store-badge.is-disabled { pointer-events: none; filter: grayscale(.35) brightness(.85); }
  .shots {
    display: grid; gap: 1rem; grid-template-columns: 1fr;
    list-style: none; margin: 0; padding: 0;
  }
  @media (min-width: 40rem) { .shots { grid-template-columns: repeat(2, 1fr); } }
  .shots figure {
    margin: 0; background: var(--raised); border: 1px solid var(--line);
    border-radius: 2px; overflow: hidden;
  }
  .shots img { display: block; width: 100%; height: auto; }
  .shots figcaption {
    padding: .7rem .9rem; font-size: .9rem; color: var(--muted);
  }
  dl.facts { margin: 0; display: grid; gap: .5rem 1.25rem; grid-template-columns: 1fr; }
  @media (min-width: 40rem) { dl.facts { grid-template-columns: 12rem 1fr; } }
  dl.facts dt { color: var(--muted); font-size: .9rem; }
  dl.facts dd { margin: 0; color: var(--body); }
  footer {
    border-top: 1px solid var(--line); padding-top: 1.25rem;
    display: flex; flex-wrap: wrap; gap: .4rem 1.25rem;
    color: var(--muted); font-size: .88rem;
  }
"""


def render(loc: str) -> str:
    meta = META[loc]
    folder = meta["folder"]
    prefix = asset_prefix(folder)
    u = ui_for(loc)
    listing = listing_for(loc)
    short = listing.get("shortDescription") or ""
    desc = listing.get("description") or ""
    paras = description_paragraphs(desc)
    home = campaign_urls("home")
    footer = campaign_urls("footer")
    apple_badge = f"badge-appstore-{meta['apple_badge']}.svg"
    mac_badge = f"badge-mac-appstore-{meta['apple_badge']}.svg"
    ms_badge = f"badge-microsoft-store-{meta['ms_badge']}.svg"
    play_badge = f"badge-google-play-{meta['play_badge']}.png"
    brand_href = "/" if not folder else "../"
    privacy_href = f"{prefix}privacy.html" if folder else "/privacy.html"
    terms_href = f"{prefix}terms.html" if folder else "/terms.html"
    contact_href = f"{prefix}contact.html" if folder else "/contact.html"
    # From locale folders, legal pages stay at root:
    if folder:
        privacy_href = "../privacy.html"
        terms_href = "../terms.html"
        contact_href = "../contact.html"

    title = f"I've Moved — {short}" if short else "I've Moved"
    # Keep title reasonable length
    if len(title) > 70:
        title = "I've Moved"

    font_class = font_stack_class(loc)
    body_classes = " ".join(c for c in [font_class] if c)

    paras_html = "".join(f"<p class=\"lede\">{esc(p)}</p>" if i == 0 else f"<p>{esc(p)}</p>"
                         for i, p in enumerate(paras))

    shots = [
        ("start.png", u["shot_start"]),
        ("setup.png", u["shot_setup"]),
        ("run.png", u["shot_run"]),
        ("people.png", u["shot_people"]),
    ]
    shots_html = "".join(
        f'<li><figure><img src="{prefix}shots/{name}" width="1200" height="800" '
        f'alt="" loading="lazy"><figcaption>{esc(cap)}</figcaption></figure></li>'
        for name, cap in shots
    )

    def store_card(store_id: str, name_key: str, badge_file: str, href: str, is_png: bool) -> str:
        alt_key = {
            "apple": "badge_appstore",
            "mac": "badge_mac",
            "microsoft": "badge_microsoft",
            "play": "badge_play",
        }[store_id]
        img = (
            f'<img src="{prefix}badges/{badge_file}" height="44" '
            f'alt="{esc(u[alt_key])}">'
        )
        return (
            f'<li class="store-card" data-store="{store_id}">'
            f'<p class="store-name">{esc(u[name_key])}</p>'
            f'<p class="store-meta">{esc(u["status_checking"])}</p>'
            f'<a class="store-badge" href="{esc(href)}" rel="noopener">'
            f'{img}</a></li>'
        )

    stores_html = (
        store_card("apple", "store_apple", apple_badge, home["apple"], False)
        + store_card("mac", "store_mac", mac_badge, home["mac"], False)
        + store_card("microsoft", "store_microsoft", ms_badge, home["microsoft"], False)
        + store_card("play", "store_play", play_badge, home["play"], True)
    )

    return f"""<!doctype html>
<html lang="{esc(meta['bcp47'])}" dir="{esc(meta['dir'])}" data-locale="{esc(loc)}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{esc(title)}</title>
<meta name="description" content="{esc(short)}">
<meta name="theme-color" content="#09090B">
<meta name="apple-itunes-app" content="app-id={APPLE_ID}, affiliate-data=ct=site-ivemoved-smart-banner&amp;pt={PT}">
<link rel="icon" href="{prefix}favicon.png" sizes="any">
<link rel="apple-touch-icon" href="{prefix}mark-tile-1024.png">
<meta property="og:title" content="I've Moved">
<meta property="og:description" content="{esc(short)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="I've Moved">
<meta property="og:url" content="{locale_url(folder)}">
<meta property="og:locale" content="{esc(meta['bcp47'].replace('-', '_'))}">
<meta property="og:image" content="{PUBLIC}/mark-tile-1024.png">
<link rel="canonical" href="{locale_url(folder)}">
{hreflang_links()}
<script type="application/ld+json">
{{
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  "name": "I've Moved",
  "applicationCategory": "ProductivityApplication",
  "operatingSystem": "Windows, macOS, iPadOS, Android",
  "url": "{locale_url(folder)}",
  "description": {json.dumps(short, ensure_ascii=False)},
  "author": {{
    "@type": "Organization",
    "name": "Spencer Fields",
    "url": "https://software.spencerfields.com/",
    "email": "Apps@spencerfields.com"
  }}
}}
</script>
<style>
{CSS}
</style>
</head>
<body class="{esc(body_classes)}">
<div class="wrap">

  <div class="topbar">
    <a class="brand" href="{esc(brand_href)}">
      <img class="brand-mark" src="{prefix}mark-tile-1024.png" width="30" height="30" alt="">
      <span class="wordmark">I've <span class="moved">Moved</span></span>
    </a>
    <nav>
      {lang_picker(loc, prefix, u)}
      <a href="{esc(privacy_href)}">{esc(u['nav_privacy'])}</a>
      <a href="{esc(terms_href)}">{esc(u['nav_terms'])}</a>
      <a href="{esc(contact_href)}">{esc(u['nav_contact'])}</a>
      <a href="https://software.spencerfields.com">{esc(u['nav_publisher'])}</a>
    </nav>
  </div>

  <div id="lang-offer" class="lang-offer" hidden
       data-locales="{lang_offer_data()}">
    <span>{esc(u['lang_offer']).split('{language}')[0]}<strong data-lang-name></strong>{esc(u['lang_offer']).split('{language}')[-1] if '{language}' in u['lang_offer'] else ''}</span>
    <a class="btn" data-lang-target data-tmpl="{esc(u['lang_switch'])}" href="#">…</a>
    <button type="button" data-lang-stay>{esc(u['lang_stay'])}</button>
  </div>

  <header class="hero">
    <img class="hero-mark" src="{prefix}mark-tile-1024.png" width="116" height="116" alt="">
    <div class="hero-text">
      <h1>I've <span class="moved">Moved</span></h1>
      <p class="tagline">{esc(short)}</p>
      {paras_html}
      <p class="platforms">{esc(u['platforms_note'])}</p>
    </div>
  </header>

  <section class="prose" id="get" aria-labelledby="get-heading">
    <h2 id="get-heading">{esc(u['section_get'])}</h2>
    <ul class="store-grid" id="store-status"
        data-label-listed="{esc(u['status_listed'])}"
        data-label-coming="{esc(u['status_coming'])}"
        data-label-not-listed="{esc(u['status_not_listed'])}"
        data-label-version="{esc(u['status_version'])}"
        data-label-error="{esc(u['status_error'])}">
      {stores_html}
    </ul>
  </section>

  <section class="prose" id="shots" aria-labelledby="shots-heading">
    <h2 id="shots-heading">{esc(u['section_shots'])}</h2>
    <ul class="shots">
      {shots_html}
    </ul>
  </section>

  <section class="prose" id="business" aria-labelledby="who-heading">
    <h2 id="who-heading">{esc(u['section_who'])}</h2>
    <p>I've Moved is published by Spencer Fields, alongside
      <a href="https://easy-post.spencerfields.com">Easy-Post</a>,
      <a href="https://wren.spencerfields.com">Wren</a> and
      <a href="https://dawnlist.spencerfields.com">Dawnlist</a>.
      All of them are listed at
      <a href="https://software.spencerfields.com">software.spencerfields.com</a>.</p>
    <dl class="facts">
      <dt>{esc(u['fact_trading'])}</dt><dd>Spencer Fields</dd>
      <dt>{esc(u['fact_structure'])}</dt><dd>{esc(u['fact_structure_value'])}</dd>
      <dt>{esc(u['fact_address'])}</dt><dd>{esc(u['fact_address_value'])}</dd>
      <dt>{esc(u['fact_dpa'])}</dt><dd>{esc(u['fact_dpa_value'])}</dd>
      <dt>{esc(u['fact_contact'])}</dt>
      <dd><a href="mailto:Apps@spencerfields.com">Apps@spencerfields.com</a></dd>
    </dl>
  </section>

  <footer>
    <span>{esc(u['footer_line'])}</span>
    <span><a href="{esc(terms_href)}">{esc(u['nav_terms'])}</a></span>
    <span><a href="{esc(privacy_href)}">{esc(u['nav_privacy'])}</a></span>
    <span><a href="{esc(contact_href)}">{esc(u['nav_contact'])}</a></span>
    <span>{esc(u['footer_also'])}:
      <a href="https://easy-post.spencerfields.com">Easy-Post</a> ·
      <a href="https://wren.spencerfields.com">Wren</a> ·
      <a href="https://dawnlist.spencerfields.com">Dawnlist</a></span>
    <span>
      <a href="{esc(footer['apple'])}">{esc(u['store_apple'])}</a> ·
      <a href="{esc(footer['play'])}">{esc(u['store_play'])}</a> ·
      <a href="{esc(footer['microsoft'])}">{esc(u['store_microsoft'])}</a>
    </span>
    <span>© 2026 Spencer Fields</span>
  </footer>

</div>
<script src="{prefix}site.js" defer></script>
<script src="{prefix}analytics.js" defer></script>
</body>
</html>
"""


def write_sitemap() -> None:
    urls = [
        (f"{PUBLIC}/", "1.0", "weekly"),
        (f"{PUBLIC}/privacy.html", "0.5", "monthly"),
        (f"{PUBLIC}/terms.html", "0.5", "monthly"),
        (f"{PUBLIC}/contact.html", "0.5", "monthly"),
    ]
    for loc, meta in META.items():
        if not meta["folder"]:
            continue
        urls.append((f"{PUBLIC}/{meta['folder']}/", "0.9", "weekly"))
    body = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">',
    ]
    for loc, prio, freq in urls:
        body.append("  <url>")
        body.append(f"    <loc>{loc}</loc>")
        body.append("    <lastmod>2026-12-22</lastmod>")
        body.append(f"    <changefreq>{freq}</changefreq>")
        body.append(f"    <priority>{prio}</priority>")
        body.append("  </url>")
    body.append("</urlset>")
    body.append("")
    (SITE / "sitemap.xml").write_text("\n".join(body), encoding="utf-8")


def main() -> int:
    # Ensure English UI seed exists in ui.json
    if "en-us" not in UI_ALL:
        UI_ALL["en-us"] = EN_UI
        UI_PATH.write_text(json.dumps(UI_ALL, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    missing = [k for k in META if k not in LISTINGS and k.lower() not in {x.lower() for x in LISTINGS}]
    if missing:
        print("WARNING: no listing for", missing)

    for loc in META:
        html_out = render(loc)
        # Never ship the old gold-stroke envelope sketch as the brand mark.
        if "M18 38h64v36" in html_out or "data:image/svg+xml" in html_out:
            raise SystemExit(
                f"refusing to write {loc}: old envelope SVG mark leaked into HTML"
            )
        if 'class="brand-mark"' not in html_out or "mark-tile-1024.png" not in html_out:
            raise SystemExit(
                f"refusing to write {loc}: brand mark must be mark-tile-1024.png"
            )
        folder = META[loc]["folder"]
        if folder:
            dest = SITE / folder / "index.html"
            dest.parent.mkdir(parents=True, exist_ok=True)
        else:
            dest = SITE / "index.html"
        dest.write_text(html_out, encoding="utf-8", newline="\n")
        print("wrote", dest.relative_to(SITE))

    write_sitemap()
    print("wrote sitemap.xml")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
