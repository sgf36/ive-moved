# I've Moved product site

Public site for `https://ivemoved.spencerfields.com`.

Same layout family as Dawnlist / Wren / Easy-Post / software.spencerfields.com
(light-by-default tokens, Georgia headings, privacy / terms / contact).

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
