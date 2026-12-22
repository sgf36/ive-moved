"""Upload iPad APP_IPAD_PRO_3GEN_129 screenshots to App Store Connect.

PNGs must come from the GitHub `ipad_screenshots` job (macos-latest), not
a Windows render. Size: 2732×2048 landscape (accepted for 13″ / 12.9″).

Five stages per language:

  gh workflow run Build -R sgf36/ive-moved -f render_ipad_screenshots=true -f screenshots_only=true
  gh run download <id> -R sgf36/ive-moved -D packaging/tablet/screenshots -p "ipad-screenshots-*"
  py packaging/tablet/upload_ipad_screenshots.py --all-locales
  py packaging/tablet/upload_ipad_screenshots.py --all-locales --replace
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

# IOS platform version 2.1.0. Do not replace screenshots on 1.0 or 2.0.0.
VERSION = "d5e2b866-0a4b-4820-a34c-162d48711f9e"
DISPLAY_TYPE = "APP_IPAD_PRO_3GEN_129"
EXPECTED = (2732, 2048)
ORDER = ["start", "setup", "mailbox", "run", "people", "account", "purchase"]
HERE = Path(__file__).resolve().parent
SRC = HERE / "screenshots"
LISTINGS = HERE.parent / "mas" / "listings.json"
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


def listing_map() -> dict[str, dict]:
    listings = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    if "en-GB" not in listings and "en-US" in listings:
        listings = {"en-GB": listings["en-US"], **listings}
    return listings


def pack_key_for(locale: str, listings: dict[str, dict]) -> str:
    row = listings.get(locale)
    if row and row.get("packKey"):
        return row["packKey"]
    if locale.startswith("en"):
        return "en"
    return locale.split("-")[0]


def pack_dir(pack: str) -> Path | None:
    candidates = [
        SRC / pack,
        SRC / f"ipad-screenshots-{pack}",
        HERE / "screenshots" / pack,
    ]
    for folder in candidates:
        if (folder / f"{ORDER[0]}.png").is_file():
            return folder
    return None


def stage_files(folder: Path) -> list[Path]:
    return [folder / f"{name}.png" for name in ORDER]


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


def upload_locale(lid: str, locale: str, files: list[Path], replace: bool) -> int:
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
                    print(f"  {locale}: could not delete {shot['id']} -> {st2}")
                    return 0
            print(f"  {locale}: removed {len(have)} existing screenshot(s)")
        elif len(have) >= len(files):
            print(f"  {locale}: already {len(have)} — skip (pass --replace)")
            return len(files)
        else:
            print(f"  {locale}: reusing set ({len(have)} already there)")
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
            print(f"  {locale}: creating the set -> {st}: {errs(d)}")
            return 0
        set_id = d["data"]["id"]
        print(f"  {locale}: created set {set_id}")

    ok = 0
    for path in files:
        good, why = upload_one(set_id, path)
        print(f"    {path.name:<22} {why}")
        ok += int(good)
    return ok


def main() -> int:
    replace = "--replace" in sys.argv
    all_locales = "--all-locales" in sys.argv or "--all" in sys.argv
    wanted = [a for a in sys.argv[1:] if not a.startswith("-")]

    from PIL import Image

    listings = listing_map()
    st, loc = call(
        "GET",
        f"appStoreVersions/{VERSION}/appStoreVersionLocalizations?limit=200",
    )
    if st != 200:
        raise SystemExit(f"localizations {st}: {errs(loc)}")
    rows = loc.get("data") or []
    if wanted:
        rows = [r for r in rows if r["attributes"].get("locale") in wanted]
    elif not all_locales:
        rows = [r for r in rows if r["attributes"].get("locale") == "en-GB"]
        if not rows:
            raise SystemExit("no en-GB version localization")

    failed = []
    done = 0
    for row in rows:
        locale = row["attributes"].get("locale") or ""
        pack = pack_key_for(locale, listings)
        folder = pack_dir(pack)
        if folder is None:
            failed.append(f"{locale}: no PNGs for pack {pack}")
            continue
        files = stage_files(folder)
        missing = [p.name for p in files if not p.exists()]
        if missing:
            failed.append(f"{locale}: missing {', '.join(missing)} in {folder}")
            continue
        wrong = [
            f"{p.name} is {Image.open(p).size}"
            for p in files
            if Image.open(p).size != EXPECTED
        ]
        if wrong:
            failed.append(f"{locale}: " + "; ".join(wrong))
            continue
        ok = upload_locale(row["id"], locale, files, replace)
        if ok == len(files):
            done += 1
        else:
            failed.append(f"{locale}: {ok}/{len(files)} uploaded")

    print(
        f"\n{done}/{len(rows)} locales have {len(ORDER)} "
        f"{DISPLAY_TYPE} screenshots ({EXPECTED[0]}×{EXPECTED[1]})"
    )
    if failed:
        print("failures:")
        for line in failed:
            print(f"  {line}")
        return 1
    return 0 if done == len(rows) and rows else 1


if __name__ == "__main__":
    raise SystemExit(main())
