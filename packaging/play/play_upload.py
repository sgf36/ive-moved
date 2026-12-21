#!/usr/bin/env python3
"""Upload an I've Moved App Bundle to a Google Play track.

Same lane as Easy-Post Mobile Companion (`tool/play_upload.py`) and Wren
(`store/play_upload.py`). One Play developer account, one service account.

    py packaging/play/play_upload.py --check
    py packaging/play/play_upload.py --aab build/app/outputs/bundle/release/app-release.aab --draft
    py packaging/play/play_upload.py --aab ... --track production

Default track is `internal`. `--draft` uploads and attaches without rolling
out. Production is allowed after Spencer greens a store cycle. App content
declarations stay Console-only.

Credentials: PLAY_SERVICE_ACCOUNT_JSON, or `%LOCALAPPDATA%\\easypost\\play-ci.json`.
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
TRACKS = ("internal", "alpha", "beta", "production")
DEFAULT_AAB = os.path.join(
    "build", "app", "outputs", "bundle", "release", "app-release.aab"
)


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
            f"{default_key_path()} — same file Easy-Post and Wren use."
        )
    if not raw.startswith("{"):
        if not os.path.exists(raw):
            sys.exit(
                f"PLAY_SERVICE_ACCOUNT_JSON points at {raw}, which does not exist"
            )
        raw = open(raw, encoding="utf-8").read()
    try:
        info = json.loads(raw)
    except json.JSONDecodeError as e:
        sys.exit(f"PLAY_SERVICE_ACCOUNT_JSON is not valid JSON: {e}")
    for field in ("client_email", "private_key", "token_uri"):
        if field not in info:
            sys.exit(f"service account JSON has no {field!r}")
    return info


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


class Play:
    def __init__(self, token: str, package: str):
        self.h = {"Authorization": f"Bearer {token}"}
        self.package = package

    def _check(self, r, what):
        if r.status_code >= 400:
            detail = r.text[:1500]
            if r.status_code == 401:
                detail += (
                    "\n\nThe service account is not authorised. Grant it "
                    "access to this app in Play Console > Users and permissions."
                )
            if r.status_code == 404:
                detail += (
                    f"\n\nNo app {self.package!r} visible to this service "
                    "account."
                )
            sys.exit(f"{what} failed: {r.status_code}\n{detail}")
        return r.json() if r.content else {}

    def new_edit(self) -> str:
        r = requests.post(
            f"{BASE}/applications/{self.package}/edits",
            headers=self.h,
            timeout=120,
        )
        return self._check(r, "creating an edit")["id"]

    def upload_bundle(self, edit: str, path: str) -> int:
        size = os.path.getsize(path)
        print(f"  uploading {os.path.basename(path)} ({size // (1024 * 1024)}MB)")
        with open(path, "rb") as fh:
            r = requests.post(
                f"{UPLOAD}/applications/{self.package}/edits/{edit}/bundles",
                headers={**self.h, "Content-Type": "application/octet-stream"},
                params={"uploadType": "media"},
                data=fh,
                timeout=1800,
            )
        return self._check(r, "uploading the bundle")["versionCode"]

    NOTES_LIMIT = 500

    def set_track(
        self, edit: str, track: str, version_code: int, notes: str | None, draft: bool
    ):
        release = {
            "versionCodes": [str(version_code)],
            "status": "draft" if draft else "completed",
        }
        if notes:
            notes = notes.strip()
            if len(notes) > self.NOTES_LIMIT:
                sys.exit(
                    f"release notes are {len(notes)} characters, over Play's "
                    f"{self.NOTES_LIMIT} limit"
                )
            release["releaseNotes"] = [{"language": "en-GB", "text": notes}]
        r = requests.put(
            f"{BASE}/applications/{self.package}/edits/{edit}/tracks/{track}",
            headers={**self.h, "Content-Type": "application/json"},
            data=json.dumps({"track": track, "releases": [release]}),
            timeout=120,
        )
        return self._check(r, f"assigning to the {track} track")

    def commit(self, edit: str):
        r = requests.post(
            f"{BASE}/applications/{self.package}/edits/{edit}:commit",
            headers=self.h,
            timeout=300,
        )
        return self._check(r, "committing the edit")

    def delete(self, edit: str):
        requests.delete(
            f"{BASE}/applications/{self.package}/edits/{edit}",
            headers=self.h,
            timeout=60,
        )


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--aab", default=DEFAULT_AAB)
    p.add_argument("--track", default="internal", choices=TRACKS)
    p.add_argument("--notes", default=None)
    p.add_argument("--check", action="store_true")
    p.add_argument(
        "--draft",
        action="store_true",
        help="Upload and attach; do not roll out or send for review",
    )
    args = p.parse_args()

    info = credentials()
    print(f"service account: {info['client_email']}")
    play = Play(access_token(info), PACKAGE)

    if args.check:
        edit = play.new_edit()
        print(f"  edit {edit} created and discarded — access confirmed")
        play.delete(edit)
        return 0

    if not os.path.exists(args.aab):
        sys.exit(f"no bundle at {args.aab}")

    edit = play.new_edit()
    print(f"edit {edit}")
    version_code = play.upload_bundle(edit, args.aab)
    print(f"  uploaded, versionCode {version_code}")
    play.set_track(edit, args.track, version_code, args.notes, args.draft)
    print(
        f"  assigned to {args.track}"
        + (" (draft, not rolled out)" if args.draft else "")
    )
    play.commit(edit)
    print("  committed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
