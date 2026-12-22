"""Store badges, footer and screenshot viewer for the clarity layout (22 Dec 2026).

Run after _clarity_chrome.py. Idempotent.

1. Copies the official store badges (downloaded per language from Apple,
   Microsoft and Google into BADGE_SRC) to badges/v2/<store>/<loc>.<ext>.
   Google's PNG carries a transparent margin, cropped here so every badge is
   the same visual height. Apple and Microsoft serve their English badge for
   languages they have not localised; that is their choice, kept as served.
2. Points each page's four store badges at its own language.
3. Rebuilds the footer into labelled columns. Headings reuse text each page
   already has (the brand, its "Get the app" heading, its "Also:" label).
4. Adds the "Close" label for the screenshot viewer (site.js) and versions
   site.js so browsers fetch the new one (the host sends no cache headers).
5. Appends the store/footer/viewer CSS inside a marked block in <style>.
"""
import html as H
import json
import re
import sys
from pathlib import Path

from PIL import Image

SITE = Path(__file__).resolve().parent
BADGE_SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else None
VER = "20261222c"

CLOSE = {
    "en": "Close", "af": "Maak toe", "ar": "إغلاق", "bg": "Затвори", "bn": "বন্ধ করুন", "ca": "Tanca",
    "cs": "Zavřít", "cy": "Cau", "da": "Luk", "de": "Schließen", "el": "Κλείσιμο", "es": "Cerrar",
    "et": "Sulge", "eu": "Itxi", "fa": "بستن", "fi": "Sulje", "fil": "Isara", "fr": "Fermer",
    "gl": "Pechar", "he": "סגירה", "hi": "बंद करें", "hr": "Zatvori", "hu": "Bezárás", "id": "Tutup",
    "is": "Loka", "it": "Chiudi", "ja": "閉じる", "ko": "닫기", "lt": "Uždaryti", "lv": "Aizvērt",
    "ms": "Tutup", "nb": "Lukk", "ne": "बन्द गर्नुहोस्", "nl": "Sluiten", "pl": "Zamknij", "pt": "Fechar",
    "ro": "Închide", "ru": "Закрыть", "sk": "Zavrieť", "sl": "Zapri", "sq": "Mbyll", "sv": "Stäng",
    "sw": "Funga", "ta": "மூடு", "th": "ปิด", "tr": "Kapat", "uk": "Закрити", "ur": "بند کریں",
    "vi": "Đóng", "zh-hans": "关闭", "zh-hant": "關閉",
}

KINDS = {"apple": ".svg", "mac": ".svg", "microsoft": ".svg", "play": ".png"}
STORE_KIND = {"apple": "apple", "mac": "mac", "microsoft": "microsoft", "play": "play"}

CSS = """
  /* clarity-stores:start */
  .store-grid { gap: 1.25rem; }
  .store-card {
    align-items: center; text-align: center; gap: .9rem; padding: 1.75rem 1.25rem 1.5rem;
  }
  .store-card .store-badge {
    order: -1; height: auto; margin: 0; padding: 0; background: none; border: 0; border-radius: 0;
    display: flex; align-items: center; justify-content: center; min-height: 64px;
  }
  .store-card .store-badge img { height: 64px; width: auto; max-width: 100%; object-fit: contain; }
  a.store-badge:hover img, a.store-badge:focus-visible img { outline: 2px solid var(--accent); outline-offset: 4px; border-radius: 10px; }
  .store-card .store-name { font-size: 1rem; }
  .store-card .store-meta { margin: 0; min-height: 0; }
  .store-card.is-unlisted .store-badge img { opacity: .45; }
  .store-badge.is-disabled { filter: none; opacity: 1; }

  footer.site-foot {
    display: grid; grid-template-columns: 1.4fr 1fr 1fr 1fr; gap: 2rem 2.5rem;
    padding-block: 2.5rem 3rem; font-size: .95rem; color: var(--muted);
  }
  footer.site-foot > span:first-child { flex-basis: auto; }
  .foot-col h2 {
    margin: 0 0 .75rem; font-family: inherit; font-size: .8rem; font-weight: 650; line-height: 1.3;
    letter-spacing: .08em; text-transform: uppercase; color: var(--ink);
  }
  .foot-col ul { list-style: none; margin: 0; padding: 0; display: grid; gap: .55rem; }
  .foot-col a { color: var(--body); text-decoration: none; }
  .foot-col a:hover, .foot-col a:focus-visible { color: var(--accent); text-decoration: underline; }
  .foot-brand p { margin: 0 0 .75rem; color: var(--body); line-height: 1.5; }
  .foot-brand .foot-copy { color: var(--muted); }
  .foot-unlisted { color: var(--muted); }

  a.frame { cursor: zoom-in; }
  .shot-viewer {
    width: 100vw; height: 100vh; max-width: none; max-height: none; margin: 0; padding: 0;
    border: 0; background: rgba(6,6,8,.94); color: var(--ink);
  }
  .shot-viewer[open] { display: flex; align-items: center; justify-content: center; }
  .shot-viewer::backdrop { background: rgba(6,6,8,.94); }
  .shot-viewer img {
    max-width: calc(100vw - 2rem); max-height: calc(100vh - 6rem); width: auto; height: auto;
    border-radius: 10px; box-shadow: 0 30px 80px rgba(0,0,0,.6);
  }
  .shot-close {
    position: fixed; top: 1rem; inset-inline-end: 1rem; width: 3rem; height: 3rem;
    border-radius: 999px; border: 1px solid #4a4a52; background: #1b1b20; color: var(--ink);
    font-size: 1.75rem; line-height: 1; cursor: pointer; display: grid; place-items: center;
  }
  .shot-close:hover, .shot-close:focus-visible { border-color: var(--accent); color: var(--accent); outline: none; }

  @media (max-width: 960px) {
    footer.site-foot { grid-template-columns: 1fr 1fr; }
    .foot-brand { grid-column: 1 / -1; }
  }
  @media (max-width: 620px) {
    .store-card .store-badge img { height: 56px; }
    .store-card .store-badge { min-height: 56px; }
    footer.site-foot { grid-template-columns: 1fr; gap: 1.75rem; }
  }
  /* clarity-stores:end */
"""


