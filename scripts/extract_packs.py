import json
import re
from pathlib import Path

packs_src = Path("lib/l10n/locale_packs.dart").read_text(encoding="utf-8")
en = json.loads(Path("scripts/_en_map.json").read_text(encoding="utf-8"))
outdir = Path("scripts/i18n")
outdir.mkdir(exist_ok=True)

# Map pack var -> lang code from localePacks map
lang_by_var = {}
m = re.search(r"const Map<String, Map<String, String>> localePacks = \{(.*?)\};", packs_src, re.S)
for km in re.finditer(r"'([^']+)':\s*(\w+)", m.group(1)):
    lang_by_var[km.group(2)] = km.group(1)

parts = re.split(r"const Map<String, String> (\w+) = \{", packs_src)
i = 1
while i < len(parts):
    var = parts[i]
    body = parts[i + 1].split("};", 1)[0]
    i += 2
    if var not in lang_by_var:
        continue
    lang = lang_by_var[var]
    data = {}
    pos = 0
    pattern = re.compile(r"'([^']+)':\s*'")
    while True:
        mm = pattern.search(body, pos)
        if not mm:
            break
        k = mm.group(1)
        j = mm.end()
        buf = []
        while j < len(body):
            c = body[j]
            if c == "\\" and j + 1 < len(body):
                nxt = body[j + 1]
                if nxt == "n":
                    buf.append("\n")
                elif nxt == "'":
                    buf.append("'")
                elif nxt == "\\":
                    buf.append("\\")
                else:
                    buf.append(nxt)
                j += 2
                continue
            if c == "'":
                break
            buf.append(c)
            j += 1
        data[k] = "".join(buf)
        pos = j + 1
    Path(outdir / f"{lang}.partial.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    miss = [k for k in en if k not in data]
    Path(outdir / f"{lang}.missing.txt").write_text("\n".join(miss), encoding="utf-8")
    print(lang, "have", len(data), "miss", len(miss))
