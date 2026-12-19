"""Fill I've Moved parent-app Store submission draft (package + all listings).

Uses MSStore CLI credentials from Windows Credential Manager.
Does not commit unless --commit is passed.

  py packaging/submit_app.py --msix packaging/store_app/IveMoved.msix
  py packaging/submit_app.py --msix ... --commit
"""

from __future__ import annotations

import argparse
import io
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

try:
    import win32cred
except ImportError:  # pragma: no cover
    win32cred = None

API = "https://manage.devcenter.microsoft.com/v1.0/my"
TOKEN_ENDPOINT = "https://login.microsoftonline.com/{}/oauth2/token"
TOKEN_RESOURCE = "https://manage.devcenter.microsoft.com"

APP_ID = "9MW1D42X75SR"
DEFAULT_TENANT = "9b52d991-eac1-46ce-a0ee-158ce7579674"
DEFAULT_CLIENT = "27e353d6-8cf3-4340-b995-14344a219491"
CRED_TARGET = f"MicrosoftStoreCli:user={DEFAULT_CLIENT}"

ROOT = Path(__file__).resolve().parents[1]
LISTINGS_PATH = Path(__file__).resolve().parent / "store_app" / "listings.json"
LISTING_EN_FALLBACK = Path(__file__).resolve().parent / "store_app" / "listing_en.json"
SHOTS_DIR = Path(__file__).resolve().parent / "store_app" / "screenshots"
OUT_DIR = Path(__file__).resolve().parent / "store_app"


def _secret() -> str:
    env = os.environ.get("PARTNER_CENTER_CLIENT_SECRET")
    if env:
        return env
    if win32cred is None:
        raise SystemExit("pywin32 required for MSStore credentials")
    cred = win32cred.CredRead(CRED_TARGET, win32cred.CRED_TYPE_GENERIC)
    return cred["CredentialBlob"].decode("utf-16-le").rstrip("\x00")


def get_token() -> str:
    tenant = os.environ.get("PARTNER_CENTER_TENANT_ID") or DEFAULT_TENANT
    client = os.environ.get("PARTNER_CENTER_CLIENT_ID") or DEFAULT_CLIENT
    data = urllib.parse.urlencode(
        {
            "grant_type": "client_credentials",
            "client_id": client,
            "client_secret": _secret(),
            "resource": TOKEN_RESOURCE,
        }
    ).encode()
    with urllib.request.urlopen(
        urllib.request.Request(TOKEN_ENDPOINT.format(tenant), data=data, method="POST"),
        timeout=30,
    ) as r:
        return json.load(r)["access_token"]


class Client:
    def __init__(self, token: str):
        self.token = token

    def call(self, method: str, path: str, body: dict | None = None):
        data = None if body is None else json.dumps(body).encode()
        last: Exception | None = None
        for _ in range(8):
            req = urllib.request.Request(
                f"{API}{path}",
                data=data,
                method=method,
                headers={
                    "Authorization": f"Bearer {self.token}",
                    "Content-Type": "application/json",
                    "User-Agent": "IveMoved-AppSubmit/1.0",
                },
            )
            try:
                with urllib.request.urlopen(req, timeout=180) as r:
                    raw = r.read()
                    return r.status, (json.loads(raw) if raw else {})
            except urllib.error.HTTPError as e:
                raw = e.read().decode("utf-8", errors="replace")
                try:
                    parsed = json.loads(raw)
                except json.JSONDecodeError:
                    parsed = raw
                last = RuntimeError(f"{method} {path} -> {e.code}: {parsed}")
                if e.code == 429:
                    wait = 60
                    msg = str(parsed.get("message", "") if isinstance(parsed, dict) else "")
                    for part in msg.replace(".", " ").split():
                        if part.isdigit():
                            wait = max(int(part), 5)
                            break
                    print(f"  Rate limited; waiting {wait}s...")
                    time.sleep(wait + 5)
                    continue
                raise last from e
        raise last or RuntimeError("request failed")

    def get(self, path: str) -> dict:
        return self.call("GET", path)[1]

    def put(self, path: str, body: dict) -> dict:
        return self.call("PUT", path, body)[1]

    def post(self, path: str, body: dict | None = None) -> dict:
        return self.call("POST", path, body)[1]

    def delete(self, path: str) -> None:
        self.call("DELETE", path)


