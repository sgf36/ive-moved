import json
from pathlib import Path

from _write_fill_helpers import BRAND, BRAND_CURLY, EN, KEEP

print("=== fills ===")
for lang in [
    "it",
    "pt",
    "nl",
    "ja",
    "zh_Hans",
    "zh_Hant",
    "ar",
    "ko",
    "pl",
    "ru",
    "sv",
    "nb",
    "he",
]:
    fill = json.loads(Path(f"i18n/{lang}.fill.json").read_text(encoding="utf-8"))
    merged = json.loads(Path(f"i18n/{lang}.json").read_text(encoding="utf-8"))
    keep_ok = all(merged[k] == EN[k] for k in KEEP)
    brand_ok = True
    for k, v in EN.items():
        if BRAND in v or BRAND_CURLY in v:
            if BRAND not in merged[k] and BRAND_CURLY not in merged[k]:
                brand_ok = False
                print(lang, "brand fail", k)
    print(
        f"{lang}: fill={len(fill)} merged={len(merged)} keep={keep_ok} "
        f"brand={brand_ok} csv={merged['csvHint']!r}"
    )

print("=== all packs ===")
for lang in [
    "es",
    "fr",
    "de",
    "it",
    "pt",
    "nl",
    "ja",
    "zh_Hans",
    "zh_Hant",
    "ar",
    "ko",
    "pl",
    "ru",
    "sv",
    "nb",
    "he",
]:
    m = json.loads(Path(f"i18n/{lang}.json").read_text(encoding="utf-8"))
    print(lang, len(m), set(m) == set(EN))
