"""Generate Partner Center add-on listing title/description for all app locales.

Keeps brand \"I've Moved\" untranslated. Writes store_addon/listings.json.
"""

from __future__ import annotations

import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

OUT = Path(__file__).resolve().parent / "store_addon" / "listings.json"
BRAND = "I've Moved"

EN_TITLE_SUFFIX = "guided run"
# Partner Center add-on description hard limit is 200 characters. Keep English
# short so MT expansions still fit; gen script also truncates to 200.
EN_DESCRIPTION = (
    "90-day guided migration for one old email: inventory senders, open "
    "change-email pages, track progress, draft notices. Viewing the list is free."
)

# Flutter localePacks key -> (Partner Center listing code, Google gtx tl)
# Only languages the app ships packs for (+ English).
LOCALE_MAP: dict[str, tuple[str, str]] = {
    "en": ("en", "en"),
    "es": ("es", "es"),
    "fr": ("fr", "fr"),
    "de": ("de", "de"),
    "it": ("it", "it"),
    "pt": ("pt", "pt"),
    "nl": ("nl", "nl"),
    "ja": ("ja", "ja"),
    "zh_Hans": ("zh-hans", "zh-CN"),
    "zh_Hant": ("zh-hant", "zh-TW"),
    "ar": ("ar", "ar"),
    "ko": ("ko", "ko"),
    "pl": ("pl", "pl"),
    "ru": ("ru", "ru"),
    "sv": ("sv", "sv"),
    "nb": ("nb", "no"),
    "he": ("he", "iw"),
    "da": ("da", "da"),
    "fi": ("fi", "fi"),
    "cs": ("cs", "cs"),
    "hu": ("hu", "hu"),
    "ro": ("ro", "ro"),
    "el": ("el", "el"),
    "tr": ("tr", "tr"),
    "uk": ("uk", "uk"),
    "th": ("th", "th"),
    "vi": ("vi", "vi"),
    "id": ("id", "id"),
    "hi": ("hi", "hi"),
    "sk": ("sk", "sk"),
    "bg": ("bg", "bg"),
    "hr": ("hr", "hr"),
    "lt": ("lt", "lt"),
    "ms": ("ms", "ms"),
    "fa": ("fa", "fa"),
    "et": ("et", "et"),
    "lv": ("lv", "lv"),
    "sl": ("sl", "sl"),
    "ca": ("ca", "ca"),
    "ur": ("ur", "ur"),
    "bn": ("bn", "bn"),
    "fil": ("fil", "tl"),
    "af": ("af", "af"),
    "sq": ("sq", "sq"),
    "sw": ("sw", "sw"),
    "gl": ("gl", "gl"),
    "eu": ("eu", "eu"),
    "is": ("is", "is"),
    "cy": ("cy", "cy"),
    "ne": ("ne", "ne"),
    "ta": ("ta", "ta"),
}


def gtx_translate(text: str, tl: str) -> str:
    if tl == "en":
        return text
    q = urllib.parse.urlencode(
        {"client": "gtx", "sl": "en", "tl": tl, "dt": "t", "q": text}
    )
    url = "https://translate.googleapis.com/translate_a/single?" + q
    last_err: Exception | None = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(
                url, headers={"User-Agent": "IveMoved-AddonListings/1.0"}
            )
            with urllib.request.urlopen(req, timeout=30) as r:
                data = json.loads(r.read().decode())
            return "".join(part[0] for part in data[0] if part and part[0])
        except Exception as e:  # noqa: BLE001
            last_err = e
            time.sleep(1.2 * (attempt + 1))
    raise SystemExit(f"gtx failed for {tl}: {last_err}")


def ensure_brand(title: str) -> str:
    # Title must lead with the brand name untranslated.
    if title.startswith(BRAND):
        return title
    # Strip accidental translated brand fragments at start
    cleaned = re.sub(r"^\s*", "", title)
    return f"{BRAND} — {cleaned}"


def clip_desc(text: str, limit: int = 200) -> str:
    text = text.strip()
    if len(text) <= limit:
        return text
    cut = text[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,.;:")
    return cut + "…"


def main() -> None:
    listings: dict[str, dict[str, str]] = {
        "en": {
            "title": f"{BRAND} — {EN_TITLE_SUFFIX}",
            "description": EN_DESCRIPTION,
        }
    }
    for pack_key, (pc_code, gtx_tl) in LOCALE_MAP.items():
        if pack_key == "en":
            continue
        print(f"  {pack_key} -> {pc_code} ({gtx_tl})")
        suffix = gtx_translate(EN_TITLE_SUFFIX, gtx_tl).strip()
        desc = clip_desc(gtx_translate(EN_DESCRIPTION, gtx_tl))
        # Keep brand literal; join with an em dash like English.
        title = ensure_brand(f"{BRAND} — {suffix}")
        listings[pc_code] = {"title": title, "description": desc}
        time.sleep(0.35)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        json.dumps(
            {
                "brand": BRAND,
                "priceTier": "Tier1202",
                "priceNote": "Tier1202 == GBP 49.99 / USD 59.99 on Partner Center conversion table; other markets follow Microsoft's corresponding values.",
                "listings": listings,
            },
            indent=2,
            ensure_ascii=False,
        )
        + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {OUT} with {len(listings)} locales")


if __name__ == "__main__":
    main()
