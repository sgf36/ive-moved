"""Upload the current Store MSIX, listing text, and screenshots, then commit.

Rebuild the MSIX first (`flutter build windows --release` then
`dart run msix:create --store --build-windows false`). This submission is
the first one; the previous CommitFailed draft was deleted.

  py packaging/certify_submission.py           # 51 locales, then commit
  py packaging/certify_submission.py --english-only

If a 51-locale commit hits InvalidState, the script retries English only.
"""
from __future__ import annotations

import argparse
import io
import json
import shutil
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from submit_app import APP_ID, Client, OUT_DIR, get_token
from review_notes import microsoft_notes

ROOT = Path(__file__).resolve().parent
MSIX = ROOT / "store_app" / "IveMoved.msix"
ICON = ROOT / "store_app" / "store_logo_300.png"
ICON_NAME = "store_logo_300.png"
LISTINGS_PATH = ROOT / "store_app" / "listings.json"
SHOTS = ROOT / "store_app" / "screenshots"
# First-publish dump that reached certification: all markets inherit Free
# except these two. An empty dict on PUT wipes availability ("Not started").
SANCTIONED_MARKETS = ("LB", "EH")
IMPORT_IMAGES = ROOT / "store_app" / "listing_import" / "images"
STAGE1_IMAGES = ROOT / "store_app" / "listing_import_stage1" / "images"
STAGES = ("start", "setup", "run", "people", "account", "mailbox", "purchase")
CAPTIONS = {
    "start": "Name the old address and the new one.",
    "setup": "Connect both inboxes and read mail once.",
    "run": "See every login that still uses the old address.",
    "people": "Review people who should hear the new address.",
    "account": "Change one account, one approved step at a time.",
    "mailbox": "Connect the mailbox that is shutting down.",
    "purchase": "Unlock the guided 90-day run for that address.",
}
FEATURES = [
    "Set up both inboxes, import a password-manager CSV, and read mail once",
    "Guided 90-day run for one old address",
    "Open change-email pages, draft provider requests, and tell people",
    "Mail and passwords stay on this computer",
]


def log(msg: str) -> None:
    print(msg, flush=True)


def upload_zip(url: str, files: list[tuple[str, Path]]) -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as zf:
        for i, (name, path) in enumerate(files, 1):
            zf.write(path, name)
            if i == 1 or i % 50 == 0 or i == len(files):
                log(f"  zipped {i}/{len(files)} {name}")
    payload = buf.getvalue()
    log(f"  zip {len(payload)} bytes, uploading...")
    req = urllib.request.Request(
        url,
        data=payload,
        method="PUT",
        headers={
            "x-ms-blob-type": "BlockBlob",
            "Content-Type": "application/octet-stream",
        },
    )
    with urllib.request.urlopen(req, timeout=600) as r:
        log(f"  Upload HTTP {r.status}")


def shot_path(pc_code: str, pack_key: str, stage: str) -> Path:
    for candidate in (
        SHOTS / pack_key / f"{stage}.png",
        SHOTS / pc_code / f"{stage}.png",
        IMPORT_IMAGES / f"{pc_code}_{stage}.png",
        STAGE1_IMAGES / f"{pc_code}_{stage}.png",
        SHOTS / "en" / f"{stage}.png",
        IMPORT_IMAGES / f"en-us_{stage}.png",
        STAGE1_IMAGES / f"en-us_{stage}.png",
    ):
        if candidate.is_file():
            return candidate
    raise SystemExit(f"Missing screenshot {pc_code}/{stage}")


def keywords(listing: dict) -> list[str]:
    raw = listing.get("keywords")
    if isinstance(raw, list):
        items = [str(k).strip() for k in raw if str(k).strip()]
    else:
        items = [k.strip() for k in str(raw or "").split(",") if k.strip()]
    return items[:7]


def base_listing(listing: dict, images: list[dict]) -> dict:
    return {
        "description": listing["description"],
        "shortDescription": listing["shortDescription"],
        "title": listing["title"],
        "keywords": keywords(listing),
        "privacyPolicy": listing["privacyPolicyUrl"],
        "supportContact": listing.get("supportContact", "Apps@spencerfields.com"),
        "copyrightAndTrademarkInfo": "© Spencer Fields",
        "additionalLicenseTerms": "",
        "websiteUrl": "https://ivemoved.spencerfields.com",
        "features": FEATURES,
        "images": images,
    }


