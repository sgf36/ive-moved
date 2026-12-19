"""Build a Partner Center Import-folder from the exported CSV + listings.json.

  py packaging/build_listing_import.py

Output: packaging/store_app/listing_import/  (one CSV + images/)
Import in Partner Center: Import listings → Import folder → select listing_import.
"""
from __future__ import annotations

import csv
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent
EXPORT = Path.home() / "Downloads" / "listingData-9MW1D42X75SR-1152921505702768203.csv"
LISTINGS = ROOT / "store_app" / "listings.json"
SHOTS = ROOT / "store_app" / "screenshots"
MANIFEST = SHOTS / "manifest.json"
OUT = ROOT / "store_app" / "listing_import"
FOLDER = "listing_import"
STAGES = ("start", "run", "account", "mailbox", "purchase")
CAPTIONS = {
    "start": "Name the old address and the new one.",
    "run": "See every login that still uses the old address.",
    "account": "Change one account, one approved step at a time.",
    "mailbox": "Connect the mailbox that is shutting down.",
    "purchase": "Unlock the guided 90-day run for that address.",
}

COPYRIGHT = "© Spencer Fields"
DEV_STUDIO = "Spencer Fields"


def load_template(path: Path) -> tuple[list[str], list[list[str]]]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.reader(f))
    header = rows[0]
    body = [r for r in rows[1:] if any(c.strip() for c in r)]
    return header, body


def main() -> None:
    meta = json.loads(LISTINGS.read_text(encoding="utf-8"))
    listings: dict[str, dict] = meta["listings"]
    shots = json.loads(MANIFEST.read_text(encoding="utf-8"))
    shot_by_pc: dict[str, Path] = {}
    for pack, info in shots.items():
        pc = info.get("partnerCenterLocale")
        if not pc:
            continue
        stages = info.get("stages") or {}
        if stages:
            shot_by_pc[pc] = SHOTS / pack
        else:
            shot_by_pc[pc] = SHOTS / Path(info["file"]).name

    locales = ["en-us"] + sorted(k for k in listings if k != "en-us")
    header = ["Field", "ID", "Type (Type)", "default", *locales]

    _, body = load_template(EXPORT)
    field_index = {row[0]: i for i, row in enumerate(body) if row}

    if OUT.exists():
        shutil.rmtree(OUT)
    images = OUT / "images"
    images.mkdir(parents=True)

    values: dict[str, dict[str, str]] = {loc: {} for loc in ["default", *locales]}

    def set_field(loc: str, field: str, value: str) -> None:
        if value:
            values[loc][field] = value

    # English also fills `default` so a blank language cell inherits it.
    en = listings["en-us"]
    set_field("default", "Title", en["title"])
    set_field("default", "Description", en["description"])
    set_field("default", "ShortDescription", en["shortDescription"])
    set_field("default", "DevStudio", DEV_STUDIO)
    set_field("default", "CopyrightTrademarkInformation", COPYRIGHT)
    set_field("default", "Feature1", "Connect a mailbox or paste a password-manager CSV")
    set_field("default", "Feature2", "Guided 90-day run for one old address")
    set_field("default", "Feature3", "Open change-email pages one approved step at a time")
    set_field("default", "Feature4", "Mail and passwords stay on this computer")
    for i, kw in enumerate((en.get("keywords") or [])[:7], start=1):
        set_field("default", f"SearchTerm{i}", str(kw).strip()[:30])

    for loc in locales:
        listing = listings[loc]
        set_field(loc, "Title", listing.get("title") or "I've Moved")
        set_field(loc, "Description", listing["description"])
        set_field(loc, "ShortDescription", listing["shortDescription"])
        set_field(loc, "DevStudio", DEV_STUDIO)
        set_field(loc, "CopyrightTrademarkInformation", COPYRIGHT)
        src = shot_by_pc.get(loc)
        if src is None:
            continue
        if src.is_dir():
            for i, stage in enumerate(STAGES, start=1):
                png = src / f"{stage}.png"
                if not png.is_file():
                    continue
                dest_name = f"{loc}_{stage}.png"
                shutil.copy2(png, images / dest_name)
                set_field(loc, f"DesktopScreenshot{i}", f"{FOLDER}/images/{dest_name}")
                set_field("default", f"DesktopScreenshotCaption{i}", CAPTIONS[stage])
        elif src.is_file():
            dest_name = f"{loc}.png"
            shutil.copy2(src, images / dest_name)
            set_field(loc, "DesktopScreenshot1", f"{FOLDER}/images/{dest_name}")

    out_rows = [header]
    for row in body:
        field = row[0]
        base = [row[0], row[1] if len(row) > 1 else "", row[2] if len(row) > 2 else ""]
        cells = [values["default"].get(field, "")]
        for loc in locales:
            cells.append(values[loc].get(field, ""))
        out_rows.append(base + cells)

    csv_path = OUT / "listingData.csv"
    with csv_path.open("w", encoding="utf-8-sig", newline="") as f:
        csv.writer(f, lineterminator="\r\n").writerows(out_rows)

    missing = [
        loc
        for loc in locales
        if not any((images / f"{loc}_{stage}.png").is_file() for stage in STAGES)
        and not (images / f"{loc}.png").is_file()
    ]
    print(f"Wrote {csv_path}")
    print(f"Languages: {len(locales)}")
    print(f"Screenshots copied: {len(list(images.glob('*.png')))}")
    if missing:
        raise SystemExit("Missing screenshots: " + ", ".join(missing))


if __name__ == "__main__":
    main()
