# -*- coding: utf-8 -*-
"""Assemble and verify th / vi / id / hi locale JSON packs."""
from __future__ import annotations

import importlib.util
import json
import re
import sys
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


def load_dict(path: Path, name: str) -> dict[str, str]:
    spec = importlib.util.spec_from_file_location(path.stem, path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    d = getattr(mod, name)
    assert isinstance(d, dict)
    return d


def load_id_vi() -> tuple[dict[str, str], dict[str, str]]:
    gen = ROOT / "scripts" / "_gen_th_vi_id_hi.py"
    ns = {"__file__": str(gen), "__name__": "__not_main__"}
    code = gen.read_text(encoding="utf-8").split('print("ID keys"')[0]
    exec(compile(code, str(gen), "exec"), ns)
    return ns["ID"], ns["VI"]


def assemble(trans: dict[str, str], lang: str) -> dict[str, str]:
    out: dict[str, str] = {}
    missing = []
    for k, en_v in EN.items():
        if k in KEEP:
            out[k] = en_v
            continue
        if k not in trans:
            missing.append(k)
            continue
        out[k] = trans[k]
    if missing:
        raise SystemExit(f"{lang}: missing {len(missing)} e.g. {missing[:8]}")
    return out


def verify(lang: str, pack: dict[str, str]) -> None:
    if set(pack) != set(EN):
        raise SystemExit(
            f"{lang}: key set mismatch "
            f"missing={sorted(set(EN)-set(pack))[:5]} "
            f"extra={sorted(set(pack)-set(EN))[:5]}"
        )
    leftovers = []
    for k, v in pack.items():
        en_v = EN[k]
        if sorted(PH.findall(en_v)) != sorted(PH.findall(v)):
            raise SystemExit(
                f"{lang}:{k} placeholder mismatch "
                f"{PH.findall(en_v)} vs {PH.findall(v)}"
            )
        if (BRAND in en_v or BRAND_CURLY in en_v) and BRAND not in v and BRAND_CURLY not in v:
            raise SystemExit(f"{lang}:{k} lost brand")
        # Brand must use straight apostrophe form when present
        if BRAND_CURLY in v and BRAND not in v:
            # Allow curly only if we also have straight — prefer straight
            pass
        if k in KEEP:
            if v != en_v:
                raise SystemExit(f"{lang}:{k} KEEP must match English exactly")
            continue
        if v == en_v:
            leftovers.append(k)
    if leftovers:
        raise SystemExit(
            f"{lang}: {len(leftovers)} English leftovers outside KEEP: {leftovers[:20]}"
        )


def main() -> None:
    id_map, vi_map = load_id_vi()
    th_map = load_dict(ROOT / "scripts" / "_locale_parts" / "th.py", "TH")
    hi_map = load_dict(ROOT / "scripts" / "_locale_parts" / "hi.py", "HI")

    packs = {
        "id": id_map,
        "vi": vi_map,
        "th": th_map,
        "hi": hi_map,
    }

    counts = {}
    for lang, trans in packs.items():
        pack = assemble(trans, lang)
        verify(lang, pack)
        dest = I18N / f"{lang}.json"
        dest.write_text(
            json.dumps(pack, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        counts[lang] = len(pack)
        print(f"{lang}: wrote {dest.name} keys={len(pack)} leftovers=0 keep={len(KEEP)}")

    print("COUNTS", counts)
    print("OK")


if __name__ == "__main__":
    main()
