/**
 * I've Moved — shared playbook Worker.
 * Accepts only host, path, steps, result, when.
 * Rejects payloads that contain @ (emails / query abuse).
 * A path becomes guidance after several separate runs agree.
 */

const AGREE_THRESHOLD = 3;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health") {
      return json({ ok: true });
    }
    if (url.pathname === "/privacy" || url.pathname === "/privacy.html") {
      // Keep serving here until Bluehost CNAME for ivemoved.spencerfields.com
      // points at ive-moved.pages.dev; then switch to a 301 to that host.
      return privacyHtml();
    }
    if (url.pathname === "/v1/cards" && request.method === "POST") {
      return pushCard(request, env);
    }
    if (url.pathname === "/v1/cards" && request.method === "GET") {
      return getCard(url, env);
    }
    return json({ error: "not_found" }, 404);
  },
};

async function pushCard(request, env) {
  if (env.ACCEPT_WRITES !== "true") {
    return json({ error: "writes_disabled" }, 503);
  }
  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: "unreadable" }, 400);
  }
  const host = String(body.host || "").toLowerCase().trim();
  const path = String(body.path || "").trim();
  const result = String(body.result || "").trim();
  const steps = Array.isArray(body.steps)
    ? body.steps.map((s) => String(s)).slice(0, 12)
    : [];
  const when = String(body.when || new Date().toISOString());

  if (!host || host.includes("@")) return json({ error: "bad_host" }, 400);
  if (path && (!path.startsWith("/") || path.includes("@") || path.includes("?"))) {
    return json({ error: "bad_path" }, 400);
  }
  if (steps.some((s) => s.includes("@"))) {
    return json({ error: "bad_steps" }, 400);
  }
  if (!result || result.includes("@")) return json({ error: "bad_result" }, 400);

  const key = `card:${host}:${path || "/"}`;
  const existing = (await env.PLAYBOOK.get(key, "json")) || {
    host,
    path,
    votes: {},
    updatedAt: when,
  };
  const fingerprint = `${path}|${steps.join("\u001f")}|${result}`;
  const vote = existing.votes[fingerprint] || {
    path,
    steps,
    result,
    count: 0,
    lastWhen: when,
  };
  vote.count += 1;
  vote.lastWhen = when;
  existing.votes[fingerprint] = vote;
  existing.updatedAt = when;

  let best = null;
  for (const v of Object.values(existing.votes)) {
    if (!best || v.count > best.count) best = v;
  }
  existing.guidance =
    best && best.count >= AGREE_THRESHOLD
      ? {
          path: best.path,
          steps: best.steps,
          result: best.result,
          count: best.count,
        }
      : null;

  await env.PLAYBOOK.put(key, JSON.stringify(existing));
  return json({ ok: true, guidance: existing.guidance });
}

async function getCard(url, env) {
  const host = String(url.searchParams.get("host") || "")
    .toLowerCase()
    .trim();
  const path = String(url.searchParams.get("path") || "").trim();
  if (!host) return json({ error: "bad_host" }, 400);
  const key = `card:${host}:${path || "/"}`;
  const existing = await env.PLAYBOOK.get(key, "json");
  if (!existing) return json({ error: "not_found" }, 404);
  return json({
    host: existing.host,
    path: existing.path,
    guidance: existing.guidance,
    updatedAt: existing.updatedAt,
  });
}

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
    },
  });
}

function privacyHtml() {
  const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1"/>
<title>I've Moved — Privacy</title>
<style>
  body{font-family:Georgia,serif;max-width:40rem;margin:2rem auto;padding:0 1.25rem;line-height:1.5;color:#1a1a1a}
  h1{font-size:1.75rem} h2{font-size:1.15rem;margin-top:1.75rem}
  a{color:#0b57d0}
</style>
</head>
<body>
<h1>I've Moved — Privacy policy</h1>
<p>Last updated: 19 December 2026</p>
<p>I've Moved is a desktop app published by <strong>Spencer Fields</strong> (United Kingdom). Contact: <a href="mailto:Apps@spencerfields.com">Apps@spencerfields.com</a>.</p>
<h2>What the app does</h2>
<p>I've Moved helps you inventory accounts tied to an email address you are leaving, open known change-email pages in your browser, track progress, and draft notices. It does not silently change passwords or log into banks for you.</p>
<h2>Data that stays on your computer</h2>
<p>Mailbox contents you connect, password-manager CSV imports (passwords, TOTP, and notes are discarded immediately), migration progress, and drafts stay on your device. They are not uploaded to Spencer Fields' servers for storage.</p>
<h2>Shared playbook</h2>
<p>When you record what happened for a provider, I've Moved sends a playbook note so other copies of the app can use the same guidance. That is part of using the app; there is no opt-out. The note is only a host, path, step labels, result, and time — never your name, email address, account numbers, typed form values, or query strings.</p>
<h2>Optional cloud features</h2>
<ul>
<li><strong>Mailbox sign-in.</strong> Microsoft or Google OAuth (or IMAP with an app password you enter) runs between your computer and that provider. Spencer Fields does not receive your mailbox password.</li>
<li><strong>Bring-your-own AI key.</strong> If you enable suggestions, prompts go to the provider you configure. Keys stay on your device and are never sent to Spencer Fields. Do not include email addresses in prompts; the app is designed not to.</li>
<li><strong>Optional CometAPI signup.</strong> Settings can open CometAPI through a Spencer Fields Software referral link. You pay CometAPI, not I've Moved. If you create or top up a CometAPI account after following that link, CometAPI's affiliate dashboard can show Spencer Fields Software the email address on that CometAPI account, amounts paid to CometAPI, commission on those payments, and whether the referral is active. Attribution uses a cookie on CometAPI's site after you leave the app (typically 120 days). I've Moved never receives your API key, prompts, or mailbox through that programme, and the app does not upload that affiliate data.</li>
<li><strong>Store purchases.</strong> Microsoft Store / Apple handle payment; Spencer Fields receives entitlement signals from the store, not your card details.</li>
</ul>
<h2>Children</h2>
<p>I've Moved is not directed at children under 13.</p>
<h2>Changes</h2>
<p>Material changes will update this page and the date above.</p>
</body>
</html>`;
  return new Response(html, {
    headers: {
      "content-type": "text/html; charset=utf-8",
      "cache-control": "public, max-age=300",
    },
  });
}
