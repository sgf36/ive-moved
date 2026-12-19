# Tablet / phone stores — I've Moved

Windows 2-in-1 and Surface tablets are already **Windows.Desktop** (the
Microsoft Store listing). They do not need a separate package.

**iPad** is App Store **iOS**, not the Mac App Store. **Android tablets** are
Google Play. Same bundle / application id as Mac: `com.ivemoved.app`.

CI: `.github/workflows/build.yml` jobs `ios` and `android`, **workflow_dispatch
only**. They never submit for App Review or Play production.

```powershell
gh workflow run Build -R sgf36/ive-moved -f build_ios=true
gh workflow run Build -R sgf36/ive-moved -f build_android=true

# After signing secrets exist, upload TestFlight (not Review):
gh workflow run Build -R sgf36/ive-moved -f build_ios=true -f upload_ios=true
```

Approve the `app-store` environment when GitHub asks. Do not tick Submit for
Review, and do not promote a Play track to production, until you say so in a
chat.

## iOS (iPad only)

Team `7WA4F8P743`. Devices: **iPad only** (`TARGETED_DEVICE_FAMILY = 2`). Not iPhone.
OAuth callback: `com.ivemoved.app://oauth/callback`.

### Portal state (19 Dec 2026)

| Item | Value |
|---|---|
| ASC app (shared with Mac) | `6848817079` |
| Bundle ID | `com.ivemoved.app` / Developer `NX27K3FUJH` / platform **UNIVERSAL** |
| IOS version 1.0 | `3bb86d17-0c54-4bad-9d3d-513060eaf64b` PREPARE_FOR_SUBMISSION |
| MAC_OS version 1.0 | `6b86d15e-5551-43cf-afc1-e21d69828b8b` (do not touch from tablet work) |
| IAP (shared) | `com.ivemoved.app.run` / `6849589609` READY_TO_SUBMIT |
| appInfo (shared age/privacy) | `1b33fa59-b340-4ffe-b905-2249269e7afe` FOUR_PLUS |
| Privacy URL | `https://ive-moved-playbook.sgf36.workers.dev/privacy` |
| IOS_APP_STORE profile | **I've Moved iOS** / `LS2F7RMQLD` ACTIVE |
| Distribution cert | `4BX6KZ5K6Y` (Apple Distribution, expires 2027-09-09) |
| Profile file | `…\Apps\Claude MacOS\signing\IveMoved_iOS.mobileprovision` |

Apple allowed **adding the IOS platform to the existing ASC app** (universal
purchase with Mac). No second app record. iPad-only is enforced by the binary
(`TARGETED_DEVICE_FAMILY = 2`), not a separate ASC platform string (platform
is still `IOS`).

Fill listing: `py packaging/tablet/fill_ios_listing.py` (34 ASC locales from
`packaging/mas/listings.json`; does not Submit). Recreate profile if needed:
`py packaging/tablet/_create_ios_profile.py`. Probe: `py packaging/mas/_ios_state.py`.

### Screenshots (required)

- Display type **`APP_IPAD_PRO_3GEN_129`** (13″ / 12.9″ iPad Pro).
- Accepted sizes: **2064×2752** or **2048×2732** portrait; landscape swapped.
- Apple scales down for smaller iPads. Do **not** reuse 1440×900 Mac
  `APP_DESKTOP` shots. iPhone screenshot sets are not required for an
  iPad-only binary.

### Secrets (`sgf36/ive-moved`)

Same pattern as EasyPost mobile. Spencer sets these himself — never pipe a
password through an agent `gh secret set`.

```powershell
gh secret set IOS_P12_BASE64 -R sgf36/ive-moved                 # Apple Distribution .p12, base64
gh secret set IOS_P12_PASSWORD -R sgf36/ive-moved               # p12 export password
gh secret set IOS_PROVISION_PROFILE_BASE64 -R sgf36/ive-moved   # .mobileprovision, base64
gh secret set IOS_PROVISION_PROFILE_NAME -R sgf36/ive-moved     # I've Moved iOS
```

`APPLE_TEAM_ID` and the ASC API key (`ASC_KEY_ID`, `ASC_ISSUER_ID`,
`ASC_API_KEY_P8_BASE64`) are already set for the Mac job. Reuse them.

Do **not** dispatch `upload_ios=true` until Spencer says so (needs
`app-store` environment approval; competes with in-flight MAS runners).

## Android (phones + tablets)

Play Console: create **I've Moved**, package `com.ivemoved.app`. Internal
testing track first. Tablet screenshots belong in the Play listing
(7" / 10"). Do not use production until you say so.

Upload keystore (keep the `.jks`; losing it blocks updates):

```powershell
& "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -v -keystore ive-moved-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload

$ks = [Convert]::ToBase64String([IO.File]::ReadAllBytes("ive-moved-upload.jks"))
gh secret set ANDROID_KEYSTORE_BASE64 -R sgf36/ive-moved --body $ks
gh secret set ANDROID_KEYSTORE_PASSWORD -R sgf36/ive-moved
gh secret set ANDROID_KEY_ALIAS -R sgf36/ive-moved --body "upload"
gh secret set ANDROID_KEY_PASSWORD -R sgf36/ive-moved
```

Play upload is **not** wired. Download the AAB artifact and use Play Console
(internal). `upload_android` only prints that reminder.

## OAuth consoles (mailbox sign-in on tablets)

Loopback `http://127.0.0.1:47831/callback` stays for Windows/Mac.

Add the tablet redirect:

- **Azure** (existing public client `f1f9bbd9-1105-47c7-bd65-f47d02b60b7f`):
  Mobile and desktop → add `com.ivemoved.app://oauth/callback`.
- **Google**: create an **iOS** client (bundle `com.ivemoved.app`) and an
  **Android** client (package `com.ivemoved.app`, Play SHA-1). Put those client
  IDs in GitHub Actions env or tell an agent so they can land in
  `IM_GOOGLE_IOS_CLIENT_ID` / `IM_GOOGLE_ANDROID_CLIENT_ID`. The desktop Google
  client cannot use a custom scheme.

Until those mobile Google clients exist, Gmail Connect on a tablet will fail
the token exchange. Microsoft works once the Azure redirect is added.

## What tablets cannot do

- Vault CLI writes (1Password `op`, Bitwarden, …) — paste or pick a CSV.
- Outlook Desktop ranking — Windows only.
- Drag-and-drop CSV — use **Choose CSV** or paste.

Touch layout (48px targets, compact drawer below 960px) is already in the app.