def copy_badges():
    if not BADGE_SRC:
        return
    for kind, ext in KINDS.items():
        out = SITE / "badges" / "v2" / kind
        out.mkdir(parents=True, exist_ok=True)
        for src in sorted((BADGE_SRC / kind).glob("*" + ext)):
            dest = out / src.name
            if kind == "play":
                im = Image.open(src).convert("RGBA")
                im.crop(im.split()[-1].getbbox()).save(dest, optimize=True)
            else:  # the host stores text with LF line endings; match it byte for byte
                dest.write_bytes(src.read_bytes().replace(b"\r\n", b"\n"))
    print("badges copied")


def strip_tags(s):
    return H.unescape(re.sub(r"<[^>]+>", "", s)).strip()


def footer(html, prefix):
    m = re.search(r'<footer class="site-foot">.*?</footer>', html, re.S)
    f = m.group(0)
    if "foot-col" in f:
        return html
    spans = re.findall(r"<span>(.*?)</span>", f, re.S)
    pub = strip_tags(spans[0])
    links = {re.search(r'href="[^"]*?(terms|privacy|contact)\.html"', s).group(1): s.strip()
             for s in spans if re.search(r'href="[^"]*?(terms|privacy|contact)\.html"', s)}
    also_span = next(s for s in spans if "easy-post.spencerfields.com" in s)
    also = strip_tags(also_span.split("<a", 1)[0]).rstrip(":：").strip()
    others = re.findall(r'<a href="[^"]+">[^<]+</a>', also_span)
    store_span = next(s for s in spans if "site-ivemoved-footer" in s)
    stores = re.findall(r'<a href="[^"]+">[^<]+</a>', store_span)
    copy = strip_tags(spans[-1])
    get = strip_tags(re.search(r'<h2 id="get-heading">(.*?)</h2>', html, re.S).group(1))

    def ul(items):
        return "<ul>" + "".join(f"<li>{x}</li>" for x in items) + "</ul>"

    new = (
        '<footer class="site-foot">\n'
        f'    <div class="foot-col foot-brand"><p>{H.escape(pub)}</p><p class="foot-copy">{H.escape(copy)}</p></div>\n'
        f'    <nav class="foot-col" aria-label="I&#39;ve Moved"><h2>I\'ve Moved</h2>'
        f'{ul([links["privacy"], links["terms"], links["contact"]])}</nav>\n'
        f'    <nav class="foot-col" aria-label="{H.escape(get)}"><h2>{H.escape(get)}</h2>{ul(stores)}</nav>\n'
        f'    <nav class="foot-col" aria-label="{H.escape(also)}"><h2>{H.escape(also)}</h2>{ul(others)}</nav>\n'
        "  </footer>"
    )
    return html.replace(f, new)