def build_listings(
    locales: list[str], listings: dict[str, dict]
) -> tuple[dict[str, dict], list[tuple[str, Path]]]:
    payload: dict[str, dict] = {}
    files: dict[str, Path] = {}
    for pc_code in locales:
        listing = listings[pc_code]
        pack = listing.get("packKey", "en")
        images = []
        # One shared file name, repeated as PendingUpload on every language,
        # makes commit fail with "conflicts with an existing entity".
        icon_name = f"{pc_code}_icon.png"
        images.append(
            {
                "fileName": icon_name,
                "fileStatus": "PendingUpload",
                "imageType": "Icon",
            }
        )
        files[icon_name] = ICON
        for stage in STAGES:
            name = f"{pc_code}_{stage}.png"
            path = shot_path(pc_code, pack, stage)
            files[name] = path
            images.append(
                {
                    "fileName": name,
                    "fileStatus": "PendingUpload",
                    # "Screenshot" is Partner Center Desktop (Windows PCs and tablets).
                    # Never XboxScreenshot / HoloLensScreenshot / MobileScreenshot.
                    "imageType": "Screenshot",
                    "description": CAPTIONS[stage],
                }
            )
        payload[pc_code] = {"baseListing": base_listing(listing, images), "platformOverrides": {}}
    return payload, list(files.items())


def wait_commit(client: Client, pend: str) -> dict:
    deadline = time.time() + 900
    last = {}
    while time.time() < deadline:
        time.sleep(20)
        last = client.get(f"/applications/{APP_ID}/submissions/{pend}/status")
        state = last.get("status", "Unknown")
        log(f"  Status: {state}")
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
            return last
        if "Failed" in str(state):
            return last
    raise SystemExit("Timed out waiting for commit")


def attach_msix(sub: dict, msix: Path) -> None:
    packages = []
    for pkg in sub.get("applicationPackages") or []:
        if pkg.get("id"):
            pkg = dict(pkg)
            pkg["fileStatus"] = "PendingDelete"
            packages.append(pkg)
    packages.append(
        {
            "fileName": msix.name,
            "fileStatus": "PendingUpload",
            "minimumDirectXVersion": "None",
            "minimumSystemRam": "None",
        }
    )
    sub["applicationPackages"] = packages


def desktop_only_listings(listing_payload: dict) -> dict:
    """Drop Xbox / Holo / Mobile / Surface Hub shots; keep Desktop Screenshot only."""
    cleaned: dict[str, dict] = {}
    for lang, listing in listing_payload.items():
        base = dict((listing or {}).get("baseListing") or {})
        images = []
        for im in base.get("images") or []:
            kind = str(im.get("imageType") or "")
            if kind in ("XboxScreenshot", "HoloLensScreenshot", "MobileScreenshot", "SurfaceHubScreenshot"):
                continue
            item = dict(im)
            if kind not in ("Icon", "StoreLogo"):
                item["imageType"] = "Screenshot"
            images.append(item)
        base["images"] = images
        cleaned[lang] = {"baseListing": base, "platformOverrides": {}}
    return cleaned


def prepare_submission(sub: dict, listing_payload: dict, privacy: str) -> None:
    # Dawnlist (published Productivity + IAP on this account) is the template.
    sub["listings"] = desktop_only_listings(listing_payload)
    sub["visibility"] = "Public"
    sub["targetPublishMode"] = "Immediate"
    sub["applicationCategory"] = "Productivity"
    # Microsoft Store add-on only. True forces a dashboard questionnaire the API cannot complete.
    sub["hasExternalInAppProducts"] = False
    sub["enterpriseLicensing"] = "Online"
    sub["hardwarePreferences"] = ["Touch", "Keyboard", "Mouse"]
    sub["automaticBackupEnabled"] = True
    sub["canInstallOnRemovableMedia"] = True
    sub["isGameDvrEnabled"] = False
    sub["meetAccessibilityGuidelines"] = False
    sub["allowTargetFutureDeviceFamilies"] = {
        "Desktop": True,
        "Mobile": False,
        "Xbox": False,
        "Holographic": False,
    }
    sub["allowMicrosoftDecideAppAvailabilityToFutureDeviceFamilies"] = True
    sub["gamingOptions"] = [
        {
            "genres": [],
            "isLocalMultiplayer": False,
            "isLocalCooperative": False,
            "isOnlineMultiplayer": False,
            "isOnlineCooperative": False,
            "isBroadcastingPrivilegeGranted": True,
            "isCrossPlayEnabled": False,
            "kinectDataForExternal": "Disabled",
        }
    ]
    sub["notesForCertification"] = microsoft_notes()
    sub["pricing"] = {
        "trialPeriod": "NoFreeTrial",
        "marketSpecificPricings": {code: "NotAvailable" for code in SANCTIONED_MARKETS},
        "priceId": "Free",
    }
    sub["packageDeliveryOptions"] = sub.get("packageDeliveryOptions") or {
        "packageRollout": {
            "isPackageRollout": False,
            "packageRolloutPercentage": 0.0,
            "packageRolloutStatus": "PackageRolloutNotStarted",
            "fallbackSubmissionId": "0",
        },
        "isMandatoryUpdate": False,
    }
    sub["trailers"] = sub.get("trailers") or []


