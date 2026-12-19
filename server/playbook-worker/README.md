# I've Moved playbook Worker

Shared playbook API for approved cards (host, path, steps, result, when only).

## Live

- URL: `https://ive-moved-playbook.sgf36.workers.dev`
- Health: `GET /health` → `{"ok":true}`
- KV binding `PLAYBOOK`: `29c92005e9de4ea9bfae8e3130fb36eb`
- Deployed 17 Dec 2026 (Spencer approved in chat)

## Product site (privacy / marketing)

Canonical public pages live on Cloudflare Pages:

- `https://ivemoved.spencerfields.com/` (after Bluehost CNAME → `ive-moved.pages.dev`)
- Staging mirror: `https://ive-moved.pages.dev/`
- Source: `server/website/`

`/privacy` on this Worker still serves a copy until the custom domain resolves; store listings should use `https://ivemoved.spencerfields.com/privacy.html`.

## Redeploy

From this folder:

```
wrangler deploy
```

App `playbookBaseUrl` is set in `lib/app_config.dart` (`AppConfig.production`).
