"""Set What's New on the Mac 2.1.0 version. Does not submit."""
from __future__ import annotations

import json
from pathlib import Path

from submit_for_review import call, errs

VERSION = "6b86d15e-5551-43cf-afc1-e21d69828b8b"
NOTES = json.loads((Path(__file__).resolve().parent / "whats_new.json").read_text(encoding="utf-8"))


def main() -> int:
    st, d = call(
        "GET",
        f"appStoreVersions/{VERSION}/appStoreVersionLocalizations?limit=200",
    )
    if st != 200:
        raise SystemExit(f"list {st}: {errs(d)}")
    ok = fail = 0
    for row in d.get("data") or []:
        loc = (row.get("attributes") or {}).get("locale")
        text = NOTES.get(loc) or NOTES.get("en-GB") or NOTES.get("en-US")
        if not text:
            print(f"no text {loc}")
            fail += 1
            continue
        st2, d2 = call(
            "PATCH",
            f"appStoreVersionLocalizations/{row['id']}",
            {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "id": row["id"],
                    "attributes": {"whatsNew": text},
                }
            },
        )
        if st2 in (200, 201):
            ok += 1
        else:
            fail += 1
            print(loc, st2, errs(d2))
    print(f"whats new {ok} ok, {fail} failed")
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
