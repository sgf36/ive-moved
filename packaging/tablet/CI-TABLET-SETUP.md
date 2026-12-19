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

In Apple Developer / App Store Connect:

1. **App ID** `com.ivemoved.app` — reuse the Mac id if the portal lets you add
   the iOS platform to the same App Store Connect record (Mac + iPad purchase).
   Otherwise create an iOS app with that bundle id. In App Store Connect the
   iOS record must be **iPad only**, not iPhone, not Universal iPhone+iPad.
2. Enable **Sign in with Apple** only if you add it later. Not required now.
3. **App Store iOS distribution** provisioning profile for that App ID + the
   Apple Distribution cert (same team cert as EasyPost mobile).
4. IAP `com.ivemoved.app.run` if this is a new ASC iOS record.
5. iPad screenshots in App Store Connect (separate from the 1440×900 Mac shots).

Secrets (`sgf36/ive-moved`), same pattern as EasyPost mobile:

```powershell
gh secret set IOS_P12_BASE64 -R sgf36/ive-moved                 # Apple Distribution .p12, base64
gh secret set IOS_P12_PASSWORD -R sgf36/ive-moved               # p12 export password
gh secret set IOS_PROVISION_PROFILE_BASE64 -R sgf36/ive-moved   # .mobileprovision, base64
gh secret set IOS_PROVISION_PROFILE_NAME -R sgf36/ive-moved     # exact profile name
```

`APPLE_TEAM_ID` and the ASC API key (`ASC_KEY_ID`, `ASC_ISSUER_ID`,
`ASC_API_KEY_P8_BASE64`) are already set for the Mac job. Reuse them.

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
