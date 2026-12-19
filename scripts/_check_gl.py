import json
from pathlib import Path

EN = json.loads(Path("_en_map.json").read_text(encoding="utf-8"))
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
d = json.loads(Path("i18n/gl.json").read_text(encoding="utf-8"))
left = [k for k, v in d.items() if k not in KEEP and k not in STAY and v == EN[k]]
brand_bad = []
for k, v in EN.items():
    if "I've Moved" in v or "I’ve Moved" in v:
        got = d.get(k, "")
        if "I've Moved" not in got and "I’ve Moved" not in got:
            brand_bad.append(k)
print("keys", len(d), "left", len(left), left, "brand", brand_bad)
