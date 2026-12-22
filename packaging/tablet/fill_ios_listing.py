"""Fill iOS (iPad) App Store Connect listing on the shared ASC app.

Does not Submit for Review. Does not touch the MAC_OS version.
Reuses packaging/mas/listings.json copy (store-honest).

  py packaging/tablet/fill_ios_listing.py
"""

from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from review_notes import ios_notes

APP = "6848817079"
# IOS platform version 2.1.0. Do not write listing fields onto 1.0 or 2.0.0.
VERSION = "d5e2b866-0a4b-4820-a34c-162d48711f9e"
# Editable appInfo for the in-flight 2.1.0 (DEVELOPER_REJECTED Mac / new iOS).
# Do not PATCH the READY_FOR_SALE appInfo.
APP_INFO = "2600f3d1-d758-45a6-8a0b-2d57e674f087"
IAP = "6849589609"
HERE = Path(__file__).resolve().parent
LISTINGS = HERE.parent / "mas" / "listings.json"
WHATS_NEW = HERE.parent / "mas" / "whats_new.json"
KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)
KEY_ID = os.environ.get("ASC_KEY_ID", "4CU796U485")
ISSUER = os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b")

LIMITS = {
    "name": 30,
    "subtitle": 30,
    "promotionalText": 170,
    "keywords": 100,
    "description": 4000,
}

REVIEW = {
    "contactFirstName": "Spencer",
    "contactLastName": "Fields",
    "contactEmail": "Apps@spencerfields.com",
    "contactPhone": "+44 20 8132 5790",
    "demoAccountRequired": False,
    "notes": ios_notes(),
}

_tok = {"v": None, "exp": 0}


def token() -> str:
    import jwt

    now = int(time.time())
    if _tok["v"] is None or now > _tok["exp"] - 120:
        _tok["v"] = jwt.encode(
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
        _tok["exp"] = now + 1140
    return _tok["v"]


def call(method: str, path: str, body=None, version: str = "v1", _retry: bool = True):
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
        with urllib.request.urlopen(req, timeout=90) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        if e.code == 401 and _retry:
            _tok["v"] = None
            time.sleep(2)
            return call(method, path, body, version, False)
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


def clip(value: str | None, cap: int) -> str | None:
    if value is None:
        return None
    value = value.strip()
    return value if len(value) <= cap else value[:cap]


def push_info(locale: str, listing: dict, info_by_locale: dict) -> bool:
    info_attrs = {
        "name": clip(listing.get("name") or "I've Moved", LIMITS["name"]),
        "subtitle": clip(listing.get("subtitle"), LIMITS["subtitle"]),
        "privacyPolicyUrl": listing.get("privacyPolicyUrl"),
    }
    existing = info_by_locale.get(locale)
    if existing:
        st, d = call(
            "PATCH",
            f"appInfoLocalizations/{existing['id']}",
            {
                "data": {
                    "type": "appInfoLocalizations",
                    "id": existing["id"],
                    "attributes": info_attrs,
                }
            },
        )
    else:
        st, d = call(
            "POST",
            "appInfoLocalizations",
            {
                "data": {
                    "type": "appInfoLocalizations",
                    "attributes": {**info_attrs, "locale": locale},
                    "relationships": {
                        "appInfo": {
                            "data": {"type": "appInfos", "id": APP_INFO}
                        }
                    },
                }
            },
        )
    if st not in (200, 201):
        print(f"  info {locale}: {st} {errs(d)}")
        return False
    return True


def push_locale(
    locale: str, listing: dict, locs_by_locale: dict, whats_new: dict
) -> bool:
    description = clip(listing.get("description"), LIMITS["description"])
    keywords = clip(listing.get("keywords"), LIMITS["keywords"])
    promo = clip(listing.get("promotionalText") or None, LIMITS["promotionalText"])
    support = listing.get("supportUrl")
    marketing = listing.get("marketingUrl")

    ver_attrs = {
        "description": description,
        "keywords": keywords,
        "promotionalText": promo,
        "supportUrl": support,
        "marketingUrl": marketing,
        "whatsNew": whats_new.get(locale) or whats_new.get("en-GB"),
    }
    existing = locs_by_locale.get(locale)
    if existing:
        st, d = call(
            "PATCH",
            f"appStoreVersionLocalizations/{existing['id']}",
            {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "id": existing["id"],
                    "attributes": ver_attrs,
                }
            },
        )
    else:
        st, d = call(
            "POST",
            "appStoreVersionLocalizations",
            {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "attributes": {**ver_attrs, "locale": locale},
                    "relationships": {
                        "appStoreVersion": {
                            "data": {
                                "type": "appStoreVersions",
                                "id": VERSION,
                            }
                        }
                    },
                }
            },
        )
    if st not in (200, 201):
        print(f"  version {locale}: {st} {errs(d)}")
        return False
    print(f"  {locale}: ok")
    return True


