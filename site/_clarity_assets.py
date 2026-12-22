"""
Second pass on the clarity homepage (see _clarity_layout.py): per-language
screenshots and translated step titles, for every locale page.

- Screenshots come from the store listing captures in
  packaging/store_app/screenshots/<locale>/ (1440x900, captured in each
  language). They are written to site/shots/<site-locale>/*.webp.
  people.png carries grey placeholder bars from y~692 down, so it is cropped
  to the top 680px, which holds the whole people list.
- Step titles use the app's own shipped strings from scripts/i18n/<locale>.json
  (newMove, setupSurfaceTitle, peopleWorkTitle, peopleSurfaceTitle) so the
  heading matches the tab name visible in the screenshot underneath it.
- The eyebrow and the "Get the app" subtitle were English or garbled on most
  locale pages. Both now use the first sentence of the page's own translated
  platforms paragraph ("Windows, Mac, iPad and Android (not iPhone)").

Idempotent. Run:  py site/_clarity_assets.py
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image

SITE = Path(__file__).resolve().parent
ROOT = SITE.parent
STORE_SHOTS = ROOT / "packaging" / "store_app" / "screenshots"
I18N = ROOT / "scripts" / "i18n"
EN_MAP = ROOT / "scripts" / "_en_map.json"
LISTINGS = ROOT / "packaging" / "store_app" / "listings.json"
NEUTRAL_PLATFORMS = "Windows \u00b7 Mac \u00b7 iPad \u00b7 Android"
EN_PLATFORMS = "Windows, Mac, iPad and Android (not iPhone)"

STEPS = [  # (screenshot, app string key)
    ("start", "newMove"),
    ("setup", "setupSurfaceTitle"),
    ("run", "peopleWorkTitle"),
    ("people", "peopleSurfaceTitle"),
]
PEOPLE_CROP = 680
SENTENCE_END = re.compile(r"[.。．!?؟।۔]")


def store_key(site_locale: str) -> str:
    return {"zh-hans": "zh_Hans", "zh-hant": "zh_Hant"}.get(site_locale, site_locale)


def strings(site_locale: str) -> dict:
    if site_locale == "en":
        return json.loads(EN_MAP.read_text(encoding="utf-8"))
    return json.loads((I18N / f"{store_key(site_locale)}.json").read_text(encoding="utf-8"))


def listing(site_locale: str) -> dict:
    data = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    return data["en-us" if site_locale == "en" else site_locale]


def build_shots(site_locale: str) -> None:
    src = STORE_SHOTS / store_key(site_locale)
    out = SITE / "shots" / site_locale
    out.mkdir(parents=True, exist_ok=True)
    for name, _ in STEPS:
        im = Image.open(src / f"{name}.png").convert("RGB")
        if name == "people":
            im = im.crop((0, 0, im.width, PEOPLE_CROP))
        im.save(out / f"{name}.webp", "WEBP", quality=90, method=6)


def first_sentence(text: str) -> str:
    m = SENTENCE_END.search(text)
    return (text[: m.start()] if m else text).strip()


def esc(s: str) -> str:
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def rewrite(page: Path, site_locale: str) -> str:
    html = page.read_text(encoding="utf-8")
    t = strings(site_locale)
    lst = listing(site_locale)
    prefix = "/shots/" if site_locale == "en" else "../shots/"
    base = f"{prefix}{site_locale}/"

    steps = list(re.finditer(r'<li class="step">.*?</li>', html, re.S))
    if len(steps) != 4:
        raise ValueError(f"{page}: expected 4 steps, got {len(steps)}")
    for m, (name, key) in reversed(list(zip(steps, STEPS))):
        title = esc(t[key])
        h, w = (PEOPLE_CROP, 1440) if name == "people" else (900, 1440)
        block = m.group(0)
        block = re.sub(r"<h3>.*?</h3>", f"<h3>{title}</h3>", block, count=1, flags=re.S)
        block = re.sub(r"(</h3>)<p>.*?</p>", lambda _m: f"</h3><p>{esc(lst['screenshotCaptions'][name])}</p>",
                       block, count=1, flags=re.S)
        block = re.sub(
            r'<a class="frame" href="[^"]*"><img [^>]*></a>',
            f'<a class="frame" href="{base}{name}.webp"><img src="{base}{name}.webp" '
            f'width="{w}" height="{h}" alt="{title}" loading="lazy"></a>',
            block, count=1)
        html = html[: m.start()] + block + html[m.end():]

    html, n = re.subn(
        r'(<a class="frame" href="#shots"><img src=")[^"]*(" width="1440" height="900" alt=")[^"]*(")',
        lambda m: m.group(1) + f"{base}run.webp" + m.group(2) + esc(t["peopleWorkTitle"]) + m.group(3),
        html, count=1)
    if n != 1:
        raise ValueError(f"{page}: hero image not found")

    fact = re.search(r'<p class="fact key">(.*?)</p>', html, re.S)
    if fact:
        sentence = first_sentence(fact.group(1))
        if "iPad" not in sentence:
            raise ValueError(f"{page}: platforms sentence looks wrong: {sentence!r}")
        platforms = sentence if (site_locale == "en" or sentence != EN_PLATFORMS) else NEUTRAL_PLATFORMS
        items = "".join(f"<li>{esc(f)}</li>" for f in lst["features"])
        html = html[: fact.start()] + f'<div class="fact key"><ul class="features">{items}</ul></div>' + html[fact.end():]
    else:
        platforms = re.search(r'<p class="eyebrow">(.*?)</p>', html, re.S).group(1)
    html, n = re.subn(r'<p class="eyebrow">.*?</p>', f'<p class="eyebrow">{platforms}</p>', html, count=1, flags=re.S)
    if n != 1:
        raise ValueError(f"{page}: eyebrow not found")
    html = re.sub(r'(<h2 id="get-heading">.*?</h2>)<p>.*?</p>', rf"\1<p>{platforms}</p>", html, count=1, flags=re.S)
    html = re.sub(r'(<h2 id="get-heading">.*?</h2>)(?!<p>)', rf"\1<p>{platforms}</p>", html, count=1, flags=re.S)
    return html


def main() -> int:
    pages = [(SITE / "index.html", "en")] + [
        (p, p.parent.name) for p in sorted(SITE.glob("*/index.html")) if p.parent.name != "shots"]
    errors = 0
    for page, loc in pages:
        try:
            out = rewrite(page, loc)
            build_shots(loc)
        except (ValueError, KeyError, FileNotFoundError) as e:
            print("FAIL", loc, e)
            errors += 1
            continue
        page.write_text(out, encoding="utf-8", newline="\n")
    print(f"done {len(pages) - errors}, failed {errors}")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
