import json
from pathlib import Path

import zhconv

from _write_fill_helpers import write_fill

hans = json.loads(Path("i18n/zh_Hans.fill.json").read_text(encoding="utf-8"))
hant = {k: zhconv.convert(v, "zh-hant") for k, v in hans.items()}
# Ensure brand spelling stays straight apostrophe if present
for k, v in list(hant.items()):
    hant[k] = v.replace("I’ve Moved", "I've Moved")
write_fill("zh_Hant", hant)
print(hant["tagline"])
print(hant["settings"])