def upload_zip(url: str, files: list[tuple[str, Path]]) -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        for name, path in files:
            zf.write(path, name)
    req = urllib.request.Request(
        url,
        data=buf.getvalue(),
        method="PUT",
        headers={
            "x-ms-blob-type": "BlockBlob",
            "Content-Type": "application/octet-stream",
        },
    )
    with urllib.request.urlopen(req, timeout=600) as r:
        print(f"  Upload HTTP {r.status} ({len(files)} file(s), {buf.tell()} bytes)")


def load_listings() -> tuple[dict, dict[str, dict]]:
    if LISTINGS_PATH.is_file():
        data = json.loads(LISTINGS_PATH.read_text(encoding="utf-8"))
        return data, data["listings"]
    # Legacy single-locale fallback
    listing = json.loads(LISTING_EN_FALLBACK.read_text(encoding="utf-8"))
    meta = {
        "applicationCategory": listing.get("applicationCategory", "Productivity"),
        "priceId": listing.get("priceId", "Free"),
        "privacyPolicyUrl": listing["privacyPolicyUrl"],
    }
    return meta, {
        "en-us": {
            **listing,
            "packKey": "en",
        }
    }


def resolve_screenshot(pack_key: str, pc_code: str, overrides: dict[str, Path]) -> Path | None:
    if pc_code in overrides:
        return overrides[pc_code]
    if pack_key in overrides:
        return overrides[pack_key]
    for candidate in (
        SHOTS_DIR / f"{pack_key}.png",
        SHOTS_DIR / f"{pc_code}.png",
        OUT_DIR / "desktop_screenshot_1.png",
    ):
        if candidate.is_file():
            return candidate
    return None


