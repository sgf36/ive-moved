"""Build a Partner Center listing import.

The full folder (51 languages × 5 screenshots = 255 images) is what hangs the
Import-folder dialog. EasyPost hit the same stall. Use the staged path:

  py packaging/build_listing_import.py --stage1
      All listing *text* + English screenshots only (5 PNGs).
      Partner Center → Import listings → Import folder → listing_import_stage1

  After that succeeds, Export listings, then:

  py packaging/build_listing_import.py --stage2 --export path\\to\\fresh.csv
      CSV only: copies the English screenshot URLs Partner Center minted
      onto the other languages. Import .csv (not a folder).

The Store submission API can PUT listing text and upload screenshot blobs,
but a commit on that API is submit-for-certification, and the new dashboard
does not pick up an uncommitted API draft (that is why 51 API listings still
show as Not started). Do not --commit until Spencer says so.
"""
from __future__ import annotations

import argparse
import csv
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DEFAULT_EXPORT = (
    Path.home() / "Downloads" / "listingData-9MW1D42X75SR-1152921505702768203.csv"
)
LISTINGS = ROOT / "store_app" / "listings.json"
SHOTS = ROOT / "store_app" / "screenshots"
MANIFEST = SHOTS / "manifest.json"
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
COPYRIGHT = "© Spencer Fields"
DEV_STUDIO = "Spencer Fields"
FEATURES = (
    "Set up both inboxes, import a password-manager CSV, and read mail once",
    "Guided 90-day run for one old address",
    "Open change-email pages, draft provider requests, and tell people",
    "Mail and passwords stay on this computer",
)


def load_template(path: Path) -> tuple[list[str], list[list[str]]]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.reader(f))
    header = rows[0]
    body = [r for r in rows[1:] if any(c.strip() for c in r)]
    return header, body


def shot_dirs(manifest: dict) -> dict[str, Path]:
    out: dict[str, Path] = {}
    for pack, info in manifest.items():
        pc = info.get("partnerCenterLocale")
        if not pc:
            continue
        if info.get("stages"):
            out[pc] = SHOTS / pack
    return out


