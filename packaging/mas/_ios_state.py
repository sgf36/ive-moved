"""Whether the ASC app already has an iOS / iPad version."""
from submit_for_review import APP, call, errs

# Settled 19 Dec 2026: IOS 1.0 on same ASC app as Mac (universal purchase).
IOS_VERSION = "d5e2b866-0a4b-4820-a34c-162d48711f9e"

st, d = call("GET", f"apps/{APP}/appStoreVersions?limit=50")
print("versions", st, errs(d) if st != 200 else "")
for row in d.get("data") or []:
    a = row.get("attributes") or {}
    print(
        " ",
        a.get("platform"),
        a.get("versionString"),
        a.get("appStoreState"),
        row.get("id"),
    )
st, d = call("GET", f"apps/{APP}")
print("app", st)
if st == 200:
    print((d.get("data") or {}).get("attributes"))
st, d = call("GET", f"appStoreVersions/{IOS_VERSION}/appStoreVersionLocalizations?limit=200")
print("ios locales", st, len((d or {}).get("data") or []) if st == 200 else errs(d))
st, d = call("GET", "profiles?filter[profileType]=IOS_APP_STORE&limit=50")
if st == 200:
    for row in d.get("data") or []:
        a = row.get("attributes") or {}
        if "I've Moved" in (a.get("name") or ""):
            print("profile", row["id"], a.get("name"), a.get("profileState"))
