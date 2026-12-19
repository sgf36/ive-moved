# -*- coding: utf-8 -*-
"""Independent verification for th / vi / id / hi packs."""
from __future__ import annotations

import json
import re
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

for lang in ("th", "vi", "id", "hi"):
    pack = json.loads((ROOT / "scripts" / "i18n" / f"{lang}.json").read_text(encoding="utf-8"))
    assert len(pack) == 322, (lang, len(pack))
    assert set(pack) == set(EN), lang
    leftovers = [k for k in pack if k not in KEEP and pack[k] == EN[k]]
    assert not leftovers, (lang, leftovers)
    for k in KEEP:
        assert pack[k] == EN[k], (lang, k)
    for k, en_v in EN.items():
        assert sorted(PH.findall(en_v)) == sorted(PH.findall(pack[k])), (lang, k)
        if BRAND in en_v or BRAND_CURLY in en_v:
            assert BRAND in pack[k] or BRAND_CURLY in pack[k], (lang, k)
            # Prefer straight apostrophe brand present
            assert BRAND in pack[k], (lang, k, "straight brand missing")
    print(f"{lang}: keys={len(pack)} leftovers=0 keep_ok brand_ok placeholders_ok")

print("VERIFY OK")
