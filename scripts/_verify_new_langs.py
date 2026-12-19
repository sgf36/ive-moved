import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EN = json.loads((ROOT / "scripts" / "_en_map.json").read_text(encoding="utf-8"))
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
STAY = {
    "csvHint",
    "vaultLinkCsvShort",
    "vaultLinkDetailAccount",
    "vaultLinkDetailBwSession",
    "fastmailMailbox",
    "gmxMailbox",
    "host",
}
langs = [
    "da",
    "fi",
    "cs",
    "hu",
    "ro",
    "el",
    "tr",
    "uk",
    "th",
    "vi",
    "id",
    "hi",
    "sk",
    "bg",
    "hr",
    "lt",
    "ms",
    "fa",
    "et",
    "lv",
    "sl",
    "ca",
    "ur",
    "bn",
    "fil",
    "af",
    "sq",
    "sw",
    "gl",
    "eu",
    "is",
    "cy",
    "ne",
    "ta",
]
ok = True
for lang in langs:
    p = ROOT / "scripts" / "i18n" / f"{lang}.json"
    if not p.exists():
        print(lang, "MISSING")
        ok = False
        continue
    d = json.loads(p.read_text(encoding="utf-8"))
    miss = set(EN) - set(d)
    left = [
        k
        for k, v in d.items()
        if k not in KEEP and k not in STAY and v == EN[k]
    ]
    brand_bad = []
    for k, v in EN.items():
        if "I've Moved" in v or "I’ve Moved" in v:
            got = d.get(k, "")
            if "I've Moved" not in got and "I’ve Moved" not in got:
                brand_bad.append(k)
    print(
        f"{lang}: keys={len(d)} miss={len(miss)} leftovers={len(left)} brand_bad={len(brand_bad)}"
    )
    if left:
        print("  left", left[:8])
        ok = False
    if brand_bad:
        print("  brand", brand_bad[:5])
        ok = False
    if miss:
        ok = False
if not ok:
    raise SystemExit(1)
print("all new langs ok")
