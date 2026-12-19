# -*- coding: utf-8 -*-
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
gen = ROOT / "scripts" / "_gen_th_vi_id_hi.py"
ns = {"__file__": str(gen), "__name__": "__not_main__"}
src = gen.read_text(encoding="utf-8")
code = src.split('print("ID keys"')[0]
exec(compile(code, str(gen), "exec"), ns)
EN = json.loads((ROOT / "scripts" / "_en_map.json").read_text(encoding="utf-8"))
KEEP = ns["KEEP"]
for lang, d in [("id", ns["ID"]), ("vi", ns["VI"])]:
    missing = [k for k in EN if k not in KEEP and k not in d]
    extra = [k for k in d if k not in EN]
    print(lang, "translated", len(d), "missing", len(missing), "extra", len(extra))
    if missing:
        print("  miss", missing)
    if extra:
        print("  extra", extra)