def write_csv(path: Path, header: list[str], body: list[list[str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        csv.writer(f, lineterminator="\r\n").writerows([header, *body])


def fill_copy(
    listings: dict[str, dict], locales: list[str]
) -> dict[str, dict[str, str]]:
    values: dict[str, dict[str, str]] = {loc: {} for loc in ["default", *locales]}

    def set_field(loc: str, field: str, value: str) -> None:
        if value:
            values[loc][field] = value

    en = listings["en-us"]
    set_field("default", "Title", en["title"])
    set_field("default", "Description", en["description"])
    set_field("default", "ShortDescription", en["shortDescription"])
    set_field("default", "DevStudio", DEV_STUDIO)
    set_field("default", "CopyrightTrademarkInformation", COPYRIGHT)
    for i, feat in enumerate(FEATURES, start=1):
        set_field("default", f"Feature{i}", feat)
    for i, kw in enumerate((en.get("keywords") or [])[:7], start=1):
        set_field("default", f"SearchTerm{i}", str(kw).strip()[:30])
    for i, stage in enumerate(STAGES, start=1):
        set_field("default", f"DesktopScreenshotCaption{i}", CAPTIONS[stage])

    for loc in locales:
        listing = listings[loc]
        set_field(loc, "Title", listing.get("title") or "I've Moved")
        set_field(loc, "Description", listing["description"])
        set_field(loc, "ShortDescription", listing["shortDescription"])
        set_field(loc, "DevStudio", DEV_STUDIO)
        set_field(loc, "CopyrightTrademarkInformation", COPYRIGHT)
        for i, feat in enumerate(FEATURES, start=1):
            set_field(loc, f"Feature{i}", feat)
        for i, kw in enumerate((listing.get("keywords") or [])[:7], start=1):
            set_field(loc, f"SearchTerm{i}", str(kw).strip()[:30])
    return values


def apply_values(
    body: list[list[str]], header: list[str], values: dict[str, dict[str, str]]
) -> list[list[str]]:
    locales = header[4:]
    out = []
    for row in body:
        field = row[0]
        base = [row[0], row[1] if len(row) > 1 else "", row[2] if len(row) > 2 else ""]
        cells = [values["default"].get(field, "")]
        for loc in locales:
            cells.append(values.get(loc, {}).get(field, ""))
        out.append(base + cells)
    return out


def build_stage1(export: Path, listings: dict[str, dict], dirs: dict[str, Path]) -> Path:
    folder_name = "listing_import_stage1"
    out = ROOT / "store_app" / folder_name
    if out.exists():
        shutil.rmtree(out)
    images = out / "images"
    images.mkdir(parents=True)

    header, body = load_template(export)
    locales = ["en-us"] + sorted(k for k in listings if k != "en-us")
    header = ["Field", "ID", "Type (Type)", "default", *locales]
    values = fill_copy(listings, locales)

    src = dirs.get("en-us")
    if src is None or not src.is_dir():
        raise SystemExit("Missing English screenshot folder: store_app/screenshots/en")
    for i, stage in enumerate(STAGES, start=1):
        png = src / f"{stage}.png"
        if not png.is_file():
            raise SystemExit(f"Missing {png}")
        dest_name = f"en-us_{stage}.png"
        shutil.copy2(png, images / dest_name)
        values["en-us"][f"DesktopScreenshot{i}"] = f"{folder_name}/images/{dest_name}"

    rows = apply_values(body, header, values)
    write_csv(out / "listingData.csv", header, rows)
    pngs = list(images.glob("*.png"))
    print(f"Stage 1 folder: {out}")
    print(f"  languages (text): {len(locales)}")
    print(f"  screenshots (English only): {len(pngs)}")
    print("  Import folder in Partner Center (not a zip).")
    return out


def build_stage2(export: Path) -> Path:
    header, body = load_template(export)
    if "en-us" not in header:
        raise SystemExit("Export has no en-us column")
    en = header.index("en-us")
    by_field = {row[0]: row for row in body if row}

    for i, _ in enumerate(STAGES, start=1):
        field = f"DesktopScreenshot{i}"
        if field not in by_field:
            raise SystemExit(f"Export missing {field}")
        cell = by_field[field][en] if en < len(by_field[field]) else ""
        if "developer.microsoft.com" not in cell and "microsoft.com" not in cell:
            raise SystemExit(
                f"en-us {field} is not a Partner Center asset URL yet "
                f"({cell[:80]!r}). Finish stage 1, Export listings, then re-run "
                "--stage2 with that fresh CSV."
            )

    langs = header[4:]
    touched = 0
    for i, _ in enumerate(STAGES, start=1):
        shot = by_field[f"DesktopScreenshot{i}"]
        cap_key = f"DesktopScreenshotCaption{i}"
        cap = by_field.get(cap_key)
        url = shot[en]
        caption = cap[en] if cap and en < len(cap) else CAPTIONS[STAGES[i - 1]]
        for col, lang in enumerate(header):
            if col < 4 or lang == "en-us":
                continue
            while len(shot) <= col:
                shot.append("")
            shot[col] = url
            if cap is not None:
                while len(cap) <= col:
                    cap.append("")
                cap[col] = caption
            touched += 1

    dest = ROOT / "store_app" / "listing_import_stage2.csv"
    write_csv(dest, header, body)
    print(f"Stage 2 CSV: {dest}")
    print(f"  screenshot URL cells filled: {touched}")
    print("  Partner Center → Import listings → Import .csv (not a folder).")
    return dest


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--stage1", action="store_true")
    p.add_argument("--stage2", action="store_true")
    p.add_argument("--export", type=Path, default=DEFAULT_EXPORT)
    args = p.parse_args()
    if args.stage1 and args.stage2:
        raise SystemExit("Pick --stage1 or --stage2, not both")
    if not args.export.is_file():
        raise SystemExit(f"Export CSV not found: {args.export}")

    if args.stage2:
        build_stage2(args.export)
        return 0

    meta = json.loads(LISTINGS.read_text(encoding="utf-8"))
    listings: dict[str, dict] = meta["listings"]
    dirs = shot_dirs(json.loads(MANIFEST.read_text(encoding="utf-8")))
    # Default is stage 1. The 255-image full folder is what hangs.
    build_stage1(args.export, listings, dirs)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
