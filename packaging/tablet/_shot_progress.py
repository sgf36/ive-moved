"""How many IOS locales already have APP_IPAD_PRO_3GEN_129 screenshots."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "mas"))
from submit_for_review import call  # noqa: E402

IOS = "3bb86d17-0c54-4bad-9d3d-513060eaf64b"
DISPLAY = "APP_IPAD_PRO_3GEN_129"
st, loc = call("GET", f"appStoreVersions/{IOS}/appStoreVersionLocalizations?limit=200")
rows = loc.get("data") or []
full = []
partial = []
empty = []
for row in rows:
    locale = row["attributes"].get("locale")
    st, sets = call("GET", f"appStoreVersionLocalizations/{row['id']}/appScreenshotSets")
    matching = [
        s
        for s in (sets.get("data") or [])
        if s["attributes"].get("screenshotDisplayType") == DISPLAY
    ]
    n = 0
    if matching:
        st, shots = call("GET", f"appScreenshotSets/{matching[0]['id']}/appScreenshots")
        n = len(shots.get("data") or [])
    if n >= 5:
        full.append(locale)
    elif n > 0:
        partial.append((locale, n))
    else:
        empty.append(locale)
print(f"full {len(full)}/{len(rows)}")
print(f"partial {partial}")
print(f"empty ({len(empty)}): {', '.join(empty)}")