def strip_readonly(sub: dict) -> dict:
    body = dict(sub)
    body.pop("status", None)
    body.pop("statusDetails", None)
    body.pop("fileUploadUrl", None)
    body.pop("friendlyName", None)
    return body


def put_and_commit(
    client: Client,
    sub: dict,
    pend: str,
    listing_payload: dict,
    files: list[tuple[str, Path]],
    privacy: str,
) -> dict:
    prepare_submission(sub, listing_payload, privacy)
    body = strip_readonly(sub)
    log(f"PUT {len(listing_payload)} listing(s), {len(files)} zip file(s)...")
    updated = client.put(f"/applications/{APP_ID}/submissions/{pend}", body)
    upload_url = updated.get("fileUploadUrl") or sub.get("fileUploadUrl")
    if not upload_url:
        refreshed = client.get(f"/applications/{APP_ID}/submissions/{pend}")
        upload_url = refreshed["fileUploadUrl"]
    log(f"Uploading zip ({len(files)} files)...")
    upload_zip(upload_url, files)
    log("Committing for certification...")
    client.post(f"/applications/{APP_ID}/submissions/{pend}/commit")
    return wait_commit(client, pend)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--english-only", action="store_true")
    p.add_argument("--dry-run", action="store_true")
    args = p.parse_args()

    meta = json.loads(LISTINGS_PATH.read_text(encoding="utf-8"))
    listings: dict[str, dict] = meta["listings"]
    locales = ["en-us"] if args.english_only else ["en-us"] + sorted(
        k for k in listings if k != "en-us"
    )
    listing_payload, files = build_listings(locales, listings)
    privacy = meta.get("privacyPolicyUrl") or listings["en-us"]["privacyPolicyUrl"]
    if not MSIX.is_file():
        raise SystemExit(f"MSIX missing: {MSIX}. Rebuild it before certifying.")
    # A new file name avoids PendingDelete + PendingUpload of IveMoved.msix.
    package = MSIX.with_name("IveMoved-2.1.0.0.msix")
    shutil.copyfile(MSIX, package)
    files = [(package.name, package), *files]
    log(f"Prepared {len(locales)} locales, {len(files)} zip entries, MSIX {package.stat().st_size} bytes")
    if args.dry_run:
        return 0

    log("Requesting Partner Center token...")
    client = Client(get_token())
    log("Token ok")
    app = client.get(f"/applications/{APP_ID}")
    pend = (app.get("pendingApplicationSubmission") or {}).get("id")
    if pend:
        current = client.get(f"/applications/{APP_ID}/submissions/{pend}")
        state = str(current.get("status") or "")
        log(f"Existing submission {pend} status={state}")
        if "Failed" in state or state in ("CommitStarted", "Canceled"):
            log("  Deleting locked submission so Properties/Pricing can be PUT...")
            client.delete(f"/applications/{APP_ID}/submissions/{pend}")
            pend = None
    if not pend:
        log("Creating submission...")
        created = client.post(f"/applications/{APP_ID}/submissions")
        pend = created["id"]
    log(f"Submission {pend}")
    sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
    log(f"  current status={sub.get('status')} packages={len(sub.get('applicationPackages') or [])}")
    attach_msix(sub, package)

    snap_path = OUT_DIR / "draft_submission.json"
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    try:
        status = put_and_commit(client, sub, pend, listing_payload, files, privacy)
    except RuntimeError as e:
        log(f"PUT/commit error: {e}")
        status = {"status": "CommitFailed", "statusDetails": {"errors": [{"details": str(e)}]}}

    state = status.get("status")
    details = status.get("statusDetails") or {}
    log(json.dumps(details, indent=2, default=str)[:4000])

    if state and "Failed" in str(state) and not args.english_only and len(locales) > 1:
        log(
            "Commit failed with a full listing payload. Not retrying English-only — "
            "a partial PUT wipes markets/listings the dashboard then shows as Not started."
        )

    snap = {
        "appId": APP_ID,
        "submissionId": pend,
        "listingLocales": locales,
        "screenshotCount": len(files),
        "committed": bool(state) and "Failed" not in str(state),
        "status": state,
        "lastStatusDetails": details,
    }
    snap_path.write_text(json.dumps(snap, indent=2, default=str), encoding="utf-8")
    log(f"Saved {snap_path}")
    if not snap["committed"]:
        raise SystemExit(f"Commit did not succeed: {state}")
    log("Commit accepted for processing.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
