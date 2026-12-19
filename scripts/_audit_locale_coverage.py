"""Compare shipped packs vs JSON sources and common Material gaps."""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
I18N = ROOT / "scripts" / "i18n"
PACKS = ROOT / "lib" / "l10n" / "locale_packs.dart"

# Approximate Flutter Material language codes (plus fil; zh handled as scripts).
COMMON = [
    "af",
    "am",
    "ar",
    "as",
    "az",
    "be",
    "bg",
    "bn",
    "bs",
    "ca",
    "cs",
    "cy",
    "da",
    "de",
    "el",
    "en",
    "es",
    "et",
    "eu",
    "fa",
    "fi",
    "fil",
    "fr",
    "gl",
    "gu",
    "he",
    "hi",
    "hr",
    "hu",
    "hy",
    "id",
    "is",
    "it",
    "ja",
    "ka",
    "kk",
    "km",
    "kn",
    "ko",
    "ky",
    "lo",
    "lt",
    "lv",
    "mk",
    "ml",
    "mn",
    "mr",
    "ms",
    "my",
    "nb",
    "ne",
    "nl",
    "or",
    "pa",
    "pl",
    "pt",
    "ro",
    "ru",
    "si",
    "sk",
    "sl",
    "sq",
    "sr",
    "sv",
    "sw",
    "ta",
    "te",
    "th",
    "tr",
    "uk",
    "ur",
    "uz",
    "vi",
    "zh_Hans",
    "zh_Hant",
]


def main() -> None:
    text = PACKS.read_text(encoding="utf-8")
    m = re.search(r"localePacks = \{(.*?)\};", text, re.S)
    assert m
    dart = set(re.findall(r"'([^']+)':", m.group(1)))
    jsons = {
        p.stem
        for p in I18N.glob("*.json")
        if "." not in p.stem and not p.name.startswith("_")
    }
    print(f"dart packs: {len(dart)}")
    print(f"json packs: {len(jsons)}")
    if dart - jsons:
        print("in dart missing json:", sorted(dart - jsons))
    if jsons - dart:
        print("in json missing dart:", sorted(jsons - dart))
    missing = [c for c in COMMON if c not in dart and c != "en"]
    print("missing common Material-ish:", ", ".join(missing))
    # Spot-check brand in a few packs
    en = json.loads((ROOT / "scripts" / "_en_map.json").read_text(encoding="utf-8"))
    brand_keys = [k for k, v in en.items() if "I've Moved" in v or "I’ve Moved" in v]
    for lang in sorted(dart)[:3] + ["gl", "bn", "fil", "ur", "fa"]:
        if lang not in dart:
            continue
        data = json.loads((I18N / f"{lang}.json").read_text(encoding="utf-8"))
        bad = [
            k
            for k in brand_keys
            if "I've Moved" not in data.get(k, "")
            and "I’ve Moved" not in data.get(k, "")
        ]
        if bad:
            print(f"{lang} brand issues:", bad[:5])
    print("audit ok")


if __name__ == "__main__":
    main()