def build_base_listing(listing: dict, shot_name: str | None) -> dict:
    keywords = listing.get("keywords")
    if not isinstance(keywords, list):
        keywords = [
            k.strip()
            for k in str(keywords or "").split(",")
            if k.strip()
        ]
    images = []
    if shot_name:
        images.append(
            {
                "fileName": shot_name,
                "fileStatus": "PendingUpload",
                "imageType": "Screenshot",
            }
        )
    return {
        "description": listing["description"],
        "shortDescription": listing["shortDescription"],
        "title": listing["title"],
        "keywords": keywords[:7],
        "privacyPolicy": listing["privacyPolicyUrl"],
        "supportContact": listing.get("supportContact", "Apps@spencerfields.com"),
        "copyrightAndTrademarkInfo": "© Spencer Fields",
        "additionalLicenseTerms": "",
        "websiteUrl": listing["privacyPolicyUrl"],
        "images": images,
    }


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--msix", required=True, help="Path to Store .msix")
    p.add_argument(
        "--screenshot",
        action="append",
        default=[],
        help="Legacy: Desktop screenshot PNG applied to en-us only (repeatable).",
    )
    p.add_argument("--commit", action="store_true")
    p.add_argument(
        "--skip-unsupported",
        action="store_true",
        default=True,
        help="Drop locales Partner Center rejects (default on).",
    )
    args = p.parse_args()

    msix = Path(args.msix)
    if not msix.is_file():
        raise SystemExit(f"MSIX not found: {msix}")

    meta, listings = load_listings()
    overrides: dict[str, Path] = {}
    for shot in args.screenshot:
        path = Path(shot)
        if not path.is_file():
            raise SystemExit(f"Screenshot missing: {path}")
        overrides["en"] = path
        overrides["en-us"] = path

    client = Client(get_token())
    app = client.get(f"/applications/{APP_ID}")
    pend = (app.get("pendingApplicationSubmission") or {}).get("id")
    if not pend:
        print("Creating application submission...")
        created = client.post(f"/applications/{APP_ID}/submissions")
        pend = created["id"]
    print(f"Submission {pend}")

    sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
    upload_url = sub["fileUploadUrl"]

    # Packages: keep a single PendingUpload MSIX. Existing uploaded packages
    # (with an id) are marked PendingDelete; never strip id from those rows.
    msix_name = msix.name
    packages = []
    saw_pending_msix = False
    for pkg in sub.get("applicationPackages") or []:
        name = pkg.get("fileName") or ""
        if name == msix_name and pkg.get("fileStatus") == "PendingUpload":
            packages.append(pkg)
            saw_pending_msix = True
            continue
        if pkg.get("id"):
            pkg = dict(pkg)
            pkg["fileStatus"] = "PendingDelete"
            packages.append(pkg)
    if not saw_pending_msix:
        packages.append(
            {
                "fileName": msix_name,
                "fileStatus": "PendingUpload",
                "minimumDirectXVersion": "None",
                "minimumSystemRam": "None",
            }
        )
    sub["applicationPackages"] = packages

    privacy = meta.get("privacyPolicyUrl") or next(iter(listings.values()))[
        "privacyPolicyUrl"
    ]
    sub["applicationCategory"] = meta.get("applicationCategory", "Productivity")
    sub["pricing"] = {
        "trialPeriod": "NoFreeTrial",
        "marketSpecificPricings": {},
        "sales": [],
        "priceId": meta.get("priceId", "Free"),
        "isAdvancedPricingModel": True,
    }
    sub["visibility"] = "Public"
    sub["targetPublishMode"] = "Immediate"
    sub["hasExternalInAppProducts"] = True
    sub["allowTargetFutureDeviceFamilies"] = {
        "Desktop": True,
        "Mobile": False,
        "Xbox": False,
        "Holographic": False,
    }
    sub["allowMicrosoftDecideAppAvailabilityToFutureDeviceFamilies"] = True
    sub["notesForCertification"] = (
        "I've Moved is a guided email-migration utility. Mail stays on device. "
        "Paid guided run is a durable Store add-on (IveMovedInAppPurchase). "
        "OAuth uses loopback PKCE. Privacy: " + privacy
    )

    listing_payload: dict[str, dict] = {}
    upload_files: list[tuple[str, Path]] = [(msix_name, msix)]
    missing_shots: list[str] = []
    for pc_code, listing in sorted(listings.items()):
        pack = listing.get("packKey", "en")
        shot = resolve_screenshot(pack, pc_code, overrides)
        shot_name = None
        if shot is None:
            missing_shots.append(pc_code)
        else:
            # Unique zip entry per locale so Partner Center can attach per listing.
            shot_name = f"DesktopScreenshot_{pc_code}_{shot.name}"
            upload_files.append((shot_name, shot))
        listing_payload[pc_code] = {
            "baseListing": build_base_listing(listing, shot_name),
            "platformOverrides": {},
        }

    if missing_shots:
        raise SystemExit(
            "Missing screenshots for: "
            + ", ".join(missing_shots)
            + f". Capture with packaging/capture_all_locale_screenshots.py into {SHOTS_DIR}"
        )

    sub["listings"] = listing_payload
    print(f"Updating submission metadata ({len(listing_payload)} listings)...")
    try:
        client.put(f"/applications/{APP_ID}/submissions/{pend}", sub)
    except RuntimeError as e:
        msg = str(e)
        # Some accounts reject niche language codes; drop and retry once.
        if args.skip_unsupported and (
            "language" in msg.lower() or "listing" in msg.lower() or "Invalid" in msg
        ):
            print(f"  PUT rejected; will need a narrower language set. Error:\n  {msg[:1500]}")
            raise
        raise

    print(f"Uploading {len(upload_files)} file(s)...")
    upload_zip(upload_url, upload_files)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    snap = {
        "appId": APP_ID,
        "submissionId": pend,
        "msix": str(msix),
        "listingLocales": sorted(listing_payload.keys()),
        "screenshotCount": len(upload_files) - 1,
        "committed": False,
    }
    (OUT_DIR / "draft_submission.json").write_text(
        json.dumps(snap, indent=2), encoding="utf-8"
    )
    print(f"Saved {OUT_DIR / 'draft_submission.json'}")

    if not args.commit:
        print(
            "Draft updated (not committed). Complete Age ratings in Partner Center "
            "if still Not started, then re-run with --commit."
        )
        return 0

    print("Committing...")
    client.post(f"/applications/{APP_ID}/submissions/{pend}/commit")
    deadline = time.time() + 900
    while time.time() < deadline:
        time.sleep(20)
        status = client.get(f"/applications/{APP_ID}/submissions/{pend}/status")
        state = status.get("status", "Unknown")
        print(f"  Status: {state}")
        if state == "CommitStarted":
            continue
        if state in (
            "PreProcessing",
            "Certification",
            "Publishing",
            "Published",
            "PendingPublication",
            "Release",
        ):
            snap["committed"] = True
            snap["status"] = state
            (OUT_DIR / "draft_submission.json").write_text(
                json.dumps(snap, indent=2), encoding="utf-8"
            )
            print("Commit accepted for processing.")
            return 0
        if "Failed" in state:
            print(json.dumps(status.get("statusDetails", {}), indent=2)[:3000])
            raise SystemExit(f"Commit failed: {state}")
    raise SystemExit("Timed out waiting for commit")


if __name__ == "__main__":
    sys.exit(main())
