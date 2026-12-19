import json
import re
from pathlib import Path

packs_src = Path("lib/l10n/locale_packs.dart").read_text(encoding="utf-8")
en = json.loads(Path("scripts/_en_map.json").read_text(encoding="utf-8"))
lang_by_var = {}
m = re.search(
    r"const Map<String, Map<String, String>> localePacks = \{(.*?)\};",
    packs_src,
    re.S,
)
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
    for em in re.finditer(r"'([^']+)':\s*'((?:\\'|[^'])*)'", body):
        data[em.group(1)] = em.group(2).replace("\\'", "'").replace("\\n", "\n")
    translated = sum(1 for k, v in data.items() if k in en and v != en[k])
    same = sum(1 for k, v in data.items() if k in en and v == en[k])
    print(f"{lang}: keys={len(data)} translated={translated} same_as_en={same}")
