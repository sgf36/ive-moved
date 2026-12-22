"""Generate Partner Center + Mac App Store listing copy for every app locale.

Writes:
  packaging/store_app/listings.json          — Partner Center codes
  packaging/mas/listings.json                — App Store Connect codes

Brand \"I've Moved\" stays untranslated in titles.
"""

from __future__ import annotations

import json
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT_PC = Path(__file__).resolve().parent / "store_app" / "listings.json"
OUT_MAS = Path(__file__).resolve().parent / "mas" / "listings.json"
BRAND = "I've Moved"

EN = {
    "title": BRAND,
    # App Store Connect subtitle max 30 characters. Do not clip with an ellipsis.
    "subtitle": "Guided move off old email",
    "shortDescription": (
        "Guided migration off an old email: setup, logins, tell people."
    ),
    "description": (
        "I've Moved coaches you as you leave an old email address. Set up "
        "both inboxes, import a password-manager CSV, and read mail once. Then "
        "unlock a guided 90-day run for that address: open change-email pages, "
        "track outcomes, draft provider requests, and tell people the new "
        "address after you approve each message. Mail and passwords stay on "
        "your computer. This is a guided migration utility — not an unattended "
        "login changer and not a bank autofill tool.\n\n"
        "Optional AI assistant: if you add your own API key in Settings, I've Moved "
        "can suggest next steps using live generative AI. Suggestions appear only "
        "when you ask, and every AI action still needs your consent. Report "
        "inappropriate AI-generated content to the publisher at the support contact "
        "shown on this listing."
    ),
    "keywords": ["email", "migration", "forwarding", "outlook", "gmail"],
    "privacyPolicyUrl": "https://ivemoved.spencerfields.com/privacy.html",
    "supportUrl": "https://ivemoved.spencerfields.com/contact.html",
    "marketingUrl": "https://ivemoved.spencerfields.com/",
    "supportContact": "Apps@spencerfields.com",
}

# Flutter pack key -> (Partner Center listing code, MAS / ASC code, gtx tl)
# App ships these packs (+ English). PC/MAS codes follow store conventions.
LOCALE_MAP: dict[str, tuple[str, str, str]] = {
    "en": ("en-us", "en-US", "en"),
    "es": ("es", "es-ES", "es"),
    "fr": ("fr", "fr-FR", "fr"),
    "de": ("de", "de-DE", "de"),
    "it": ("it", "it", "it"),
    "pt": ("pt", "pt-PT", "pt"),
    "nl": ("nl", "nl-NL", "nl"),
    "ja": ("ja", "ja", "ja"),
    "zh_Hans": ("zh-hans", "zh-Hans", "zh-CN"),
    "zh_Hant": ("zh-hant", "zh-Hant", "zh-TW"),
    "ar": ("ar", "ar-SA", "ar"),
    "ko": ("ko", "ko", "ko"),
    "pl": ("pl", "pl", "pl"),
    "ru": ("ru", "ru", "ru"),
    "sv": ("sv", "sv", "sv"),
    "nb": ("nb", "no", "no"),  # ASC uses no for Bokmål
    "he": ("he", "he", "iw"),
    "da": ("da", "da", "da"),
    "fi": ("fi", "fi", "fi"),
    "cs": ("cs", "cs", "cs"),
    "hu": ("hu", "hu", "hu"),
    "ro": ("ro", "ro", "ro"),
    "el": ("el", "el", "el"),
    "tr": ("tr", "tr", "tr"),
    "uk": ("uk", "uk", "uk"),
    "th": ("th", "th", "th"),
    "vi": ("vi", "vi", "vi"),
    "id": ("id", "id", "id"),
    "hi": ("hi", "hi", "hi"),
    "sk": ("sk", "sk", "sk"),
    "bg": ("bg", "bg", "bg"),
    "hr": ("hr", "hr", "hr"),
    "lt": ("lt", "lt", "lt"),
    "ms": ("ms", "ms", "ms"),
    "fa": ("fa", "fa", "fa"),
    "et": ("et", "et", "et"),
    "lv": ("lv", "lv", "lv"),
    "sl": ("sl", "sl", "sl"),
    "ca": ("ca", "ca", "ca"),
    "ur": ("ur", "ur", "ur"),
    "bn": ("bn", "bn", "bn"),
    "fil": ("fil", "fil", "tl"),
    "af": ("af", "af", "af"),
    "sq": ("sq", "sq", "sq"),
    "sw": ("sw", "sw", "sw"),
    "gl": ("gl", "gl", "gl"),
    "eu": ("eu", "eu", "eu"),
    "is": ("is", "is", "is"),
    "cy": ("cy", "cy", "cy"),
    "ne": ("ne", "ne", "ne"),
    "ta": ("ta", "ta", "ta"),
}

