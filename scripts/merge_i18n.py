"""Merge partial + fill (+ keep English product names) into complete locale JSON."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EN = json.loads((ROOT / "scripts" / "_en_map.json").read_text(encoding="utf-8"))
I18N = ROOT / "scripts" / "i18n"

KEEP = {
    "vaultKeeperOnePassword",
    "vaultKeeperBitwarden",
    "vaultKeeperLastPass",
    "vaultKeeperKeePassXc",
    "vaultKeeperDashlane",
    "vaultKeeperApplePasswords",
    "vaultKeeperChrome",
    "vaultKeeperEdge",
    "vaultKeeperFirefox",
    "vaultKeeperNordPass",
    "vaultKeeperProtonPass",
    "vaultKeeperKeeper",
}

BRAND = "I've Moved"
BRAND_CURLY = "I’ve Moved"


def _english_has_brand(text: str) -> bool:
    return BRAND in text or BRAND_CURLY in text


def _has_brand(text: str) -> bool:
    return BRAND in text or BRAND_CURLY in text


def merge(lang: str) -> dict[str, str]:
    partial_path = I18N / f"{lang}.partial.json"
    fill_path = I18N / f"{lang}.fill.json"
    partial = json.loads(partial_path.read_text(encoding="utf-8")) if partial_path.exists() else {}
    fill = json.loads(fill_path.read_text(encoding="utf-8")) if fill_path.exists() else {}
    out = {}
    missing = []
    for k, en_v in EN.items():
        if k in KEEP:
            out[k] = en_v
            continue
        # Prefer fill over partial so fills can correct incomplete overlays.
        if k in fill:
            out[k] = fill[k]
        elif k in partial:
            out[k] = partial[k]
        else:
            missing.append(k)
            continue
        if _english_has_brand(en_v) and not _has_brand(out[k]):
            raise SystemExit(f"{lang}:{k} lost brand name")
    if missing:
        raise SystemExit(f"{lang}: still missing {len(missing)} e.g. {missing[:8]}")
    if set(out) != set(EN):
        raise SystemExit(f"{lang}: key set mismatch")
    dest = I18N / f"{lang}.json"
    dest.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{lang}: wrote {dest.name} ({len(out)} keys)")
    return out


def main() -> None:
    langs = [
        "es", "fr", "de", "it", "pt", "nl", "ja", "zh_Hans", "zh_Hant",
        "ar", "ko", "pl", "ru", "sv", "nb", "he",
        "da", "fi", "cs", "hu", "ro", "el", "tr", "uk", "th", "vi", "id", "hi",
        "sk", "bg", "hr", "lt", "ms", "fa", "et", "lv", "sl", "ca", "ur",
        "bn", "fil", "af", "sq", "sw", "gl",
        "eu", "is", "cy", "ne", "ta",
    ]
    for lang in langs:
        merge(lang)


if __name__ == "__main__":
    main()
