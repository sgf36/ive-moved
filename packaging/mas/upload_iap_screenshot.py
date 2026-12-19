"""Upload the purchase-stage PNG as the IAP App Review screenshot."""

from __future__ import annotations

import hashlib
import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

IAP = "6849589609"
SHOT = Path(__file__).resolve().parent / "screenshots" / "en" / "purchase.png"
KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)


def token() -> str:
    import jwt

    now = int(time.time())
    return jwt.encode(
        {
            "iss": os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b"),
            "iat": now - 60,
            "exp": now + 1140,
            "aud": "appstoreconnect-v1",
        },
        KEY_PATH.read_text(),
        algorithm="ES256",
        headers={"kid": os.environ.get("ASC_KEY_ID", "4CU796U485"), "typ": "JWT"},
    )


def call(method: str, path: str, body=None, version: str = "v1"):
    req = urllib.request.Request(
        f"https://api.appstoreconnect.apple.com/{version}/{path.lstrip('/')}",
        method=method,
        headers={
            "Authorization": f"Bearer {token()}",
            "Content-Type": "application/json",
        },
        data=json.dumps(body).encode() if body is not None else None,
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, {"_raw": raw[:400]}


def errs(d) -> str:
    return "; ".join(
        f"{x.get('detail') or x.get('title')}" for x in d.get("errors", [])
    ) or str(d)[:300]


def main() -> int:
    if not SHOT.exists():
        raise SystemExit(f"missing {SHOT}")
    data = SHOT.read_bytes()
    print(f"{SHOT} {len(data)} bytes")
    st, cur = call(
        "GET", f"inAppPurchases/{IAP}/appStoreReviewScreenshot", version="v2"
    )
    if st == 200 and cur.get("data"):
        call("DELETE", f"inAppPurchaseAppStoreReviewScreenshots/{cur['data']['id']}")
        print("removed existing")
    st, d = call(
        "POST",
        "inAppPurchaseAppStoreReviewScreenshots",
        {
            "data": {
                "type": "inAppPurchaseAppStoreReviewScreenshots",
                "attributes": {"fileName": SHOT.name, "fileSize": len(data)},
                "relationships": {
                    "inAppPurchaseV2": {
                        "data": {"type": "inAppPurchases", "id": IAP}
                    }
                },
            }
        },
    )
    if st != 201:
        raise SystemExit(f"reserve {st}: {errs(d)}")
    shot_id = d["data"]["id"]
    for op in d["data"]["attributes"]["uploadOperations"]:
        chunk = data[op["offset"] : op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], method=op["method"], data=chunk)
        for h in op["requestHeaders"]:
            req.add_header(h["name"], h["value"])
        urllib.request.urlopen(req, timeout=300).read()
    st, d = call(
        "PATCH",
        f"inAppPurchaseAppStoreReviewScreenshots/{shot_id}",
        {
            "data": {
                "type": "inAppPurchaseAppStoreReviewScreenshots",
                "id": shot_id,
                "attributes": {
                    "uploaded": True,
                    "sourceFileChecksum": hashlib.md5(data).hexdigest(),
                },
            }
        },
    )
    if st != 200:
        raise SystemExit(f"commit {st}: {errs(d)}")
    for _ in range(40):
        st, d = call("GET", f"inAppPurchaseAppStoreReviewScreenshots/{shot_id}")
        state = (
            (d.get("data") or {}).get("attributes") or {}
        ).get("assetDeliveryState") or {}
        print("state", state.get("state"))
        if state.get("state") == "COMPLETE":
            st, iap = call("GET", f"inAppPurchases/{IAP}", version="v2")
            print("iap", (iap.get("data") or {}).get("attributes", {}).get("state"))
            return 0
        if state.get("errors"):
            raise SystemExit(json.dumps(state["errors"])[:400])
        time.sleep(3)
    raise SystemExit("never COMPLETE")


if __name__ == "__main__":
    raise SystemExit(main())