# App Store Connect subtitle max 30 characters. Machine translation plus
# clipping produced fragments such as "Eliminación guiada de".
SUBTITLES: dict[str, str] = {
    "en-US": "Guided move off old email",
    "es-ES": "Mudanza guiada de correo",
    "fr-FR": "Quitter un ancien e-mail",
    "de-DE": "Umzug von alter E-Mail",
    "it": "Trasloco guidato email",
    "pt-PT": "Mudança guiada de email",
    "nl-NL": "Verhuizing van oude mail",
    "ja": "古いメールからの移行案内",
    "zh-Hans": "从旧邮箱迁出指南",
    "zh-Hant": "從舊郵箱遷出指南",
    "ar-SA": "انتقال موجّه من بريد قديم",
    "ko": "이전 이메일에서 옮기기",
    "pl": "Przeprowadzka ze starej poczty",
    "ru": "Переезд со старой почты",
    "sv": "Flytt från gammal e-post",
    "no": "Flytting fra gammel e-post",
    "he": "מעבר מודרך ממייל ישן",
    "da": "Flytning fra gammel mail",
    "fi": "Muutto vanhasta postista",
    "cs": "Přesun ze starého e-mailu",
    "hu": "Költözés a régi e-mailről",
    "ro": "Mutare de pe e-mail vechi",
    "el": "Μετακόμιση από παλιό email",
    "tr": "Eski e-postadan taşınma",
    "uk": "Переїзд зі старої пошти",
    "th": "ย้ายออกจากอีเมลเก่า",
    "vi": "Chuyển khỏi email cũ",
    "id": "Pindah dari email lama",
    "hi": "पुराने ईमेल से स्थानांतरण",
    "sk": "Presun zo starého e-mailu",
    "bg": "Преместване от стар имейл",
    "hr": "Selidba sa stare e-pošte",
    "lt": "Išsikėlimas iš seno pašto",
    "ms": "Pindah dari e-mel lama",
    "fa": "انتقال از ایمیل قدیمی",
    "et": "Kolimine vanalt e-postilt",
    "lv": "Pārcelšanās no vecā pasta",
    "sl": "Selitev s stare e-pošte",
    "ca": "Mudança des d'un correu antic",
    "ur": "پرانے ای میل سے منتقلی",
    "bn": "পুরনো ইমেইল থেকে সরানো",
    "fil": "Lumipat mula lumang email",
    "af": "Trek weg van ou e-pos",
    "sq": "Lëvizje nga email i vjetër",
    "sw": "Hama kutoka barua pepe",
    "gl": "Mudanza desde correo antigo",
    "eu": "Posta zaharretik mugitzea",
    "is": "Flutningur frá gömlum pósti",
    "cy": "Symud o hen e-bost",
    "ne": "पुरानो इमेलबाट सर्ने",
    "ta": "பழைய மின்னஞ்சலை விட்டு மாறு",
}


