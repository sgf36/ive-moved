from pathlib import Path
import re
from datetime import datetime

print(datetime.now().strftime("%H:%M:%S"))
text = Path(r"C:\Users\SpencerFields\ive-moved\lib\l10n\locale_packs.dart").read_text(
    encoding="utf-8"
)
m = re.search(r"localePacks = \{(.*?)\};", text, re.S)
keys = re.findall(r"'([^']+)':", m.group(1))
print("packs", len(keys))
print(",".join(sorted(keys)))
