"""Reviewer notes with dummy addresses, sample CSV, and optional CometAPI key.

The CometAPI review key is never stored in this repo. Set
COMETAPI_REVIEW_KEY in the environment before filling store notes.
"""

from __future__ import annotations

import os

CSV_URL = "https://ivemoved.spencerfields.com/review-logins.csv"
CSV_BODY = (
    "title,url,username,password\n"
    "GitHub,https://github.com,alex@oldmail.example,discard-me\n"
    "Netflix,https://www.netflix.com,alex@oldmail.example,discard-me"
)


def _ai_block() -> str:
    key = os.environ.get("COMETAPI_REVIEW_KEY", "").strip()
    key_line = (
        f"   {key}\n"
        if key
        else "   The spend-limited App Review key is in the live store notes.\n"
    )
    return (
        "6. Optional AI: Settings → AI assistant → Provider CometAPI → "
        "paste this spend-limited App Review key → Find models → "
        "choose auto → Test connection → Save.\n"
        f"{key_line}"
        "   This restricted key can use auto. I’ve Moved does not pick a "
        "model for you. Every AI action still needs explicit consent."
    )


def common_path() -> str:
    return (
        "Dummy test path (no real mailbox required)\n"
        "1. Old address: alex@oldmail.example\n"
        "   New address: alex@newmail.example\n"
        "   Answer Already forwarding? with No, then tap Start this move.\n"
        "2. Setup opens. Mailbox sign-in is optional. Skip it. These dummy "
        "addresses cannot receive mail.\n"
        "3. Import the sample CSV. Passwords in the file are discarded "
        "immediately and never stored.\n"
        f"   Download: {CSV_URL}\n"
        "   Or paste:\n"
        f"{CSV_BODY}\n"
        "   Then tap Import these logins. Choose a CSV file also works.\n"
        "4. Tap Read mail once. With no mailbox connected, Logins still "
        "shows the imported inventory.\n"
        "5. Free path: open Logins and view the imported accounts.\n"
        "6. Paid path: tap Buy guided changes and complete the store test "
        "purchase. Then open GitHub and record Changed.\n"
        "   Tell people and provider-request send need a real mailbox. "
        "Skip those on this dummy path. Nothing is sent without consent.\n"
        f"{_ai_block()}\n\n"
        "The app does not log into banks, does not change passwords "
        "unattended, and does not send mail without consent.\n"
        "Privacy: https://ivemoved.spencerfields.com/privacy.html\n"
        "Support: Apps@spencerfields.com"
    )


def ios_notes() -> str:
    return (
        "I've Moved is an iPad-only App Store utility "
        "(TARGETED_DEVICE_FAMILY=2) that coaches a person through moving "
        "logins off an old email. No demo account is required.\n\n"
        + common_path()
    )


# Apple auto-rejected Mac 1.0 (submission 486379b1-…) on 21 Dec 2026
# because the sandbox includes com.apple.security.network.server. Keep
# this paragraph in App Review Information on every Mac resubmit.
SANDBOX_SERVER_NOTE = (
    "\n\nSandbox entitlement com.apple.security.network.server\n"
    "This entitlement is required. Optional mailbox sign-in (Microsoft "
    "Graph / Google) uses an OAuth 2.0 authorization-code + PKCE loopback "
    "redirect at http://127.0.0.1:47831/callback. The app binds a Dart "
    "HttpServer to loopback IPv4 only when the user taps Connect a "
    "mailbox, serves a one-shot HTML page, and closes the listener when "
    "the code arrives or after 15 minutes. It does not accept remote "
    "incoming connections. Outbound Graph, Gmail, IMAP, and playbook "
    "calls use com.apple.security.network.client. Reviewers can skip "
    "mailbox sign-in using the dummy path above."
)


def mac_notes() -> str:
    return (
        "I've Moved is a Mac App Store utility that coaches a person "
        "through moving logins off an old email. No demo account is "
        "required.\n\n" + common_path() + SANDBOX_SERVER_NOTE
    )


def microsoft_notes() -> str:
    return (
        "I've Moved is a Windows.Desktop Store utility that coaches a "
        "person through moving logins off an old email. Paid guided run "
        "is the durable add-on IveMovedInAppPurchase. No demo Microsoft "
        "account is required.\n\n" + common_path()
    )


def iap_review_note() -> str:
    return (
        "Unlocks a 90-day guided run for one old address. Free path: start "
        "a move with alex@oldmail.example → alex@newmail.example, skip "
        f"mailbox, import {CSV_URL} (or paste the CSV in the app review "
        "notes), view inventory. Then sandbox-purchase com.ivemoved.app.run, "
        "open GitHub, record Changed. Optional AI: Settings → AI assistant → "
        "Provider CometAPI, paste the review key from the app review notes, "
        "Find models, choose auto, Test connection, Save."
    )
