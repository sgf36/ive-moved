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

### What Spencer does next (exact order)

Do these yourself. Agents must not pipe passwords into `gh secret set`.

#### 1. Push this workflow + scripts to `main`

The `render_ipad_screenshots` job only exists after the commit that adds it
lands on `main`. Commit/push from the parent chat when ready (or ask an agent
to commit). Files: `.github/workflows/build.yml`,
`test/render_store_screenshots_test.dart`, `packaging/tablet/*`.

#### 2. Set the four iOS signing secrets (one script)

Defaults: Dawnlist `mas-app.p12` (Apple Distribution `4BX6KZ5K6Y`) and
`IveMoved_iOS.mobileprovision` already on disk.

```powershell
cd C:\Users\SpencerFields\ive-moved
powershell -NoProfile -ExecutionPolicy Bypass -File packaging\tablet\set-ios-secrets.ps1
```

It will:

1. Base64-upload `IOS_P12_BASE64` from `dawnlist\secrets\mas-app.p12`
2. Base64-upload `IOS_PROVISION_PROFILE_BASE64` from
   `…\signing\IveMoved_iOS.mobileprovision`
3. Set `IOS_PROVISION_PROFILE_NAME` = `I've Moved iOS`
4. Prompt twice for the p12 password → `IOS_P12_PASSWORD` with **no trailing
   newline** (same password as Dawnlist/EasyPost MAS)

`APPLE_TEAM_ID` and `ASC_*` are already on the repo from MAS. Reuse them.

#### 3. Render iPad screenshots on GitHub (same lane as Mac)

Wait until in-flight MAS screenshot/upload runners are done if you care about
runner queue; concurrency groups are separate so they will not cancel each
other.

```powershell
gh workflow run Build -R sgf36/ive-moved `
  -f render_ipad_screenshots=true `
  -f screenshots_only=true

# Watch:
gh run list -R sgf36/ive-moved -w Build -L 5
```

When green, download and upload to ASC (IOS version, not Mac):

```powershell
$run = <run-id>
gh run download $run -R sgf36/ive-moved -D packaging/tablet/screenshots -p "ipad-screenshots-*"
py packaging/tablet/upload_ipad_screenshots.py --all-locales
# Re-upload after a re-render:
py packaging/tablet/upload_ipad_screenshots.py --all-locales --replace
```

CI size: **2732×2048** landscape → display type **`APP_IPAD_PRO_3GEN_129`**.
Five stages: `start`, `mailbox`, `account`, `run`, `purchase`. Do **not**
reuse Mac `APP_DESKTOP` 1440×900 shots. iPhone sets are not required for an
iPad-only binary.

#### 4. OAuth (mailbox sign-in on iPad) — do in browser consoles

**Azure** (public client `f1f9bbd9-1105-47c7-bd65-f47d02b60b7f`):

1. portal.azure.com → App registrations → that client
2. Authentication → Mobile and desktop applications
3. Add redirect URI: `com.ivemoved.app://oauth/callback`
4. Save

**Google Cloud** (new iOS OAuth client — desktop client cannot use a custom scheme):

1. console.cloud.google.com → APIs & Services → Credentials
2. Create Credentials → OAuth client ID → Application type **iOS**
3. Bundle ID: `com.ivemoved.app`
4. Create → copy the client ID
5. Tell an agent (or set later) for `IM_GOOGLE_IOS_CLIENT_ID`

#### 5. Later — IPA / TestFlight (not yet)

Only after secrets are set **and** you say so in chat (and MAS runners are
clear):

```powershell
gh workflow run Build -R sgf36/ive-moved -f build_ios=true -f upload_ios=true
```

Approve the `app-store` environment when GitHub asks. **Do not** Submit for
App Review.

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
Tablet redirect steps are under **What Spencer does next → 4. OAuth** above.

Until the mobile Google iOS client exists, Gmail Connect on a tablet will fail
the token exchange. Microsoft works once the Azure redirect is added.
Android still needs its own Google client + Play SHA-1 later.

## What tablets cannot do

- Vault CLI writes (1Password `op`, Bitwarden, …) — paste or pick a CSV.
- Outlook Desktop ranking — Windows only.
- Drag-and-drop CSV — use **Choose CSV** or paste.

Touch layout (48px targets, compact drawer below 960px) is already in the app.