def main() -> int:
    print(f"IOS version {VERSION} on app {APP} (IAP {IAP} shared)")
    print("copyright / usesIdfa / releaseType")
    st, d = call(
        "PATCH",
        f"appStoreVersions/{VERSION}",
        {
            "data": {
                "type": "appStoreVersions",
                "id": VERSION,
                "attributes": {
                    "copyright": "2026 Spencer Fields",
                    "usesIdfa": False,
                    "releaseType": "AFTER_APPROVAL",
                },
            }
        },
    )
    print(f"  -> {st} {errs(d) if st >= 400 else ''}")

    print("review details (iPad notes)")
    st, cur = call("GET", f"appStoreVersions/{VERSION}/appStoreReviewDetail")
    if st == 200 and cur.get("data"):
        rid = cur["data"]["id"]
        st, d = call(
            "PATCH",
            f"appStoreReviewDetails/{rid}",
            {
                "data": {
                    "type": "appStoreReviewDetails",
                    "id": rid,
                    "attributes": REVIEW,
                }
            },
        )
    else:
        st, d = call(
            "POST",
            "appStoreReviewDetails",
            {
                "data": {
                    "type": "appStoreReviewDetails",
                    "attributes": REVIEW,
                    "relationships": {
                        "appStoreVersion": {
                            "data": {
                                "type": "appStoreVersions",
                                "id": VERSION,
                            }
                        }
                    },
                }
            },
        )
    print(f"  -> {st} {errs(d) if st >= 400 else ''}")

    global APP_INFO
    st, infos_root = call("GET", f"apps/{APP}/appInfos")
    if st == 200:
        editable = [
            row
            for row in (infos_root.get("data") or [])
            if (row.get("attributes") or {}).get("appStoreState")
            not in ("READY_FOR_SALE",)
        ]
        if editable:
            APP_INFO = editable[0]["id"]
            print(
                "appInfo",
                APP_INFO,
                (editable[0].get("attributes") or {}).get("appStoreState"),
            )

    listings = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    if "en-GB" not in listings and "en-US" in listings:
        listings = {"en-GB": listings["en-US"], **listings}
    whats_new = (
        json.loads(WHATS_NEW.read_text(encoding="utf-8")) if WHATS_NEW.is_file() else {}
    )
    if "en-GB" not in whats_new and "en-US" in whats_new:
        whats_new["en-GB"] = whats_new["en-US"]

    st, infos = call("GET", f"appInfos/{APP_INFO}/appInfoLocalizations?limit=200")
    if st != 200:
        print(f"list info locs {st} {errs(infos)}")
        return 1
    info_by_locale = {
        (l.get("attributes") or {}).get("locale"): l
        for l in (infos.get("data") or [])
    }

    st, locs = call(
        "GET",
        f"appStoreVersions/{VERSION}/appStoreVersionLocalizations?limit=200",
    )
    if st != 200:
        print(f"list locs {st} {errs(locs)}")
        return 1
    locs_by_locale = {
        (l.get("attributes") or {}).get("locale"): l for l in (locs.get("data") or [])
    }

    ok = 0
    for locale, listing in listings.items():
        info_ok = push_info(locale, listing, info_by_locale)
        ver_ok = push_locale(locale, listing, locs_by_locale, whats_new)
        if info_ok and ver_ok:
            ok += 1
    print(f"{ok}/{len(listings)} locales")
    print(
        "Screenshots still needed: APP_IPAD_PRO_3GEN_129 "
        "(2064x2752 or 2048x2732 portrait; landscape swapped). "
        "Do not reuse Mac APP_DESKTOP shots. Age rating / privacy "
        f"policy live on shared appInfo {APP_INFO} (FOUR_PLUS; "
        "https://ivemoved.spencerfields.com/privacy.html)."
    )
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
