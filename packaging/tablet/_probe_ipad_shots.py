"""Quick ASC probe for iOS screenshots + builds."""
import sys

sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parents[1] / "mas"))
from submit_for_review import call  # noqa: E402

IOS = "3bb86d17-0c54-4bad-9d3d-513060eaf64b"
st, loc = call("GET", f"appStoreVersions/{IOS}/appStoreVersionLocalizations?limit=200")
rows = loc.get("data") or []
print("locs", st, len(rows))
en = next((r for r in rows if r["attributes"].get("locale") == "en-GB"), None)
if en:
    print("en-GB", en["id"])
    st, sets = call("GET", f"appStoreVersionLocalizations/{en['id']}/appScreenshotSets")
    print("sets", st, len(sets.get("data") or []))
    for s in sets.get("data") or []:
        a = s["attributes"]
        print(" ", s["id"], a.get("screenshotDisplayType"))
        st2, shots = call("GET", f"appScreenshotSets/{s['id']}/appScreenshots")
        print("   shots", len(shots.get("data") or []))
st, d = call("GET", "builds?filter[app]=6848817079&limit=10&sort=-uploadedDate")
print("builds", st)
for r in d.get("data") or []:
    a = r["attributes"]
    print(
        " ",
        a.get("version"),
        a.get("processingState"),
        a.get("uploadedDate"),
        r["id"],
    )
