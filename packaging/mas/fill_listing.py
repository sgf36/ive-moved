"""Fill App Store Connect listing, age rating, category, and review details.

Does not Submit for Review. Does not mint offer codes.

  py packaging/mas/fill_listing.py
"""

from __future__ import annotations

import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

APP = "6848817079"
VERSION = "6b86d15e-5551-43cf-afc1-e21d69828b8b"
APP_INFO = "1b33fa59-b340-4ffe-b905-2249269e7afe"
IAP = "6849589609"
HERE = Path(__file__).resolve().parent
LISTINGS = HERE / "listings.json"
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

AGE = {
    "advertising": False,
    "alcoholTobaccoOrDrugUseOrReferences": "NONE",
    "contests": "NONE",
    "gambling": False,
    "gamblingSimulated": "NONE",
    "gunsOrOtherWeapons": "NONE",
    "healthOrWellnessTopics": False,
    "lootBox": False,
    "medicalOrTreatmentInformation": "NONE",
    "messagingAndChat": False,
    "parentalControls": False,
    "profanityOrCrudeHumor": "NONE",
    "ageAssurance": False,
    "sexualContentGraphicAndNudity": "NONE",
    "sexualContentOrNudity": "NONE",
    "socialMedia": False,
    "horrorOrFearThemes": "NONE",
    "matureOrSuggestiveThemes": "NONE",
    "unrestrictedWebAccess": False,
    "userGeneratedContent": False,
    "violenceCartoonOrFantasy": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    "violenceRealistic": "NONE",
}

REVIEW = {
    "contactFirstName": "Spencer",
    "contactLastName": "Fields",
    "contactEmail": "Apps@spencerfields.com",
    "contactPhone": "+44 20 8132 5790",
    "demoAccountRequired": False,
    "notes": (
        "I've Moved is a Mac App Store guided email-migration utility. "
        "Connecting a mailbox and viewing an inventory of senders is free. "
        "The in-app purchase com.ivemoved.app.run unlocks a 90-day guided run "
        "for one old address: open change-email pages, track outcomes, and "
        "draft notices the user approves. The app does not log into banks, "
        "does not change passwords unattended, and does not send mail without "
        "explicit consent. AI is bring-your-own-key. Sandbox: no demo account "
        "is required to see the free inventory path."
    ),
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


def push_locale(locale: str, listing: dict) -> bool:
    name = clip(listing.get("name") or "I've Moved", LIMITS["name"])
    subtitle = clip(listing.get("subtitle"), LIMITS["subtitle"])
    privacy = listing.get("privacyPolicyUrl")
    description = clip(listing.get("description"), LIMITS["description"])
    keywords = clip(listing.get("keywords"), LIMITS["keywords"])
    promo = clip(listing.get("promotionalText") or None, LIMITS["promotionalText"])
    support = listing.get("supportUrl")
    marketing = listing.get("marketingUrl")

    st, locs = call(
        "GET", f"appInfos/{APP_INFO}/appInfoLocalizations?limit=200"
    )
    existing = next(
        (
            l
            for l in (locs.get("data") or [])
            if l["attributes"].get("locale") == locale
        ),
        None,
    )
    info_attrs = {
        "name": name,
        "subtitle": subtitle,
        "privacyPolicyUrl": privacy,
    }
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

    st, locs = call(
        "GET",
        f"appStoreVersions/{VERSION}/appStoreVersionLocalizations?limit=200",
    )
    existing = next(
        (
            l
            for l in (locs.get("data") or [])
            if l["attributes"].get("locale") == locale
        ),
        None,
    )
    ver_attrs = {
        "description": description,
        "keywords": keywords,
        "promotionalText": promo,
        "supportUrl": support,
        "marketingUrl": marketing,
    }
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
    print("category UTILITIES")
    st, d = call(
        "PATCH",
        f"appInfos/{APP_INFO}",
        {
            "data": {
                "type": "appInfos",
                "id": APP_INFO,
                "relationships": {
                    "primaryCategory": {
                        "data": {"type": "appCategories", "id": "UTILITIES"}
                    }
                },
            }
        },
    )
    print(f"  -> {st} {errs(d) if st >= 400 else ''}")

    print("age rating (Dawnlist 4+ shape)")
    st, d = call(
        "PATCH",
        f"ageRatingDeclarations/{APP_INFO}",
        {
            "data": {
                "type": "ageRatingDeclarations",
                "id": APP_INFO,
                "attributes": AGE,
            }
        },
    )
    print(f"  -> {st} {errs(d) if st >= 400 else ''}")

    print("copyright / usesIdfa")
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

    print("content rights")
    st, d = call(
        "PATCH",
        f"apps/{APP}",
        {
            "data": {
                "type": "apps",
                "id": APP,
                "attributes": {
                    "contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"
                },
            }
        },
    )
    print(f"  -> {st} {errs(d) if st >= 400 else ''}")

    print("review details")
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

    listings = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    # Primary locale is en-GB; listings.json stores English as en-US.
    if "en-GB" not in listings and "en-US" in listings:
        listings = {"en-GB": listings["en-US"], **listings}

    ok = 0
    for locale, listing in listings.items():
        if push_locale(locale, listing):
            ok += 1
    print(f"{ok}/{len(listings)} locales")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
