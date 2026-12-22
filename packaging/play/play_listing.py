#!/usr/bin/env python3
"""Fill I've Moved's Google Play store listing: text, contact, graphics, shots.

    py packaging/play/play_listing.py --plan
    py packaging/play/play_listing.py --apply

App content (privacy, ads, rating, data safety, target audience) is Console-only.
Credentials: same service account as play_upload.py.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time

import jwt
import requests

PACKAGE = "com.ivemoved.app"
BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3"
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
TOKEN_URL = "https://oauth2.googleapis.com/token"
LANGUAGE = "en-GB"

CONTACT_EMAIL = "Apps@spencerfields.com"
CONTACT_WEBSITE = "https://ivemoved.spencerfields.com/"

TITLE = "I've Moved"
SHORT = "Guided migration off an old email: setup, logins, tell people."
FULL = (
    "I've Moved coaches you through leaving an old email address. Set up both "
    "inboxes, import a password-manager CSV, and read mail once. Then unlock a "
    "guided 90-day run for that address: open change-email pages, track "
    "outcomes, draft provider requests, and tell people the new address after "
    "you approve each message. Mail and passwords stay on your device. This is "
    "a guided migration utility — not an unattended login changer and not a "
    "bank autofill tool."
)

LIMITS = {"title": 30, "shortDescription": 80, "fullDescription": 4000}
GRAPHIC_SIZES = {"icon": (512, 512), "featureGraphic": (1024, 500)}
SHOT_ORDER = (
    "start.png",
    "setup.png",
    "mailbox.png",
    "run.png",
    "people.png",
    "account.png",
    "purchase.png",
)

HERE = os.path.dirname(os.path.abspath(__file__))
GRAPHICS_DIR = os.path.join(HERE, "graphics")
SHOTS_ROOT = os.path.join(HERE, "screenshots")
GRAPHICS = {
    "icon": os.path.join(GRAPHICS_DIR, "icon-512.png"),
    "featureGraphic": os.path.join(GRAPHICS_DIR, "feature-graphic-1024x500.png"),
}
SHOT_TYPES = {
    "phoneScreenshots": os.path.join(SHOTS_ROOT, "phone", "en"),
    "sevenInchScreenshots": os.path.join(SHOTS_ROOT, "seven-inch", "en"),
    "tenInchScreenshots": os.path.join(SHOTS_ROOT, "ten-inch", "en"),
}


def default_key_path() -> str:
    base = os.environ.get("LOCALAPPDATA") or os.path.expanduser("~/.config")
    return os.path.join(base, "easypost", "play-ci.json")


def credentials() -> dict:
    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    if not raw and os.path.exists(default_key_path()):
        raw = default_key_path()
    if not raw:
        sys.exit(
            "No credential. Set PLAY_SERVICE_ACCOUNT_JSON, or put the key at "
            f"{default_key_path()}."
        )
    if not raw.startswith("{"):
        raw = open(raw, encoding="utf-8").read()
    return json.loads(raw)


def access_token(info: dict) -> str:
    now = int(time.time())
    assertion = jwt.encode(
        {
            "iss": info["client_email"],
            "scope": SCOPE,
            "aud": info.get("token_uri", TOKEN_URL),
            "iat": now - 60,
            "exp": now + 3540,
        },
        info["private_key"],
        algorithm="RS256",
    )
    r = requests.post(
        info.get("token_uri", TOKEN_URL),
        data={
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        },
        timeout=60,
    )
    if r.status_code >= 400:
        sys.exit(f"token exchange failed: {r.status_code}\n{r.text[:1000]}")
    return r.json()["access_token"]


def shot_paths(folder: str) -> list[str]:
    missing = [
        name for name in SHOT_ORDER if not os.path.exists(os.path.join(folder, name))
    ]
    if missing:
        sys.exit(f"{folder} is missing screenshots: {', '.join(missing)}")
    return [os.path.join(folder, name) for name in SHOT_ORDER]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--plan", action="store_true")
    args = ap.parse_args()

    over = False
    for field, value in (
        ("title", TITLE),
        ("shortDescription", SHORT),
        ("fullDescription", FULL),
    ):
        cap = LIMITS[field]
        state = "OK" if len(value) <= cap else "OVER"
        print(f"{field:<17} {len(value):4d}/{cap:<5d} {state}")
        over |= len(value) > cap
    if over:
        sys.exit("something is over Play's limit")

    from PIL import Image

    for kind, path in GRAPHICS.items():
        if not os.path.exists(path):
            sys.exit(f"{kind}: no file at {path}")
        with Image.open(path) as im:
            size, mode = im.size, im.mode
        want = GRAPHIC_SIZES[kind]
        if size != want:
            sys.exit(f"{kind} is {size[0]}x{size[1]}, Play wants {want[0]}x{want[1]}")
        if mode not in ("RGB", "P"):
            if kind == "featureGraphic":
                sys.exit(
                    f"{kind} is mode {mode}; Play renders alpha on an unknown background"
                )
        print(f"{kind:<17}  OK  {os.path.basename(path)} ({mode})")

    all_shots: dict[str, list[str]] = {}
    for kind, folder in SHOT_TYPES.items():
        if not os.path.isdir(folder):
            sys.exit(f"no screenshots at {folder}")
        paths = shot_paths(folder)
        all_shots[kind] = paths
        print(f"{kind:<17} {len(paths):4d}  {', '.join(os.path.basename(p) for p in paths)}")
        if kind == "phoneScreenshots" and len(paths) < 2:
            sys.exit("Play requires at least two phone screenshots")

    if not args.apply:
        print(f"\n--- short ---\n{SHORT}")
        print(f"\n--- full ---\n{FULL}")
        print("\n[plan] nothing sent. Re-run with --apply.")
        return 0

    h = {"Authorization": "Bearer " + access_token(credentials())}
    edit = requests.post(
        f"{BASE}/applications/{PACKAGE}/edits", headers=h, timeout=60
    ).json()["id"]
    print(f"\nedit {edit}")

    def check(r, what):
        if r.status_code >= 400:
            requests.delete(
                f"{BASE}/applications/{PACKAGE}/edits/{edit}",
                headers=h,
                timeout=60,
            )
            sys.exit(f"{what} failed: {r.status_code}\n{r.text[:1200]}")
        return r.json() if r.content else {}

    check(
        requests.put(
            f"{BASE}/applications/{PACKAGE}/edits/{edit}/listings/{LANGUAGE}",
            headers={**h, "Content-Type": "application/json"},
            json={
                "language": LANGUAGE,
                "title": TITLE,
                "shortDescription": SHORT,
                "fullDescription": FULL,
            },
            timeout=120,
        ),
        "listing",
    )
    print(f"  listing {LANGUAGE} written")

    check(
        requests.put(
            f"{BASE}/applications/{PACKAGE}/edits/{edit}/details",
            headers={**h, "Content-Type": "application/json"},
            json={
                "defaultLanguage": LANGUAGE,
                "contactEmail": CONTACT_EMAIL,
                "contactWebsite": CONTACT_WEBSITE,
            },
            timeout=120,
        ),
        "details",
    )
    print("  contact details written")

    for kind, paths in all_shots.items():
        check(
            requests.delete(
                f"{BASE}/applications/{PACKAGE}/edits/{edit}/listings/{LANGUAGE}/{kind}",
                headers=h,
                timeout=120,
            ),
            f"clear {kind}",
        )
        for path in paths:
            with open(path, "rb") as fh:
                check(
                    requests.post(
                        f"{UPLOAD}/applications/{PACKAGE}/edits/{edit}/listings/{LANGUAGE}/{kind}",
                        headers=h,
                        params={"uploadType": "media"},
                        data=fh.read(),
                        timeout=300,
                    ),
                    os.path.basename(path),
                )
            print(f"  uploaded {os.path.basename(path)} ({kind})")

    for kind, path in GRAPHICS.items():
        check(
            requests.delete(
                f"{BASE}/applications/{PACKAGE}/edits/{edit}/listings/{LANGUAGE}/{kind}",
                headers=h,
                timeout=120,
            ),
            f"clear {kind}",
        )
        with open(path, "rb") as fh:
            check(
                requests.post(
                    f"{UPLOAD}/applications/{PACKAGE}/edits/{edit}/listings/{LANGUAGE}/{kind}",
                    headers=h,
                    params={"uploadType": "media"},
                    data=fh.read(),
                    timeout=300,
                ),
                kind,
            )
        print(f"  uploaded {os.path.basename(path)} ({kind})")

    check(
        requests.post(
            f"{BASE}/applications/{PACKAGE}/edits/{edit}:commit",
            headers=h,
            timeout=120,
        ),
        "commit",
    )
    print("\ncommitted.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
