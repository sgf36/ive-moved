"""Replace the parent package and take the submission as far as commit.

Fills an empty PendingCommit draft (after CertificationFailed was deleted)
with English listings, Desktop screenshots, the 300x300 store icon, and
the audited IveMoved.msix.

  py packaging/resubmit_parent.py
  py packaging/resubmit_parent.py --no-commit
"""
from __future__ import annotations

import argparse
import copy
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from certify_submission import (
    LISTINGS_PATH,
    MSIX,
    attach_msix,
    build_listings,
    log,
    prepare_submission,
    upload_zip,
    wait_commit,
)
from submit_app import APP_ID, Client, OUT_DIR, get_token

ICON = Path(__file__).resolve().parent / "store_app" / "store_logo_300.png"
ICON_NAME = "store_logo_300.png"


def strip_readonly(sub: dict) -> dict:
    body = copy.deepcopy(sub)
    body.pop("status", None)
    body.pop("statusDetails", None)
    body.pop("fileUploadUrl", None)
    return body


def english_listings() -> tuple[dict, list[tuple[str, Path]], str]:
    meta = json.loads(LISTINGS_PATH.read_text(encoding="utf-8"))
    listings: dict[str, dict] = meta["listings"]
    payload, files = build_listings(["en-us"], listings)
    base = payload["en-us"]["baseListing"]
    images = [
        im for im in (base.get("images") or []) if im.get("imageType") not in ("Icon", "StoreLogo")
    ]
    images.insert(
        0,
        {
            "fileName": ICON_NAME,
            "fileStatus": "PendingUpload",
            "imageType": "Icon",
        },
    )
    base["images"] = images
    privacy = meta.get("privacyPolicyUrl") or listings["en-us"]["privacyPolicyUrl"]
    base["privacyPolicy"] = privacy
    base["supportContact"] = listings["en-us"].get(
        "supportContact", "Apps@spencerfields.com"
    )
    base["websiteUrl"] = "https://ivemoved.spencerfields.com"
    return payload, files, privacy


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--no-commit", action="store_true")
    args = p.parse_args()

    if not MSIX.is_file():
        raise SystemExit(f"MSIX missing: {MSIX}")
    if not ICON.is_file():
        raise SystemExit(f"Store icon missing: {ICON}")
    if not os.environ.get("COMETAPI_REVIEW_KEY", "").strip():
        raise SystemExit("COMETAPI_REVIEW_KEY is required so certification notes include the review key")

    listing_payload, listing_files, privacy = english_listings()
    zip_files = []
    seen: set[str] = set()
    for name, path in [(MSIX.name, MSIX), *listing_files]:
        if name in seen:
            continue
        seen.add(name)
        zip_files.append((name, path))
    log(f"MSIX {MSIX} ({MSIX.stat().st_size} bytes), {len(zip_files)} zip entries")

    log("Requesting Partner Center token...")
    client = Client(get_token())
    app = client.get(f"/applications/{APP_ID}")
    pend = (app.get("pendingApplicationSubmission") or {}).get("id")
    if not pend:
        log("No pending submission; creating one...")
        created = client.post(f"/applications/{APP_ID}/submissions")
        pend = created["id"]
    log(f"Submission {pend}")
    sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
    state = str(sub.get("status") or "")
    log(f"  status={state} packages={len(sub.get('applicationPackages') or [])} listings={len(sub.get('listings') or {})}")

    locked = state in (
        "CommitFailed",
        "PreProcessing",
        "Certification",
        "Canceled",
    ) or (
        "Failed" in state and state != "CertificationFailed"
    )
    if locked:
        log("Deleting locked submission...")
        client.delete(f"/applications/{APP_ID}/submissions/{pend}")
        created = client.post(f"/applications/{APP_ID}/submissions")
        pend = created["id"]
        sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
        log(f"  new {pend} status={sub.get('status')}")

    attach_msix(sub, MSIX)
    prepare_submission(sub, listing_payload, privacy)
    body = strip_readonly(sub)
    path = f"/applications/{APP_ID}/submissions/{pend}"
    log("PUT package + English listing + properties...")
    try:
        updated = client.put(path, body)
    except RuntimeError as e:
        if "CommitFailed" not in str(e) and "InvalidState" not in str(e):
            raise
        log("PUT rejected (locked state); deleting and recreating...")
        client.delete(path)
        created = client.post(f"/applications/{APP_ID}/submissions")
        pend = created["id"]
        sub = client.get(f"/applications/{APP_ID}/submissions/{pend}")
        log(f"  new {pend} status={sub.get('status')}")
        attach_msix(sub, MSIX)
        prepare_submission(sub, listing_payload, privacy)
        body = strip_readonly(sub)
        path = f"/applications/{APP_ID}/submissions/{pend}"
        updated = client.put(path, body)
    upload_url = updated.get("fileUploadUrl")
    if not upload_url:
        upload_url = client.get(path).get("fileUploadUrl")
    if not upload_url:
        raise SystemExit("No fileUploadUrl after PUT")
    log(f"Uploading {len(zip_files)} files...")
    upload_zip(upload_url, zip_files)

    snap = {
        "appId": APP_ID,
        "submissionId": pend,
        "msix": str(MSIX),
        "icon": str(ICON),
        "committed": False,
        "status": None,
    }
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if args.no_commit:
        snap["status"] = "ReadyToCommit"
        (OUT_DIR / "draft_submission.json").write_text(json.dumps(snap, indent=2), encoding="utf-8")
        log("Package uploaded. Left uncommitted (--no-commit).")
        return 0

    log("Committing for certification...")
    try:
        client.post(f"{path}/commit")
        status = wait_commit(client, pend)
    except RuntimeError as e:
        log(f"Commit error: {e}")
        status = {"status": "CommitFailed", "statusDetails": {"errors": [{"details": str(e)}]}}

    state = status.get("status")
    details = status.get("statusDetails") or {}
    log(json.dumps(details, indent=2, default=str)[:4000])
    snap["committed"] = bool(state) and "Failed" not in str(state)
    snap["status"] = state
    snap["lastStatusDetails"] = details
    (OUT_DIR / "draft_submission.json").write_text(
        json.dumps(snap, indent=2, default=str), encoding="utf-8"
    )
    if not snap["committed"]:
        raise SystemExit(f"Commit did not succeed: {state}")
    log("Commit accepted for processing.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
