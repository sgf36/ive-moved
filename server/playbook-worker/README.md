# I've Moved playbook Worker

Shared playbook API for approved cards (host, path, steps, result, when only).

## Live

- URL: `https://ive-moved-playbook.sgf36.workers.dev`
- Health: `GET /health` → `{"ok":true}`
- KV binding `PLAYBOOK`: `29c92005e9de4ea9bfae8e3130fb36eb`
- Deployed 17 Dec 2026 (Spencer approved in chat)

## Redeploy

From this folder:

```
wrangler deploy
```

App `playbookBaseUrl` is set in `lib/app_config.dart` (`AppConfig.production`).
