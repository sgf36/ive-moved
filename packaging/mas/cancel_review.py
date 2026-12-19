"""Cancel WAITING_FOR_REVIEW / IN_REVIEW submissions so 1.0 can take a new build.

Does not delete the version. Does not mint offer codes.

  py packaging/mas/cancel_review.py
"""

from __future__ import annotations

import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

APP = "6848817079"
KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)
KEY_ID = os.environ.get("ASC_KEY_ID", "4CU796U485")
ISSUER = os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b")
OPEN = ("READY_FOR_REVIEW", "WAITING_FOR_REVIEW", "IN_REVIEW")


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
    st, d = call(
        "GET",
        f"reviewSubmissions?filter[app]={APP}&limit=20",
    )
    if st != 200:
        raise SystemExit(f"list submissions {st}: {errs(d)}")
    rows = d.get("data") or []
    if not rows:
        print("no review submissions")
    failed = 0
    for row in rows:
        a = row.get("attributes") or {}
        sid = row["id"]
        state = a.get("state")
        platform = a.get("platform")
        print(f"{platform} {sid} {state}")
        if state not in OPEN:
            continue
        st, out = call(
            "PATCH",
            f"reviewSubmissions/{sid}",
            {
                "data": {
                    "type": "reviewSubmissions",
                    "id": sid,
                    "attributes": {"canceled": True},
                }
            },
        )
        print(f"  cancel -> {st} {errs(out) if st >= 400 else (out.get('data') or {}).get('attributes', {}).get('state')}")
        if st >= 400:
            failed += 1
    st, vers = call("GET", f"apps/{APP}/appStoreVersions?limit=20")
    if st == 200:
        print("versions:")
        for row in vers.get("data") or []:
            a = row.get("attributes") or {}
            print(f"  {a.get('platform')} {a.get('versionString')} {a.get('appStoreState')} {row.get('id')}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
