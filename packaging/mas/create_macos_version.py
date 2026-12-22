"""Create the next App Store version. Does not submit for review.

iOS 2.0.0 is READY_FOR_SALE. This opens PREPARE_FOR_SUBMISSION for 2.1.0.
Do not attach a 2.1 binary to version 1.0 or 2.0.0.

  py packaging/mas/create_macos_version.py IOS
  py packaging/mas/create_macos_version.py MAC_OS
"""

from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

APP = "6848817079"
PLATFORM = sys.argv[1] if len(sys.argv) > 1 else "MAC_OS"
if PLATFORM not in ("MAC_OS", "IOS"):
    raise SystemExit("platform must be IOS or MAC_OS")
WANT = "2.1.0"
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


def main() -> int:
    st, d = call("GET", f"apps/{APP}/appStoreVersions?limit=50&filter[platform]={PLATFORM}")
    if st != 200:
        raise SystemExit(f"list versions {st}: {errs(d)}")
    existing = None
    print(f"existing {PLATFORM} versions:")
    for row in d.get("data") or []:
        a = row.get("attributes") or {}
        print(f"  {a.get('versionString')}  {a.get('appStoreState')}  {row.get('id')}")
        if a.get("versionString") == WANT:
            existing = row
    if existing:
        print(f"already have {WANT}: {existing['id']}")
        print(existing["attributes"].get("appStoreState"))
        return 0

    st, d = call(
        "POST",
        "appStoreVersions",
        {
            "data": {
                "type": "appStoreVersions",
                "attributes": {
                    "platform": PLATFORM,
                    "versionString": WANT,
                    "copyright": "2026 Spencer Fields",
                    "releaseType": "AFTER_APPROVAL",
                },
                "relationships": {
                    "app": {"data": {"type": "apps", "id": APP}}
                },
            }
        },
    )
    if st not in (200, 201):
        raise SystemExit(f"create {WANT} {st}: {errs(d)}")
    row = d["data"]
    print(f"created {WANT} {row['id']} {row['attributes'].get('appStoreState')}")
    print("Do not attach this binary to 1.0 or 2.0.0.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