def badges(html, loc, prefix):
    for store, kind in STORE_KIND.items():
        ext = KINDS[kind]
        pat = re.compile(r'(<li class="store-card" data-store="%s">.*?<img src=")[^"]+(")' % store, re.S)
        html, n = pat.subn(lambda m: f"{m.group(1)}{prefix}badges/v2/{kind}/{loc}{ext}{m.group(2)}", html, count=1)
        assert n == 1, (loc, store)
    # same-height badges need their real aspect ratio, not the old fixed box
    html = re.sub(r'(<img src="[^"]*badges/v2/[^"]+")\s+(alt=)', r"\1 \2", html)
    return html


def footer_stores(html):
    """The footer's store column lists exactly the store cards, in their order,
    with their names and links (campaign tag switched from home to footer).
    The first footer copied an older list that had no Mac App Store."""
    cards = re.findall(
        r'<li class="store-card" data-store="([a-z]+)"><p class="store-name">([^<]*)</p>'
        r'.*?<a class="store-badge" href="([^"]*)"', html, re.S)
    assert len(cards) == 4, len(cards)
    items = "".join(f'<li data-foot-store="{sid}"><a href="{href.replace("site-ivemoved-home", "site-ivemoved-footer")}">{name}</a></li>'
                    for sid, name, href in cards)
    pat = re.compile(r'(<nav class="foot-col" aria-label="[^"]*"><h2>[^<]*</h2>)<ul>(?:(?!</ul>).)*'
                     r'site-ivemoved-footer(?:(?!</ul>).)*</ul>', re.S)
    html, n = pat.subn(lambda m: m.group(1) + "<ul>" + items + "</ul>", html, count=1)
    assert n == 1
    return html


APPS_SCRIPT = '<script src="https://software.spencerfields.com/apps-footer.php" defer></script>'
OTHER_APPS = [("Easy-Post", "https://easy-post.spencerfields.com/"),
              ("Wren", "https://wren.spencerfields.com/"),
              ("Dawnlist", "https://dawnlist.spencerfields.com/")]


def footer_apps(html):
    """The "Also" column is the shared live list of the other apps, kept in
    one place: software.spencerfields.com/apps-footer.php replaces it on load.
    The links written here are the fallback if that script cannot load."""
    tag = "?utm_source=ivemoved.spencerfields.com&amp;utm_medium=footer&amp;utm_campaign=sf-apps-footer"
    items = "".join(f'<li><a href="{u}{tag}">{n}</a></li>' for n, u in OTHER_APPS)
    pat = re.compile(r'(<nav class="foot-col" aria-label="[^"]*"><h2>[^<]*</h2>)<ul(?: data-sf-apps)?>'
                     r'((?:(?!</ul>).)*easy-post\.spencerfields\.com(?:(?!</ul>).)*)</ul>', re.S)
    html, n = pat.subn(lambda m: m.group(1) + "<ul data-sf-apps>" + items + "</ul>", html, count=1)
    assert n == 1
    if APPS_SCRIPT not in html:
        html = html.replace("</body>", APPS_SCRIPT + "\n</body>", 1)
    return html


def apply(path, loc):
    html = path.read_text(encoding="utf-8")
    prefix = "/" if loc == "en" else "../"
    out = badges(html, loc, prefix)
    out = footer(out, prefix)
    out = footer_stores(out)
    out = footer_apps(out)
    out = re.sub(r'<script src="([^"]*site\.js)(?:\?v=\w+)?"', rf'<script src="\1?v={VER}"', out, count=1)
    out = re.sub(r'<script src="([^"]*site\.js[^"]*)"(?: data-label-close="[^"]*")?',
                 lambda m: f'<script src="{m.group(1)}" data-label-close="{H.escape(CLOSE[loc])}"', out, count=1)
    out = re.sub(r"\n  /\* clarity-stores:start \*/.*?/\* clarity-stores:end \*/\n", "", out, flags=re.S)
    out = out.replace("</style>", CSS + "</style>", 1)
    if out != html:
        path.write_text(out, encoding="utf-8", newline="\n")
        return True
    return False


def main():
    copy_badges()
    pages = [(SITE / "index.html", "en")] + [(p, p.parent.name) for p in sorted(SITE.glob("*/index.html"))
                                             if p.parent.name in CLOSE and p.parent.name != "en"]
    changed = sum(apply(p, loc) for p, loc in pages)
    print(f"{len(pages)} pages, {changed} changed")


main()