def gtx(text: str, tl: str) -> str:
    if tl == "en":
        return text
    protected = text.replace(BRAND, "IVEMOVEDBRAND")
    q = urllib.parse.urlencode(
        {"client": "gtx", "sl": "en", "tl": tl, "dt": "t", "q": protected}
    )
    url = "https://translate.googleapis.com/translate_a/single?" + q
    last: Exception | None = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(
                url, headers={"User-Agent": "IveMoved-AppListings/1.0"}
            )
            with urllib.request.urlopen(req, timeout=30) as r:
                data = json.loads(r.read().decode())
            out = "".join(part[0] for part in data[0] if part and part[0])
            return (
                out.replace("IVEMOVEDBRAND", BRAND)
                .replace("IVE MOVEDBRAND", BRAND)
                .replace("I'VE MOVED", BRAND)
            )
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(1.2 * (attempt + 1))
    raise SystemExit(f"gtx failed {tl}: {last}")


def clip(text: str, limit: int) -> str:
    text = text.strip()
    if len(text) <= limit:
        return text
    return text[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,.;:") + "…"


def main() -> None:
    pc: dict[str, dict] = {
        "en-us": {
            "title": EN["title"],
            "shortDescription": EN["shortDescription"],
            "description": EN["description"],
            "keywords": EN["keywords"],
            "privacyPolicyUrl": EN["privacyPolicyUrl"],
            "supportContact": EN["supportContact"],
            "packKey": "en",
        }
    }
    mas: dict[str, dict] = {
        "en-US": {
            "name": EN["title"],
            "subtitle": EN["subtitle"],
            "promotionalText": "",
            "description": EN["description"],
            "keywords": ",".join(EN["keywords"])[:100],
            "supportUrl": EN["supportUrl"],
            "marketingUrl": EN["marketingUrl"],
            "privacyPolicyUrl": EN["privacyPolicyUrl"],
            "packKey": "en",
        }
    }

    for pack, (pc_code, mas_code, tl) in LOCALE_MAP.items():
        if pack == "en":
            continue
        print(f"  {pack} -> PC {pc_code} / MAS {mas_code}")
        short = clip(gtx(EN["shortDescription"], tl), 256)
        desc = gtx(EN["description"], tl)
        # Keep brand as title everywhere.
        title = BRAND
        keywords = []
        for kw in EN["keywords"]:
            # Brand / product names stay English. Translating "outlook" produced
            # perspectiva / veduta / panorama on earlier runs.
            if kw.lower() in {"outlook", "gmail", "forwarding"}:
                keywords.append(kw)
            else:
                keywords.append(gtx(kw, tl).strip() or kw)
        pc[pc_code] = {
            "title": title,
            "shortDescription": short,
            "description": desc,
            "keywords": keywords[:7],
            "privacyPolicyUrl": EN["privacyPolicyUrl"],
            "supportContact": EN["supportContact"],
            "packKey": pack,
        }
        mas[mas_code] = {
            "name": title,
            "subtitle": SUBTITLES[mas_code],
            "promotionalText": "",
            "description": desc,
            "keywords": ",".join(keywords)[:100],
            "supportUrl": EN["supportUrl"],
            "marketingUrl": EN["marketingUrl"],
            "privacyPolicyUrl": EN["privacyPolicyUrl"],
            "packKey": pack,
        }
        time.sleep(0.35)

    OUT_PC.parent.mkdir(parents=True, exist_ok=True)
    OUT_MAS.parent.mkdir(parents=True, exist_ok=True)
    meta = {
        "brand": BRAND,
        "applicationCategory": "Productivity",
        "priceId": "Free",
        "privacyPolicyUrl": EN["privacyPolicyUrl"],
        "listings": pc,
    }
    OUT_PC.write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    OUT_MAS.write_text(
        json.dumps({"brand": BRAND, "listings": mas}, indent=2, ensure_ascii=False)
        + "\n",
        encoding="utf-8",
    )
    print(f"PC listings: {len(pc)} -> {OUT_PC}")
    print(f"MAS listings: {len(mas)} -> {OUT_MAS}")


if __name__ == "__main__":
    main()
