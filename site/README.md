# I've Moved product site

Public site for `https://ivemoved.spencerfields.com`.

Same layout family as Dawnlist / Wren / Easy-Post / software.spencerfields.com
(light-by-default tokens, Georgia headings, privacy / terms / contact).

## Homepage layout

Since 22 Dec 2026 the homepage uses the **clarity layout** from
`_clarity_layout.py` (marker `<!-- layout:clarity -->` in every locale page):
hero -> what it does -> numbered steps with full-width screenshots -> facts ->
stores. Do not re-run `_io_layout.py` / `_io_polish.py` / `_io_hero_one.py`;
they rebuild the superseded layout Spencer rejected.

Follow-on passes, all idempotent, run in this order after any locale rebuild:

- `_clarity_assets.py` — per-language screenshots in `shots/<locale>/*.webp`
  from `packaging/store_app/screenshots/<locale>/`, step titles from the app's
  own strings (`scripts/i18n`), captions and feature list from
  `packaging/store_app/listings.json`. `people` is cropped to 680px to hide the
  grey placeholder bars in the store capture; `mailbox` and `account` have the
  same fault and are not used.
- `_clarity_chrome.py` — nav, footer, headings, store-status labels and the
  language offer from `_clarity_strings.json` (Claude-written, not reviewed by
  native speakers). It also writes the cookie-banner text from
  `_clarity_cookie_strings.json` onto each page's `analytics.js` script tag as
  `data-cookie-*`; `analytics.js` falls back to English without them. The tag
  is versioned (`analytics.js?v=20261222`) because the host sends no cache
  headers: bump `v` on every page whenever `analytics.js` changes.
- `_clarity_subpages.py` — contact / privacy / terms onto the same top bar and type.
- `_clarity_stores.py [badge download dir]` — run after `_clarity_chrome.py`. Official store badges per
  language in `badges/v2/<store>/<loc>` (Apple: tools.applemediaservices.com; Microsoft:
  get.microsoft.com/images/<code> dark.svg; Google: play.google.com …/<code>_badge_web_generic.png,
  cropped). Apple and Microsoft serve English where they have no translation. Also the four-column
  footer and the Close label for the screenshot viewer in `site.js`. Bump its `VER` when `site.js` changes.

## Deploy

```
py site/deploy.py --all
py site/deploy.py index.html privacy.html
```

Uploads to Bluehost `/home2/spencgh6/ivemoved.spencerfields.com` via the shared
cPanel token (`cpanel-easypost-site` / `spencgh6`).

## Pages

| File | Purpose |
|------|---------|
| `index.html` | Product overview |
| `privacy.html` | Privacy policy (store listings) |
| `terms.html` | Terms |
| `contact.html` | Support contact |
| `review-logins.csv` | Dummy CSV for store reviewers |
| `sitemap.xml` | Search-engine sitemap |
| `robots.txt` | Points crawlers at the sitemap |
| `analytics.js` | Consent-gated GA4 (`G-3684Z9BTFB`) |

Store listing URLs use these paths. Playbook API stays on
`https://ive-moved-playbook.sgf36.workers.dev`.

## Search engines

**Sitemap (live):** `https://ivemoved.spencerfields.com/sitemap.xml`

**Bing / IndexNow** (also DuckDuckGo, Yandex, Seznam) — after each deploy:

```
powershell -File site/indexnow-submit.ps1
```

**Google Search Console** — Google does not use IndexNow. Add a URL-prefix
property for `https://ivemoved.spencerfields.com/` (or a domain property for
`spencerfields.com`), then submit the sitemap URL above under Sitemaps. The
Search Console MCP here is read-only and cannot add properties or submit
sitemaps.

## Store status (`store-status.php`)

`site.js` asks `/store-status.php` on each page view whether each store lists the app and which version.
It reads only public catalogues (Apple lookup, Microsoft displaycatalog, the Google Play page), caches
for 12 minutes, and keeps a store's last good answer if its catalogue fails (`"stale": true`). It cannot
see "in review". This file is the source of truth: deploy with `py site/deploy.py store-status.php`.
Before 22 Dec 2026 it existed only on the host.
