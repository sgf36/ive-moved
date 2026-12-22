"""Attach a VALID Mac 2.1.0 build and submit that version plus the IAP.

Does not mint offer codes.

  py packaging/mas/submit_for_review.py --dry-run
  py packaging/mas/submit_for_review.py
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
VERSION = "6b86d15e-5551-43cf-afc1-e21d69828b8b"
IAP = "6849589609"
PLATFORM = "MAC_OS"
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


# 2.1.0 is GitHub run 61+. Do not attach 1.0 builds 34 or 37, or 2.0.0 53/60.
MIN_BUILD = 61


def latest_valid_build() -> dict:
    st, d = call("GET", f"builds?filter[app]={APP}&limit=20&sort=-uploadedDate")
    if st != 200:
        raise SystemExit(f"builds {st}: {errs(d)}")
    valid = []
    for b in d.get("data") or []:
        a = b.get("attributes") or {}
        if a.get("processingState") != "VALID":
            continue
        st2, inc = call("GET", f"builds/{b['id']}/preReleaseVersion")
        pre = ((inc.get("data") or {}).get("attributes") or {})
        plat = pre.get("platform")
        if plat != "MAC_OS":
            continue
        # Build 57 uploaded as 1.0.0 because the Mac plist additions were stale.
        if pre.get("version") != "2.1.0":
            continue
        try:
            n = int(str(a.get("version") or "0"))
        except ValueError:
            continue
        if n >= MIN_BUILD:
            valid.append(b)
    if not valid:
        raise SystemExit(
            f"no VALID macOS build >= {MIN_BUILD} yet — "
            "wait for a VALID Mac 2.1.0 upload (do not attach 34, 37, 53, 57 or 60)"
        )
    return valid[0]


def attach_build(build: dict) -> None:
    bid = build["id"]
    print(f"attach build {build['attributes'].get('version')} {bid}")
    st, d = call(
        "PATCH",
        f"appStoreVersions/{VERSION}",
        {
            "data": {
                "type": "appStoreVersions",
                "id": VERSION,
                "relationships": {
                    "build": {"data": {"type": "builds", "id": bid}}
                },
            }
        },
    )
    if st != 200:
        raise SystemExit(f"attach {st}: {errs(d)}")


IAP_VERSION = "f62fda27-d99b-4a05-b63a-0c009ff6ceb1"


def iap_ready() -> None:
    st, d = call("GET", f"inAppPurchases/{IAP}", version="v2")
    if st != 200:
        raise SystemExit(f"iap {st}: {errs(d)}")
    state = (d.get("data") or {}).get("attributes", {}).get("state")
    print(f"iap {IAP} {state}")
    if state not in ("READY_TO_SUBMIT", "WAITING_FOR_REVIEW", "IN_REVIEW"):
        raise SystemExit(f"IAP is {state}, not READY_TO_SUBMIT")


def iap_version_id() -> str:
    st, d = call(
        "POST",
        "inAppPurchaseVersions",
        {
            "data": {
                "type": "inAppPurchaseVersions",
                "relationships": {
                    "inAppPurchase": {
                        "data": {"type": "inAppPurchases", "id": IAP}
                    }
                },
            }
        },
    )
    if st in (200, 201):
        return d["data"]["id"]
    detail = errs(d)
    if st == 409 and "inflight version with id" in detail:
        marker = "id '"
        start = detail.find(marker)
        if start != -1:
            start += len(marker)
            end = detail.find("'", start)
            if end != -1:
                return detail[start:end]
    if IAP_VERSION:
        return IAP_VERSION
    raise SystemExit(f"iap version {st}: {detail}")


def add_item(sub_id: str, kind: str, type_name: str, ident: str, label: str) -> None:
    body = {
        "data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {
                    "data": {"type": "reviewSubmissions", "id": sub_id}
                },
                kind: {"data": {"type": type_name, "id": ident}},
            },
        }
    }
    for attempt in range(1, 6):
        st, d = call("POST", "reviewSubmissionItems", body)
        if st in (200, 201):
            print(f"add {label} -> {st}")
            return
        msg = (errs(d) or "").lower()
        if st == 409 and ("already" in msg or "inflight" in msg):
            print(f"add {label} -> already there")
            return
        print(f"add {label} -> {st} (attempt {attempt})  {errs(d)}")
        if st < 500:
            raise SystemExit(f"could not add {label}")
        time.sleep(5)
    raise SystemExit(f"could not add {label} after retries")


def submit() -> int:
    iap_ready()
    build = latest_valid_build()
    attach_build(build)

    st, subs = call(
        "GET",
        f"reviewSubmissions?filter[app]={APP}"
        "&filter[state]=READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW&limit=5",
    )
    open_subs = [
        s
        for s in subs.get("data") or []
        if (s.get("attributes") or {}).get("platform") == PLATFORM
    ]
    if open_subs:
        sub_id = open_subs[0]["id"]
        state = (open_subs[0].get("attributes") or {}).get("state")
        print(f"reusing open submission {sub_id} {state}")
        if state in ("WAITING_FOR_REVIEW", "IN_REVIEW"):
            print("already with App Review — not submitting again")
            return 0
    else:
        st, d = call(
            "POST",
            "reviewSubmissions",
            {
                "data": {
                    "type": "reviewSubmissions",
                    "attributes": {"platform": PLATFORM},
                    "relationships": {
                        "app": {"data": {"type": "apps", "id": APP}}
                    },
                }
            },
        )
        if st != 201:
            raise SystemExit(f"create submission {st}: {errs(d)}")
        sub_id = d["data"]["id"]
        print(f"created submission {sub_id}")

    add_item(sub_id, "appStoreVersion", "appStoreVersions", VERSION, "version 2.1.0")
    add_item(
        sub_id,
        "inAppPurchaseVersion",
        "inAppPurchaseVersions",
        iap_version_id(),
        "com.ivemoved.app.run",
    )

    st, got = call("GET", f"reviewSubmissions/{sub_id}/items?limit=20")
    on_it = len(got.get("data") or [])
    print(f"{on_it} item(s) on the submission")
    if on_it < 2:
        raise SystemExit("refusing to submit: Apple holds fewer items than were added")

    st, d = call(
        "PATCH",
        f"reviewSubmissions/{sub_id}",
        {
            "data": {
                "type": "reviewSubmissions",
                "id": sub_id,
                "attributes": {"submitted": True},
            }
        },
    )
    print(f"SUBMIT -> {st}" + ("" if st == 200 else f"  {errs(d)}"))
    if st != 200:
        return 1
    print("state:", (d.get("data") or {}).get("attributes", {}).get("state"))
    return 0


def dry_run() -> int:
    st, v = call("GET", f"appStoreVersions/{VERSION}")
    a = (v.get("data") or {}).get("attributes") or {}
    print(f"version {a.get('versionString')} {a.get('appStoreState')} {a.get('platform')}")
    st, d = call("GET", f"inAppPurchases/{IAP}", version="v2")
    ia = (d.get("data") or {}).get("attributes") or {}
    print(f"iap {ia.get('productId')} {ia.get('state')}")
    st, b = call("GET", f"builds?filter[app]={APP}&limit=10&sort=-uploadedDate")
    builds = b.get("data") or []
    if not builds:
        print("builds: none yet")
    for row in builds[:5]:
        ba = row.get("attributes") or {}
        print(f"  build {ba.get('version')} {ba.get('processingState')} {ba.get('uploadedDate')}")
    return 0


def main() -> int:
    if "--dry-run" in sys.argv:
        return dry_run()
    return submit()


if __name__ == "__main__":
    raise SystemExit(main())
