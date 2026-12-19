import json
import re
from pathlib import Path

I18N = Path(__file__).resolve().parent / "i18n"
EN = json.loads((Path(__file__).resolve().parent / "_en_map.json").read_text(encoding="utf-8"))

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
    "csvHint",
    "vaultLinkCsvShort",
    "vaultLinkDetailAccount",
    "vaultLinkDetailBwSession",
    "fastmailMailbox",
    "gmxMailbox",
}
BRAND = "I've Moved"
BRAND_CURLY = "I’ve Moved"
PH = re.compile(r"\{[a-zA-Z_]+\}")

langs = ["ro", "el", "tr", "uk"]
for lang in langs:
    path = I18N / f"{lang}.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    missing = sorted(set(EN) - set(data))
    extra = sorted(set(data) - set(EN))
    english_left = []
    keep_bad = []
    brand_bad = []
    ph_bad = []
    for k, en_v in EN.items():
        if k not in data:
            continue
        v = data[k]
        if k in KEEP:
            if v != en_v:
                keep_bad.append((k, repr(v), repr(en_v)))
            continue
        if v == en_v:
            english_left.append(k)
        if sorted(PH.findall(en_v)) != sorted(PH.findall(v)):
            ph_bad.append((k, PH.findall(en_v), PH.findall(v)))
        if (BRAND in en_v or BRAND_CURLY in en_v) and BRAND not in v and BRAND_CURLY not in v:
            brand_bad.append(k)
    print(f"=== {lang} ===")
    print(f"keys={len(data)} match_en={set(data) == set(EN)}")
    print(f"missing={missing[:8]} extra={extra[:8]}")
    print(f"english_left={len(english_left)} {english_left}")
    print(f"keep_bad={keep_bad}")
    print(f"brand_bad={brand_bad}")
    print(f"ph_bad={ph_bad[:8]}")
