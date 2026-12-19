"""Create the iOS App Store distribution profile for com.ivemoved.app.

Writes the .mobileprovision locally. Does not set GitHub secrets
(Spencer supplies p12 password / runs gh secret set himself).

  py packaging/tablet/_create_ios_profile.py
"""

from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)
KEY_ID = os.environ.get("ASC_KEY_ID", "4CU796U485")
ISSUER = os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b")
BUNDLE = "NX27K3FUJH"  # com.ivemoved.app UNIVERSAL
# Same Apple Distribution cert MAS / EasyPost mobile use (expires 2027-09-09).
CERT = "4BX6KZ5K6Y"
NAME = "I've Moved iOS"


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
    url = f"https://api.appstoreconnect.apple.com/v1/{path.lstrip('/')}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {token()}")
    if data:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw}


def errs(d) -> str:
    out = []
    for e in (d or {}).get("errors", []):
        bit = e.get("detail") or e.get("title") or ""
        src = (e.get("source") or {}).get("pointer") or ""
        out.append(f"{bit}{f'  [{src}]' if src else ''}")
    return "; ".join(out) or json.dumps(d)[:500]


def main() -> int:
    st, d = call("GET", f"bundleIds/{BUNDLE}/profiles?limit=50")
    print("existing bundle profiles", st, len((d or {}).get("data") or []))
    for row in (d or {}).get("data") or []:
        a = row["attributes"]
        print(
            " ",
            row["id"],
            a.get("name"),
            a.get("profileType"),
            a.get("profileState"),
        )
        if (
            a.get("name") == NAME
            and a.get("profileType") == "IOS_APP_STORE"
            and a.get("profileState") == "ACTIVE"
        ):
            print("already exists", row["id"])
            return 0

    st, d = call(
        "POST",
        "profiles",
        {
            "data": {
                "type": "profiles",
                "attributes": {
                    "name": NAME,
                    "profileType": "IOS_APP_STORE",
                },
                "relationships": {
                    "bundleId": {"data": {"type": "bundleIds", "id": BUNDLE}},
                    "certificates": {
                        "data": [{"type": "certificates", "id": CERT}]
                    },
                },
            }
        },
    )
    print("create", st, errs(d) if st >= 400 else "")
    if st not in (200, 201):
        return 1
    row = d["data"]
    print("id", row["id"])
    print("name", row["attributes"].get("name"))
    print("state", row["attributes"].get("profileState"))
    print("type", row["attributes"].get("profileType"))
    content = row["attributes"].get("profileContent") or ""
    print("profileContent_len", len(content))
    out = Path(
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\IveMoved_iOS.mobileprovision"
    )
    out.write_bytes(base64.b64decode(content))
    print("wrote", out, "bytes", out.stat().st_size)
    print(
        "Next (Spencer): base64 the profile + Apple Distribution .p12 into "
        "GitHub secrets IOS_PROVISION_PROFILE_BASE64 / IOS_P12_BASE64 / "
        "IOS_P12_PASSWORD / IOS_PROVISION_PROFILE_NAME='I've Moved iOS'. "
        "Do not pipe passwords through an agent."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
