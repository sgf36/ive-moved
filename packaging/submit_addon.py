"""Create/update a Microsoft Store durable add-on submission (draft by default).

Uses the same Partner Center Azure AD app that MSStore CLI already stores in
Windows Credential Manager (MicrosoftStoreCli). Pattern mirrors EasyPost's
packaging/submit_to_store.py, but targets /inappproducts/{id}/submissions.

  py packaging/submit_addon.py              # draft only (default)
  py packaging/submit_addon.py --commit     # commit for certification (needs approval)

Env overrides (optional):
  PARTNER_CENTER_TENANT_ID / CLIENT_ID / CLIENT_SECRET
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

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    Image = None

API = "https://manage.devcenter.microsoft.com/v1.0/my"
TOKEN_ENDPOINT = "https://login.microsoftonline.com/{}/oauth2/token"
TOKEN_RESOURCE = "https://manage.devcenter.microsoft.com"

# I've Moved — Partner Center
APP_STORE_ID = "9MW1D42X75SR"
ADDON_STORE_ID = "9NFVH2355XNM"
ADDON_PRODUCT_ID = "IveMovedInAppPurchase"

# MSStore CLI credential (Seller Id 95314760)
DEFAULT_TENANT = "9b52d991-eac1-46ce-a0ee-158ce7579674"
DEFAULT_CLIENT = "27e353d6-8cf3-4340-b995-14344a219491"
CRED_TARGET = f"MicrosoftStoreCli:user={DEFAULT_CLIENT}"

# GBP £49.99 on Partner Center conversion table (USD 59.99). Other markets use
# Microsoft's corresponding retail prices for this tier — dynamic per locale.
# Fallback candidates if the account rejects advanced tiers.
PRICE_CANDIDATES = ("Tier1202", "Tier48", "Base")

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = Path(__file__).resolve().parent / "store_addon"
LISTINGS_PATH = OUT_DIR / "listings.json"
# Languages proven on this Partner Center account via EasyPost's published
# durable add-on. Extra app locales (nb, da, zh-hant, …) are generated in
# listings.json but omitted here — they caused CommitFailed InvalidState.
PARTNER_CENTER_ADDON_LANGS = frozenset(
    """
    am ar bn cs de el en es fa fr gu ha he hi hr hu id ig-latn it ja kn ko ml mr
    ms ne nl or pa pl pt ro ru si sv sw ta te th tr uk ur uz vi yo-latn zh-hans zu
    """.split()
)
ICON_CANDIDATES = (
    ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png",
    ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png",
)

LISTING_TITLE = "I've Moved — guided run"
LISTING_DESCRIPTION = (
    "90-day guided migration for one old email: inventory senders, open "
    "change-email pages, track progress, draft notices. Viewing the list is free."
)


def _secret_from_credman() -> str:
    if win32cred is None:
        raise SystemExit("pywin32 required to read MSStore CLI credentials")
    cred = win32cred.CredRead(CRED_TARGET, win32cred.CRED_TYPE_GENERIC)
    return cred["CredentialBlob"].decode("utf-16-le").rstrip("\x00")


def get_token(tenant_id: str, client_id: str, client_secret: str) -> str:
    data = urllib.parse.urlencode(
        {
            "grant_type": "client_credentials",
            "client_id": client_id,
            "client_secret": client_secret,
            "resource": TOKEN_RESOURCE,
        }
    ).encode()
    req = urllib.request.Request(
        TOKEN_ENDPOINT.format(tenant_id), data=data, method="POST"
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)["access_token"]


class StoreClient:
    def __init__(self, token: str):
        self.token = token

    def _call(self, method: str, path: str, body: dict | None = None):
        data = None if body is None else json.dumps(body).encode()
        last: Exception | None = None
        for attempt in range(6):
            req = urllib.request.Request(
                f"{API}{path}",
                data=data,
                method=method,
                headers={
                    "Authorization": f"Bearer {self.token}",
                    "Content-Type": "application/json",
                    "User-Agent": "IveMoved-AddonSetup/1.0",
                },
            )
            try:
                with urllib.request.urlopen(req, timeout=120) as r:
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
                    if isinstance(parsed, dict):
                        msg = str(parsed.get("message", ""))
                        # "Try again in N seconds."
                        for part in msg.replace(".", " ").split():
                            if part.isdigit():
                                wait = max(int(part), 5)
                                break
                    print(f"  Rate limited; waiting {wait}s...")
                    time.sleep(wait + 5)
                    continue
                raise last from e
        raise last or RuntimeError(f"{method} {path} failed")

    def get(self, path: str) -> dict:
        return self._call("GET", path)[1]

    def post(self, path: str, body: dict | None = None) -> dict:
        return self._call("POST", path, body)[1]

    def put(self, path: str, body: dict) -> dict:
        return self._call("PUT", path, body)[1]

    def delete(self, path: str) -> None:
        self._call("DELETE", path)


def ensure_icon() -> tuple[Path, str]:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    name = "addon-icon-300.png"
    dest = OUT_DIR / name
    src = next((p for p in ICON_CANDIDATES if p.is_file()), None)
    if src is None:
        raise SystemExit("No app icon PNG found under macos Runner assets")
    if Image is None:
        raise SystemExit("Pillow required: py -m pip install pillow")
    img = Image.open(src).convert("RGBA").resize((300, 300), Image.Resampling.LANCZOS)
    img.save(dest, "PNG")
    return dest, name


def upload_icon(file_upload_url: str, icon_path: Path, icon_name: str) -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        zf.write(icon_path, icon_name)
    req = urllib.request.Request(
        file_upload_url,
        data=buf.getvalue(),
        method="PUT",
        headers={
            "x-ms-blob-type": "BlockBlob",
            "Content-Type": "application/octet-stream",
        },
    )
    with urllib.request.urlopen(req, timeout=120) as r:
        print(f"  Icon upload HTTP {r.status}")


def delete_pending(client: StoreClient, addon: dict) -> None:
    pending = addon.get("pendingInAppProductSubmission")
    if not pending:
        return
    sub_id = pending["id"]
    print(f"  Deleting pending submission {sub_id}...")
    client.delete(f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}")
    print("  Deleted.")


def _clip(text: str, limit: int = 200) -> str:
    text = (text or "").strip()
    if len(text) <= limit:
        return text
    cut = text[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,.;:")
    return cut + "…"


def load_listings(icon_name: str) -> dict[str, dict]:
    """Partner Center listings for every app-supported language.

    Prefer packaging/store_addon/listings.json (from gen_addon_listings.py).
    Falls back to English-only if that file is missing.
    """
    listings: dict[str, dict] = {}
    if LISTINGS_PATH.is_file():
        data = json.loads(LISTINGS_PATH.read_text(encoding="utf-8"))
        raw = data.get("listings") or {}
        for code, entry in raw.items():
            if code not in PARTNER_CENTER_ADDON_LANGS:
                continue
            listings[code] = {
                "title": entry["title"],
                "description": _clip(entry["description"]),
                "icon": {
                    "fileName": icon_name,
                    "fileStatus": "PendingUpload",
                },
            }
    if not listings:
        listings["en"] = {
            "title": LISTING_TITLE,
            "description": _clip(LISTING_DESCRIPTION),
            "icon": {
                "fileName": icon_name,
                "fileStatus": "PendingUpload",
            },
        }
    return listings


def build_body(submission_id: str, icon_name: str, price_id: str) -> dict:
    return {
        "id": submission_id,
        # Same durable unlock content type EasyPost uses for production_unlock.
        "contentType": "Asp",
        "keywords": ["email", "migration", "forwarding"],
        "lifetime": "Forever",
        "targetPublishMode": "Immediate",
        "visibility": "Public",
        "listings": load_listings(icon_name),
        "pricing": {
            "marketSpecificPricings": {},
            "sales": [],
            "priceId": price_id,
            "isAdvancedPricingModel": True,
        },
    }


def commit_and_poll(client: StoreClient, sub_id: str) -> None:
    print("Committing submission...")
    client.post(f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}/commit")
    deadline = time.time() + 600
    while time.time() < deadline:
        time.sleep(20)
        status = client.get(
            f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}/status"
        )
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
            print("  Accepted for processing.")
            return
        if state in (
            "CommitFailed",
            "PreProcessingFailed",
            "CertificationFailed",
            "PublishFailed",
            "ReleaseFailed",
        ):
            print(json.dumps(status.get("statusDetails", {}), indent=2))
            raise SystemExit(f"Submission failed: {state}")
    raise SystemExit("Timed out waiting for commit; check Partner Center.")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument(
        "--commit",
        action="store_true",
        help="Commit the draft for certification (irreversible without delete)",
    )
    p.add_argument(
        "--reuse-pending",
        action="store_true",
        help="Update an existing pending draft instead of deleting it",
    )
    p.add_argument("--price-id", default="", help="Force a price tier (e.g. Tier48)")
    args = p.parse_args()

    tenant = os.environ.get("PARTNER_CENTER_TENANT_ID") or DEFAULT_TENANT
    client_id = os.environ.get("PARTNER_CENTER_CLIENT_ID") or DEFAULT_CLIENT
    secret = os.environ.get("PARTNER_CENTER_CLIENT_SECRET") or _secret_from_credman()

    token = get_token(tenant, client_id, secret)
    print("Obtained Dev Center token.")
    client = StoreClient(token)

    addon = client.get(f"/inappproducts/{ADDON_STORE_ID}")
    print(
        f"Add-on: {addon.get('productId')} ({ADDON_STORE_ID}) "
        f"type={addon.get('productType')} app={APP_STORE_ID}"
    )

    if args.reuse_pending and addon.get("pendingInAppProductSubmission"):
        sub_id = addon["pendingInAppProductSubmission"]["id"]
        print(f"Reusing pending submission {sub_id}")
        submission = client.get(
            f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}"
        )
    else:
        delete_pending(client, addon)
        print("Creating new add-on submission...")
        submission = client.post(f"/inappproducts/{ADDON_STORE_ID}/submissions")
        sub_id = submission["id"]
        print(f"  Submission: {sub_id} ({submission.get('friendlyName')})")

    icon_path, icon_name = ensure_icon()
    print(f"  Icon: {icon_path}")

    tiers = (args.price_id,) if args.price_id else PRICE_CANDIDATES
    updated = None
    used_tier = None
    last_err: Exception | None = None
    body = build_body(sub_id, icon_name, tiers[0])
    print(f"  Listings prepared: {len(body['listings'])} locales")

    for tier in tiers:
        body["pricing"]["priceId"] = tier
        try:
            updated = client.put(
                f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}", body
            )
            used_tier = tier
            print(f"  Updated draft with priceId={tier}")
            break
        except RuntimeError as e:
            last_err = e
            msg = str(e)
            print(f"  priceId={tier} rejected: {e}")
            # Drop unsupported listing languages and retry once per tier.
            # Partner Center errors often name the bad locale codes.
            bad = sorted(
                {
                    code
                    for code in list(body["listings"])
                    if code != "en" and code in msg
                }
            )
            if bad:
                for code in bad:
                    body["listings"].pop(code, None)
                print(f"  Dropped unsupported listings: {bad}")
                try:
                    updated = client.put(
                        f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}",
                        body,
                    )
                    used_tier = tier
                    print(
                        f"  Updated draft with priceId={tier} "
                        f"({len(body['listings'])} listings)"
                    )
                    break
                except RuntimeError as e2:
                    last_err = e2
                    print(f"  retry still failed: {e2}")
    if updated is None:
        raise SystemExit(last_err or "PUT failed")

    upload_icon(updated["fileUploadUrl"], icon_path, icon_name)

    final = client.get(f"/inappproducts/{ADDON_STORE_ID}/submissions/{sub_id}")
    snapshot = {
        "addonId": ADDON_STORE_ID,
        "productId": ADDON_PRODUCT_ID,
        "submissionId": sub_id,
        "priceIdUsed": used_tier,
        "status": final.get("status"),
        "contentType": final.get("contentType"),
        "lifetime": final.get("lifetime"),
        "visibility": final.get("visibility"),
        "pricing": final.get("pricing"),
        "listings": final.get("listings"),
        "statusDetails": final.get("statusDetails"),
        "friendlyName": final.get("friendlyName"),
        "committed": False,
    }
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    snap_path = OUT_DIR / "draft_submission.json"
    snap_path.write_text(json.dumps(snapshot, indent=2), encoding="utf-8")
    print(f"Saved {snap_path}")

    if not args.commit:
        print(
            "Draft only (PendingCommit). Review in Partner Center: Tier1202 is "
            "GBP £49.99 (other markets use Microsoft's corresponding prices). "
            "Then re-run with --commit."
        )
        return 0

    commit_and_poll(client, sub_id)
    snapshot["committed"] = True
    snap_path.write_text(json.dumps(snapshot, indent=2), encoding="utf-8")
    print("Commit accepted.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
