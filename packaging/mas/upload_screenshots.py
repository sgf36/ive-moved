"""Upload Mac-rendered APP_DESKTOP screenshots to the en-GB listing.

The PNGs must come from the GitHub `screenshots` job (macos-latest), not
from a Windows render — reviewers see the fonts. Apple size: 1440×900.

  gh run download <id> -R sgf36/ive-moved -n mas-screenshots -D packaging/mas/screenshots
  py packaging/mas/upload_screenshots.py
  py packaging/mas/upload_screenshots.py --replace
"""

from __future__ import annotations

import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

VERSION = "6b86d15e-5551-43cf-afc1-e21d69828b8b"
LOCALE = "en-GB"
DISPLAY_TYPE = "APP_DESKTOP"
EXPECTED = (1440, 900)
ORDER = ["start", "mailbox", "account", "run", "purchase"]
HERE = Path(__file__).resolve().parent
SRC = HERE / "screenshots" / "en"
KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)
KEY_ID = os.environ.get("ASC_KEY_ID", "4CU796U485")
ISSUER = os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b")


def token() -> str:
    import jwt

    now = int(time.time())
    return jwt.encode(
        {
            "iss": ISSUER,
            "iat": now - 60,
            "exp": now + 1140,
            "aud": "appstoreconnect-v1",
        },
        KEY_PATH.read_text(),
        algorithm="ES256",
        headers={"kid": KEY_ID, "typ": "JWT"},
    )


def call(method: str, path: str, body=None):
    req = urllib.request.Request(
        f"https://api.appstoreconnect.apple.com/v1/{path.lstrip('/')}",
        method=method,
        headers={
            "Authorization": f"Bearer {token()}",
            "Content-Type": "application/json",
        },
        data=json.dumps(body).encode() if body is not None else None,
    )
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, {"_raw": raw[:400]}


def errs(d) -> str:
    out = []
    for e in (d or {}).get("errors", []):
        bit = e.get("detail") or e.get("title") or ""
        src = (e.get("source") or {}).get("pointer") or ""
        out.append(f"{bit}{f'  [{src}]' if src else ''}")
    return "; ".join(out) or json.dumps(d)[:400]


def upload_one(set_id: str, path: Path) -> tuple[bool, str]:
    data = path.read_bytes()
    st, d = call(
        "POST",
        "appScreenshots",
        {
            "data": {
                "type": "appScreenshots",
                "attributes": {"fileName": path.name, "fileSize": len(data)},
                "relationships": {
                    "appScreenshotSet": {
                        "data": {"type": "appScreenshotSets", "id": set_id}
                    }
                },
            }
        },
    )
    if st != 201:
        return False, f"reserve failed {st}: {errs(d)}"
    shot_id = d["data"]["id"]
    for op in d["data"]["attributes"]["uploadOperations"]:
        chunk = data[op["offset"] : op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], method=op["method"], data=chunk)
        for h in op["requestHeaders"]:
            req.add_header(h["name"], h["value"])
        try:
            urllib.request.urlopen(req, timeout=300).read()
        except urllib.error.HTTPError as exc:
            return False, f"chunk PUT failed {exc.code}"
    st, d = call(
        "PATCH",
        f"appScreenshots/{shot_id}",
        {
            "data": {
                "type": "appScreenshots",
                "id": shot_id,
                "attributes": {
                    "uploaded": True,
                    "sourceFileChecksum": hashlib.md5(data).hexdigest(),
                },
            }
        },
    )
    if st != 200:
        return False, f"commit failed {st}: {errs(d)}"
    for _ in range(40):
        st, d = call("GET", f"appScreenshots/{shot_id}")
        state = ((d.get("data") or {}).get("attributes") or {}).get(
            "assetDeliveryState"
        ) or {}
        if state.get("state") == "COMPLETE":
            return True, "COMPLETE"
        if state.get("errors"):
            return False, json.dumps(state["errors"])[:300]
        time.sleep(3)
    return False, "still not COMPLETE after two minutes"


def main() -> int:
    replace = "--replace" in sys.argv
    files = [SRC / f"{n}.png" for n in ORDER]
    missing = [p.name for p in files if not p.exists()]
    if missing:
        raise SystemExit(f"missing: {', '.join(missing)} — download the CI artifact first")

    from PIL import Image

    wrong = [f"{p.name} is {Image.open(p).size}" for p in files if Image.open(p).size != EXPECTED]
    if wrong:
        raise SystemExit(
            "Apple requires every image in a set to be "
            f"{EXPECTED[0]}x{EXPECTED[1]}:\n  " + "\n  ".join(wrong)
        )

    st, loc = call(
        "GET",
        f"appStoreVersions/{VERSION}/appStoreVersionLocalizations?limit=200",
    )
    if st != 200:
        raise SystemExit(f"localizations {st}: {errs(loc)}")
    row = next(
        (l for l in loc.get("data") or [] if l["attributes"].get("locale") == LOCALE),
        None,
    )
    if not row:
        raise SystemExit(f"no {LOCALE} version localization")
    lid = row["id"]
    print(f"locale {LOCALE} {lid}")

    st, sets = call("GET", f"appStoreVersionLocalizations/{lid}/appScreenshotSets")
    existing = [
        s
        for s in sets.get("data", [])
        if s["attributes"].get("screenshotDisplayType") == DISPLAY_TYPE
    ]
    if existing:
        set_id = existing[0]["id"]
        st, shots = call("GET", f"appScreenshotSets/{set_id}/appScreenshots")
        have = shots.get("data") or []
        if replace:
            for shot in have:
                st2, _ = call("DELETE", f"appScreenshots/{shot['id']}")
                if st2 not in (204, 200):
                    raise SystemExit(f"could not delete {shot['id']} -> {st2}")
            print(f"removed {len(have)} existing screenshot(s) from set {set_id}")
        elif len(have) >= len(files):
            print(f"set already holds {len(have)} screenshot(s) — nothing to do.")
            print("Pass --replace to swap them for the ones in", SRC)
            return 0
        else:
            print(f"reusing set {set_id} ({len(have)} already there)")
    else:
        st, d = call(
            "POST",
            "appScreenshotSets",
            {
                "data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": DISPLAY_TYPE},
                    "relationships": {
                        "appStoreVersionLocalization": {
                            "data": {
                                "type": "appStoreVersionLocalizations",
                                "id": lid,
                            }
                        }
                    },
                }
            },
        )
        if st != 201:
            raise SystemExit(f"creating the set -> {st}: {errs(d)}")
        set_id = d["data"]["id"]
        print(f"created set {set_id}")

    ok = 0
    for p in files:
        print(f"  {p.name:<22} ", end="", flush=True)
        good, why = upload_one(set_id, p)
        print(why)
        ok += int(good)
    print(f"\n{ok}/{len(files)} uploaded")
    return 0 if ok == len(files) else 1


if __name__ == "__main__":
    raise SystemExit(main())
