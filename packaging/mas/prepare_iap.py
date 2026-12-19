"""Create the MAS non-consumable IAP and a free offer-code campaign.

Does not mint production codes (needs Ready for Distribution + Approved IAP).
Does not Submit for Review.

  py packaging/mas/prepare_iap.py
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
PRODUCT_ID = "com.ivemoved.app.run"
REF_NAME = "I've Moved guided run"
DISPLAY_NAME = "I've Moved — guided run"
DISPLAY_DESC = "90-day guided run for one old email address."
OFFER_NAME = "Spencer self-use"
REVIEW_NOTE = (
    "Unlocks a 90-day guided email-migration run for one old address. "
    "Connecting a mailbox and viewing inventory stay free."
)

BASE = "https://api.appstoreconnect.apple.com"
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


def call(method: str, path: str, body=None, version: str = "v1"):
    url = f"{BASE}/{version}/{path.lstrip('/')}"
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
    return "; ".join(out) or json.dumps(d)[:400]


def find_iap():
    st, d = call("GET", f"apps/{APP}/inAppPurchasesV2?limit=50")
    if st != 200:
        sys.exit(f"list IAP -> {st}: {errs(d)}")
    for row in d.get("data", []):
        if row.get("attributes", {}).get("productId") == PRODUCT_ID:
            return row
    return None


def create_iap():
    st, d = call(
        "POST",
        "inAppPurchases",
        {
            "data": {
                "type": "inAppPurchases",
                "attributes": {
                    "name": REF_NAME,
                    "productId": PRODUCT_ID,
                    "inAppPurchaseType": "NON_CONSUMABLE",
                    "reviewNote": REVIEW_NOTE,
                    "familySharable": False,
                },
                "relationships": {
                    "app": {"data": {"type": "apps", "id": APP}},
                },
            }
        },
        version="v2",
    )
    if st not in (200, 201):
        sys.exit(f"create IAP -> {st}: {errs(d)}")
    return d["data"]


def ensure_en_gb(iap_id: str):
    st, d = call(
        "GET", f"inAppPurchases/{iap_id}/inAppPurchaseLocalizations?limit=50"
    )
    if st == 200:
        for row in d.get("data", []):
            if row.get("attributes", {}).get("locale") == "en-GB":
                print(f"  localization en-GB already {row['id']}")
                return
    st, d = call(
        "POST",
        "inAppPurchaseLocalizations",
        {
            "data": {
                "type": "inAppPurchaseLocalizations",
                "attributes": {
                    "locale": "en-GB",
                    "name": DISPLAY_NAME,
                    "description": DISPLAY_DESC,
                },
                "relationships": {
                    "inAppPurchaseV2": {
                        "data": {"type": "inAppPurchases", "id": iap_id}
                    }
                },
            }
        },
    )
    if st not in (200, 201):
        print(f"  localization en-GB -> {st}: {errs(d)}")
        return
    print(f"  localization en-GB {d['data']['id']}")


def list_offers(iap_id: str):
    st, d = call("GET", f"inAppPurchases/{iap_id}/offerCodes?limit=50", version="v2")
    if st != 200:
        print(f"  list offers -> {st}: {errs(d)}")
        return []
    return d.get("data", [])


def territories():
    found, cursor = [], None
    while True:
        path = "territories?limit=200"
        if cursor:
            path += f"&cursor={cursor}"
        st, d = call("GET", path)
        if st != 200:
            sys.exit(f"territories -> {st}: {errs(d)}")
        found += [x["id"] for x in d.get("data", [])]
        nxt = (d.get("links") or {}).get("next") or ""
        cursor = (
            nxt.split("cursor=")[1].split("&")[0] if "cursor=" in nxt else None
        )
        if not cursor:
            return found


def create_offer(iap_id: str):
    ids = territories()
    price_ids = [f"${{iapcode-{i}}}" for i in range(len(ids))]
    included = [
        {
            "type": "inAppPurchaseOfferPrices",
            "id": price_ids[i],
            "relationships": {
                "territory": {"data": {"type": "territories", "id": tid}},
            },
        }
        for i, tid in enumerate(ids)
    ]
    st, d = call(
        "POST",
        "inAppPurchaseOfferCodes",
        {
            "data": {
                "type": "inAppPurchaseOfferCodes",
                "attributes": {
                    "name": OFFER_NAME,
                    "customerEligibilities": [
                        "NON_SPENDER",
                        "ACTIVE_SPENDER",
                        "CHURNED_SPENDER",
                    ],
                },
                "relationships": {
                    "inAppPurchase": {
                        "data": {"type": "inAppPurchases", "id": iap_id}
                    },
                    "prices": {
                        "data": [
                            {"type": "inAppPurchaseOfferPrices", "id": pid}
                            for pid in price_ids
                        ]
                    },
                },
            },
            "included": included,
        },
    )
    if st not in (200, 201):
        print(f"  create offer -> {st}: {errs(d)}")
        return None
    print(f"  offer {d['data']['id']}")
    return d["data"]


def main() -> int:
    print(f"app {APP} product {PRODUCT_ID}")
    iap = find_iap()
    if iap:
        print(f"IAP exists {iap['id']} state={iap['attributes'].get('state')}")
    else:
        iap = create_iap()
        print(f"IAP created {iap['id']} state={iap['attributes'].get('state')}")
    iap_id = iap["id"]
    ensure_en_gb(iap_id)
    offers = list_offers(iap_id)
    existing = next(
        (
            o
            for o in offers
            if o.get("attributes", {}).get("name") == OFFER_NAME
        ),
        None,
    )
    if existing:
        print(f"offer exists {existing['id']}")
    else:
        print(f"creating free offer {OFFER_NAME!r} across {len(territories())} territories")
        create_offer(iap_id)
    print("Did not mint production codes (needs Ready for Distribution).")
    print("Did not Submit for Review.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
