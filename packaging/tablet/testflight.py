"""Get the newest iOS build onto Spencer's iPad via TestFlight.

Uploading a build is not the same as distributing one. A VALID IPA with no
beta group never appears on the device.

  py packaging/tablet/testflight.py
  py packaging/tablet/testflight.py --distribute --wait 40
  py packaging/tablet/testflight.py --distribute --version 33 --wait 40

Does not Submit for App Review.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

APP = "6848817079"
DEFAULT_TESTERS = (
    "fieldsspencer@icloud.com",
    "sgf36@cornell.edu",
)
KEY_PATH = Path(
    os.environ.get(
        "ASC_KEY_PATH",
        r"C:\Users\SpencerFields\OneDrive - Spencer Fields"
        r"\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8",
    )
)
KEY_ID = os.environ.get("ASC_KEY_ID", "4CU796U485")
ISSUER = os.environ.get("ASC_ISSUER_ID", "65aee88f-46c4-4daf-8238-5dc37263d06b")

_tok = {"v": None, "exp": 0}


def token() -> str:
    import jwt

    now = int(time.time())
    if not _tok["v"] or now > _tok["exp"] - 120:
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


def call(method: str, path: str, body=None, _left: int = 3):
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
        if e.code == 401 and _left > 1:
            _tok["v"] = None
            time.sleep(4)
            return call(method, path, body, _left - 1)
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, {"_raw": raw[:400]}


def errs(d) -> str:
    return (
        "; ".join(
            f"{x.get('title')}: {x.get('detail')}" for x in d.get("errors", [])
        )[:400]
        or str(d)[:200]
    )


def ios_builds(limit: int = 12) -> list[dict]:
    st, d = call(
        "GET",
        f"builds?filter[app]={APP}&limit={limit}&sort=-uploadedDate"
        "&fields[builds]=version,processingState,expired,usesNonExemptEncryption",
    )
    rows = d.get("data") or []
    if not rows:
        raise SystemExit(f"could not list builds -> {st}: {errs(d)}")
    ios = []
    for b in rows:
        st2, inc = call("GET", f"builds/{b['id']}/preReleaseVersion")
        plat = ((inc.get("data") or {}).get("attributes") or {}).get("platform")
        if plat == "IOS":
            ios.append(b)
    return ios


def newest_ios(want: str | None):
    builds = ios_builds()
    if want is None:
        return (builds[0] if builds else None), builds
    match = next(
        (b for b in builds if str(b["attributes"]["version"]) == str(want)),
        None,
    )
    return match, builds


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--distribute", action="store_true")
    ap.add_argument("--tester", action="append", default=[])
    ap.add_argument("--version", help="CFBundleVersion, e.g. 33")
    ap.add_argument("--wait", type=int, default=0, help="minutes")
    args = ap.parse_args()
    testers = args.tester or list(DEFAULT_TESTERS)

    deadline = time.time() + args.wait * 60
    build, recent = newest_ios(args.version)
    while build is None and time.time() < deadline:
        print(f"  iOS build {args.version} has not appeared yet, waiting…")
        time.sleep(45)
        build, recent = newest_ios(args.version)
    if build is None:
        print(
            "recent iOS builds: "
            + ", ".join(b["attributes"]["version"] for b in recent)
        )
        raise SystemExit(
            f"iOS build {args.version or '(latest)'} is not on App Store Connect"
        )

    print("recent iOS builds:")
    for b in recent[:8]:
        a = b["attributes"]
        print(
            f"  {a['version']:>4}  {a['processingState']:<10} "
            f"expired={a['expired']}  encryption={a['usesNonExemptEncryption']}"
        )

    bid, attrs = build["id"], build["attributes"]
    version = attrs["version"]
    while attrs["processingState"] == "PROCESSING" and time.time() < deadline:
        print(f"  build {version} still PROCESSING, waiting…")
        time.sleep(45)
        build, _ = newest_ios(version)
        if build is None:
            break
        bid, attrs = build["id"], build["attributes"]
    if attrs["processingState"] != "VALID":
        print(
            f"\nbuild {version} is {attrs['processingState']}, not VALID. "
            "It cannot be distributed yet."
        )
        return 1 if attrs["processingState"] != "PROCESSING" else 0

    if attrs["usesNonExemptEncryption"] is None and args.distribute:
        st, d = call(
            "PATCH",
            f"builds/{bid}",
            {
                "data": {
                    "type": "builds",
                    "id": bid,
                    "attributes": {"usesNonExemptEncryption": False},
                }
            },
        )
        print(
            "export compliance: answered"
            if st == 200
            else f"export compliance FAILED {st}: {errs(d)}"
        )

    st, d = call(
        "GET",
        f"apps/{APP}/betaGroups"
        "?fields[betaGroups]=name,isInternalGroup,publicLinkEnabled",
    )
    groups = d.get("data") or []
    if not groups:
        raise SystemExit(
            f"no beta groups -> {st}: {errs(d)}. Create one in App Store Connect."
        )

    print("\nbeta groups:")
    for g in groups:
        ga = g["attributes"]
        st, t = call(
            "GET",
            f"betaGroups/{g['id']}/betaTesters"
            "?limit=50&fields[betaTesters]=email,state",
        )
        testers_in = t.get("data") or []
        kind = "internal" if ga["isInternalGroup"] else "external"
        print(f"  {ga['name']!r} ({kind}) — {len(testers_in)} testers")
        for x in testers_in:
            print(
                f"      {x['attributes'].get('email')} "
                f"({x['attributes'].get('state')})"
            )
        g["_testers"] = testers_in
        st, bs = call(
            "GET",
            f"betaGroups/{g['id']}/builds?limit=10&fields[builds]=version",
        )
        have = [b["attributes"]["version"] for b in bs.get("data") or []]
        print(f"      builds: {', '.join(have) if have else '(none)'}")
        g["_builds"] = have

    internal = [g for g in groups if g["attributes"]["isInternalGroup"]]
    target = internal[0] if internal else groups[0]

    if not args.distribute:
        print(
            f"\nreport only. To put build {version} on the iPad:\n"
            f"  py packaging/tablet/testflight.py --distribute --version {version}"
        )
        return 0

    for email in testers:
        if any(
            (x.get("attributes") or {}).get("email", "").lower() == email.lower()
            for g in groups
            for x in g["_testers"]
        ):
            print(f"\n{email}: already a tester")
            continue
        print(f"\n{email}: adding to {target['attributes']['name']!r}")
        st, d = call(
            "POST",
            "betaTesters",
            {
                "data": {
                    "type": "betaTesters",
                    "attributes": {"email": email},
                    "relationships": {
                        "betaGroups": {
                            "data": [{"type": "betaGroups", "id": target["id"]}]
                        }
                    },
                }
            },
        )
        print("  added" if st == 201 else f"  FAILED {st}: {errs(d)}")

    if version in target.get("_builds", []):
        print(f"\nbuild {version} is already in {target['attributes']['name']!r}")
    else:
        st, d = call(
            "POST",
            f"betaGroups/{target['id']}/relationships/builds",
            {"data": [{"type": "builds", "id": bid}]},
        )
        print(
            f"\nattaching build {version} to {target['attributes']['name']!r}: "
            + ("done" if st in (201, 204) else f"FAILED {st}: {errs(d)}")
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
