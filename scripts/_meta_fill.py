import json
import re
from pathlib import Path

en = json.loads(Path("scripts/_en_map.json").read_text(encoding="utf-8"))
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
keys = [k for k in en if k not in KEEP]
print("fill_keys", len(keys))
Path("scripts/i18n/_fill_keys.txt").write_text("\n".join(keys), encoding="utf-8")
brand = [
    k
    for k, v in en.items()
    if "I've Moved" in v or "I’ve Moved" in v
]
print("brand keys", len(brand))
for k in brand:
    print("BRAND", k)
ph = re.compile(r"\{[a-z]+\}")
for k in keys:
    ps = ph.findall(en[k])
    if ps:
        print("PH", k, ps)
