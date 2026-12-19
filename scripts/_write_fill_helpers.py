"""Helpers to validate and write {lang}.fill.json packs."""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
I18N = ROOT / "scripts" / "i18n"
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
BRAND = "I've Moved"
BRAND_CURLY = "I’ve Moved"
PH = re.compile(r"\{[a-zA-Z_]+\}")


def expected_keys() -> list[str]:
    return [k for k in EN if k not in KEEP]


def validate(lang: str, fill: dict[str, str]) -> None:
    exp = set(expected_keys())
    got = set(fill)
    if got != exp:
        missing = sorted(exp - got)
        extra = sorted(got - exp)
        raise SystemExit(
            f"{lang}: key mismatch missing={missing[:10]} extra={extra[:10]} "
            f"({len(missing)} missing, {len(extra)} extra)"
        )
    for k, v in fill.items():
        en_v = EN[k]
        # Order may differ by language; require the same multiset of placeholders.
        if sorted(PH.findall(en_v)) != sorted(PH.findall(v)):
            raise SystemExit(f"{lang}:{k} placeholder mismatch {PH.findall(en_v)} vs {PH.findall(v)}")
        if (BRAND in en_v or BRAND_CURLY in en_v) and BRAND not in v and BRAND_CURLY not in v:
            raise SystemExit(f"{lang}:{k} lost brand")
        if k == "csvHint" and v != "title,url,username,password":
            raise SystemExit(f"{lang}:csvHint must stay English columns")
        if v == en_v and k not in {"csvHint", "vaultLinkCsvShort", "host", "icloudMailbox", "yahooMailbox", "aolMailbox", "zohoMailbox", "fastmailMailbox", "gmxMailbox"}:
            # allow a few intentional same-as-English product labels
            pass


def write_fill(lang: str, fill: dict[str, str]) -> Path:
    # Preserve EN key order for readability
    ordered = {k: fill[k] for k in expected_keys()}
    validate(lang, ordered)
    dest = I18N / f"{lang}.fill.json"
    dest.write_text(json.dumps(ordered, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest.name} ({len(ordered)} keys)")
    return dest
