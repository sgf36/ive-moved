"""What's New for App Store version 2.1.0, one sentence per listing locale."""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _gen_new_langs_mt import gtx_translate
from _repair_i18n_mt import LANG_MAP

ROOT = Path(__file__).resolve().parents[1]
LISTINGS = ROOT / "packaging" / "mas" / "listings.json"
OUT = ROOT / "packaging" / "mas" / "whats_new.json"

EN = (
    "Version 2.1 lets you paste a page URL when helping the next person, "
    "skip password-manager logins already on the new address, and remove "
    "logins or people from the list."
)


def main() -> None:
    listings = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    out: dict[str, str] = {}
    for locale, row in listings.items():
        pack = row["packKey"]
        if pack == "en":
            text = EN
        else:
            text = gtx_translate(EN, LANG_MAP[pack]).strip()
        if "2.1" not in text and "2,1" not in text:
            text = EN
        out[locale] = text
        print(f"{locale}\t{text}", flush=True)
    out["en-GB"] = EN
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(out)} locales")


if __name__ == "__main__":
    main()
