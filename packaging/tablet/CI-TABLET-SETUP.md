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

### Next binary after 1.0 — April 2027 App Store rules (mail 21 Dec 2026)

Build **34** uploaded successfully. Apple still wants these fixed on a **later** delivery, and they become hard gates in **April 2027**. Do not change 1.0 / build 34 for them.

| Warning | Today | Next iOS binary (or any upload from April 2027) |
|---|---|---|
| **ITMS-90725** SDK | iOS **26.5** SDK (current Xcode on the CI Mac) | **iOS 27 SDK**, Xcode **27** or later |
| **ITMS-90068** deployment target | `IPHONEOS_DEPLOYMENT_TARGET = 13.0` in `ios/Runner.xcodeproj/project.pbxproj` | **15.0** or later |

When bumping: change all three pbxproj configs, keep iPad-only, then a new IPA. CI `ios` must pick Xcode 27 once GitHub’s `macos-latest` has it. Mac 10.15 is not in this mail.

### Portal state (19 Dec 2026)

| Item | Value |
|---|---|
| ASC app (shared with Mac) | `6848817079` |
| Bundle ID | `com.ivemoved.app` / Developer `NX27K3FUJH` / platform **UNIVERSAL** |
| IOS version 1.0 | `3bb86d17-0c54-4bad-9d3d-513060eaf64b` PREPARE_FOR_SUBMISSION |
| MAC_OS version 1.0 | `6b86d15e-5551-43cf-afc1-e21d69828b8b` (do not touch from tablet work) |
| IAP (shared) | `com.ivemoved.app.run` / `6849589609` READY_TO_SUBMIT |
| appInfo (shared age/privacy) | `1b33fa59-b340-4ffe-b905-2249269e7afe` FOUR_PLUS |
| Privacy URL | `https://ivemoved.spencerfields.com/privacy.html` |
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

#### 2. iOS signing secrets — **done 19 Dec 2026**

All four are on `sgf36/ive-moved`:

| Secret | Source |
|---|---|
| `IOS_P12_BASE64` | `…\signing\IveMoved_Apple_Distribution.p12` (Apple Distribution `4BX6KZ5K6Y`, same identity as the iOS profile) |
| `IOS_P12_PASSWORD` | Fresh export password (temp-file `gh secret set`, no trailing newline; not stored on disk) |
| `IOS_PROVISION_PROFILE_BASE64` | `…\signing\IveMoved_iOS.mobileprovision` |
| `IOS_PROVISION_PROFILE_NAME` | `I've Moved iOS` |

To rotate later: `packaging\tablet\set-ios-secrets.ps1` (defaults to those two
signing-folder files). `APPLE_TEAM_ID` and `ASC_*` stay shared with MAS.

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

CI size: **2732×2048** px landscape = **1366×1024 pt @2x** (real 12.9″ iPad),
display type **`APP_IPAD_PRO_3GEN_129`**. Env: `IM_SCREENSHOT_DPR=2` and
`IM_SCREENSHOT_PLATFORM=ios`. Never paint at DPR 1 — that makes chrome look
tiny. Five stages: `start`, `mailbox`, `account`, `run`, `purchase`. Do **not**
reuse Mac `APP_DESKTOP` 1440×900 shots. iPhone sets are not required for an
iPad-only binary.

#### 4. OAuth (mailbox sign-in on iPad) — **done 19 Dec 2026**

**Azure** (public client `f1f9bbd9-1105-47c7-bd65-f47d02b60b7f`):
redirect `com.ivemoved.app://oauth/callback` on **Mobile and desktop applications**.

**Google iOS** client (in `AppConfig.production.googleIosClientId`):
`417905892978-dv6b3tmn6jbivt1l09f985v4lv16i748.apps.googleusercontent.com`
(Bundle `com.ivemoved.app`, Team `7WA4F8P743`, App Store ID `6848817079`).

Still open: Google **Android** client when Play is set up.

#### 5. IPA + Submit — **done 19 Dec 2026**

- GitHub run `50531734303`: signed IPA uploaded (build **21** VALID).
- Screenshots run `50531709186` → uploaded to all 34 ASC locales.
- `py packaging/tablet/submit_ios_for_review.py` → submission
  `88de3b93-dd4d-4643-a694-709c2412bb04` **WAITING_FOR_REVIEW** (iOS version
  1.0 + build 21). Shared IAP was already in review with Mac.

Re-upload later:

```powershell
gh workflow run Build -R sgf36/ive-moved -f build_ios=true -f upload_ios=true
# Approve app-store if GitHub asks, then:
py packaging/tablet/submit_ios_for_review.py
```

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

Play upload uses the Easy-Post / Wren lane: `py packaging/play/play_upload.py`
(`--check`, then `--draft` on internal). Production is refused. The upload
keystore lives in `C:\Users\SpencerFields\signing\IveMoved-Android-upload-keystore.jks`
(password in Credential Manager, never git). GitHub `ANDROID_KEYSTORE_*` secrets
are set so a later `build_android` job can sign. App content declarations stay
Console-only.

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
