"""Turn a fresh Partner Center add-on export into a multi-language import CSV.

Same path Claude used for Dawnlist: add-on listings have no screenshots, so a
single CSV is correct (not a folder). Always start from a FRESH export of the
CURRENT submission — a stale base is rejected with "Please export your listings
again."

  py packaging/build_addon_listing_import.py <fresh-export.csv>

Writes packaging/store_addon/listing-import.csv
"""

from __future__ import annotations

import argparse
import csv
import io
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LISTINGS_PATH = ROOT / "store_addon" / "listings.json"
OUT_DEFAULT = ROOT / "store_addon" / "listing-import.csv"

# Partner Center add-on columns proven on this seller account (EasyPost durable
# add-on). Extra app packs (nb, da, zh-hant, …) are omitted — they caused
# CommitFailed InvalidState on this account.
STORE_LANGUAGES = [
    "en",
    "zh-hans",
    "hi",
    "es",
    "fr",
    "ar",
    "bn",
    "pt",
    "ru",
    "ur",
    "id",
    "de",
    "ja",
    "tr",
    "ta",
    "vi",
    "ko",
    "fa",
    "sw",
    "it",
    "th",
    "uk",
    "pl",
    "ms",
    "nl",
    "ne",
    "ro",
    "hr",
    "el",
    "hu",
    "cs",
    "he",
    "sv",
]

# listings.json key for each Partner Center column.
OURS_FOR = {
    "en-us": "en",
    "en": "en",
}

FIELD_KEYS = {"Title": "title", "Description": "description"}


def ours(store_code: str) -> str:
    return OURS_FOR.get(store_code, store_code)


def load_listings() -> dict[str, dict]:
    data = json.loads(LISTINGS_PATH.read_text(encoding="utf-8"))
    return data.get("listings") or {}


def build(export: Path, out: Path) -> int:
    text = export.read_text(encoding="utf-8-sig")
    rows = list(csv.reader(io.StringIO(text)))
    if not rows or rows[0][:1] != ["Field"]:
        raise SystemExit(
            f"{export} does not look like a Partner Center export "
            f"(first cell is {rows[0][:1] if rows else 'empty'!r})"
        )
    header = rows[0]
    if len(header) < 4:
        raise SystemExit("The export has no structural columns.")
    lead = header[:4]  # Field, ID, Type, default — copy untouched

    listings = load_listings()
    langs: list[str] = []
    missing: list[str] = []
    for code in STORE_LANGUAGES:
        key = ours(code)
        if key in listings:
            langs.append(code)
        else:
            missing.append(code)
    if not langs:
        raise SystemExit("listings.json has none of the Store language columns.")
    if missing:
        print(f"note: skipped {len(missing)} Store column(s) with no copy: "
              f"{', '.join(missing)}")

    out_rows = [lead + langs]
    for row in rows[1:]:
        if not any(cell.strip() for cell in row):
            continue
        field = row[0]
        key = FIELD_KEYS.get(field)
        if key is None:
            existing = row[4] if len(row) > 4 else ""
            out_rows.append(row[:4] + [existing] * len(langs))
            continue
        cells = []
        for code in langs:
            entry = listings[ours(code)]
            cells.append(entry[key])
        out_rows.append(row[:4] + cells)

    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("w", encoding="utf-8-sig", newline="") as fh:
        csv.writer(fh, lineterminator="\r\n").writerows(out_rows)

    print(out)
    print(f"  {len(out_rows) - 1} field row(s), {len(langs)} languages")
    for row in out_rows[1:]:
        if row[0] in FIELD_KEYS:
            longest = max(len(c) for c in row[4:])
            print(f"  {row[0]:<12} longest {longest} characters")
            if row[0] == "Title" and longest > 100:
                raise SystemExit("Title over 100 characters")
            if row[0] == "Description" and longest > 200:
                raise SystemExit("Description over 200 characters")
    return 0


def main(argv=None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("export", type=Path, help="fresh add-on Export listings CSV")
    p.add_argument("-o", "--out", type=Path, default=OUT_DEFAULT)
    args = p.parse_args(argv)
    if not args.export.exists():
        raise SystemExit(f"Not found: {args.export}")
    return build(args.export, args.out)


if __name__ == "__main__":
    raise SystemExit(main())
