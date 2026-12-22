# I've Moved product site

Public site for `https://ivemoved.spencerfields.com` on Bluehost (not the
Cloudflare Pages sketch under `server/website/`).

Visual family matches Dawnlist / Wren / Easy-Post: Georgia headings, I've Moved
tokens (ground `#09090b`, accent `#c6a36a`). Brand mark is the shipped app icon
(`mark-tile-1024.png` / `favicon.png` — laptop + envelope + quill). Do not use
the old gold-stroke envelope SVG sketch.

## Deploy

```
py site/build_site.py
py site/deploy.py --all
powershell -File site/indexnow-submit.ps1
```

`--all` walks nested paths (`badges/`, `shots/`, locale folders such as `es/`)
and creates remote directories first. It never publishes `deploy.py`,
`build_site.py`, `README.md`, `indexnow-submit.ps1`, or anything under `i18n/`.

Token: Windows Credential Manager `cpanel-easypost-site` / `spencgh6`, or env
`CPANEL_API_TOKEN`. Never print or commit the token.

## Pages

| Path | Purpose |
|------|---------|
| `/` and `/{locale}/` | Localised product homepage (51 listing locales) |
| `privacy.html` | Privacy policy (English) |
| `terms.html` | Terms (English) |
| `contact.html` | Support contact (English) |
| `store-status.php` | Live catalogue status JSON |
| `review-logins.csv` | Dummy CSV for store reviewers |
| `sitemap.xml` / `robots.txt` | Crawlers |
| `analytics.js` | Consent-gated GA4 (`G-3684Z9BTFB`) |
| `site.js` | Status strip + soft language offer |
| `badges/` | Official App Store / Mac / Microsoft / Play badges |
| `shots/` | Dummy listing screenshots (start, setup, run, people) |

Privacy and terms stay English on purpose: translating legal text without a
lawyer review is unsafe. Product homepage copy is localised.

## Multi-language

- Locale folders match listing pack keys (`/es/`, `/fr/`, `/zh-hans/`, …).
  English lives at `/`.
- Copy: `shortDescription` + `description` from
  `packaging/store_app/listings.json`. UI chrome (nav, status labels, shot
  captions, badge alt) from `site/i18n/ui.json` (seeded from `ui.en.json`;
  curated packs for major locales).
- Rebuild HTML: `py site/build_site.py`. Optional UI MT fill:
  `py site/i18n/translate_ui.py`.
- `hreflang` + language switcher on every homepage. Soft offer from
  `navigator.language` (no forced redirect).
- Locale-aware font stacks for CJK / Indic / Arabic / Thai / Hebrew (same
  approach as the Flutter app).

## Live store status

`GET /store-status.php` aggregates **public** catalogues only (cached ~12 min):

| Store | Source | Listed when |
|-------|--------|-------------|
| App Store (iPad) | `itunes.apple.com/lookup?id=6848817079` | `kind=software` + version |
| Mac App Store | same lookup + `entity=macSoftware` | `kind=mac-software` + version (iOS results do not count) |
| Microsoft Store | `displaycatalog.mp.microsoft.com/v7.0/products/9MW1D42X75SR` | HTTP 200, non-neutral language; version from packed `Packages[].Version` |
| Google Play | Play listing HTML via same-origin PHP | HTTP 200; `versionName` scraped when present |

Fail closed: empty / 404 / wrong kind → not listed (show “Coming soon” /
“Not listed yet”). Badges stay visible; unlisted badges are not clickable as
downloads.

**Limits:** public catalogues show published version / existence only. They do
**not** show In review / In certification. Do not fake queue status. No ASC JWT,
Partner Center, or `play-ci.json` on this host.

## Campaign links

| Store | Pattern |
|-------|---------|
| Apple | `https://apps.apple.com/app/apple-store/id6848817079?pt=129201947&ct=site-ivemoved-{placement}&mt=8` |
| Play | `…/details?id=com.ivemoved.app&referrer=utm_source%3Divemoved-site%26utm_medium%3Dweb%26utm_campaign%3Dsite-ivemoved-{placement}` |
| Microsoft | `https://apps.microsoft.com/detail/9MW1D42X75SR?cid=site-ivemoved-{placement}` |

Placements: `home`, `footer`. Smart App Banner:
`app-id=6848817079`, `ct=site-ivemoved-smart-banner`, `pt=129201947`.

`analytics.js` fires consent-gated `store_click` for Microsoft, Apple, and
Google Play, with `campaign` from `ct` / `cid` / `utm_campaign`.

## Badges

- Apple / Mac / Microsoft SVGs copied from Easy-Post `site/badge-*.svg`
  (official marketing artwork; localised where files exist).
- Google Play PNGs from Google’s badge program
  (`play.google.com/intl/en_us/badges/static/images/badges/…_badge_web_generic.png`).
  Do not restyle any store mark.

## Screenshots

From dummy listing shots only (no live app capture):

`packaging/store_app/listing_import_stage1/images/en-us_{start,setup,run,people}.png`
→ `site/shots/`. Never use `packaging/_bug_frames` or real addresses.

## Search engines

Sitemap includes locale URLs. After deploy:

```
powershell -File site/indexnow-submit.ps1
```
