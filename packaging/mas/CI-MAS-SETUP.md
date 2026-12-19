# Mac App Store CI — I've Moved

Same lane as EasyPost (`sgf36/EasyPost`, `CI-MAS-SETUP.md`) and Dawnlist.
**No Mac on the desk.** `macos-latest` builds, signs, and uploads the `.pkg`.
The job is a no-op until the secrets exist, and it **never submits for review**.

Workflow: `.github/workflows/build.yml` → job `mas`, only on
`workflow_dispatch` with `upload_mas: true`, on `main`, environment `app-store`.

Team: **Spencer Fields, `7WA4F8P743`**. Bundle ID `com.ivemoved.app`.
Product id (IAP, create in App Store Connect): `com.ivemoved.app.run`.

## Secrets (repo `sgf36/ive-moved`)

Copy the **team-wide** certs already used by Dawnlist (two single-identity
`.p12` files — a combined p12 collapses to one identity on `security import`).
The **profile** is the only app-specific file — create it in Apple Developer
for `com.ivemoved.app`, then set `MAS_PROVISION_PROFILE_BASE64`.

From PowerShell, after the profile is on disk:

```powershell
gh secret set MAS_SIGN_APP_IDENTITY -R sgf36/ive-moved --body "Apple Distribution: Spencer Fields (7WA4F8P743)"
gh secret set MAS_SIGN_INSTALLER_IDENTITY -R sgf36/ive-moved --body "3rd Party Mac Developer Installer: Spencer Fields (7WA4F8P743)"
gh secret set APPLE_TEAM_ID -R sgf36/ive-moved --body "7WA4F8P743"

$prof = [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\SpencerFields\Downloads\IveMoved_MAS.provisionprofile"))
gh secret set MAS_PROVISION_PROFILE_BASE64 -R sgf36/ive-moved --body $prof
```

Dawnlist’s two p12s (team-wide, already on disk):

```powershell
$app = [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\SpencerFields\dawnlist\secrets\mas-app.p12"))
gh secret set MAS_CERTIFICATE_P12_BASE64 -R sgf36/ive-moved --body $app

$inst = [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\SpencerFields\dawnlist\secrets\mas-ins.p12"))
gh secret set MAS_INSTALLER_P12_BASE64 -R sgf36/ive-moved --body $inst

gh secret set MAS_CERTIFICATE_PASSWORD -R sgf36/ive-moved --body 'THE-P12-PASSWORD'
```

Use the same password you typed when `dawnlist\secrets\finish-mas-secrets.ps1`
built those files (it was never written to disk). Do not paste it into chat.

App Store Connect API key — reuse EasyPost’s App Manager key (`4CU796U485`):

```powershell
gh secret set ASC_KEY_ID -R sgf36/ive-moved --body "4CU796U485"
gh secret set ASC_ISSUER_ID -R sgf36/ive-moved --body "65aee88f-46c4-4daf-8238-5dc37263d06b"
$p8 = [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\SpencerFields\OneDrive - Spencer Fields\Apps\Claude MacOS\signing\AuthKey_4CU796U485.p8"))
gh secret set ASC_API_KEY_P8_BASE64 -R sgf36/ive-moved --body $p8
```

Do not commit `.p12`, `.p8`, or `.provisionprofile`.

## GitHub environment

Create environment **`app-store`** on `sgf36/ive-moved` (Settings → Environments).
Required reviewers: you. Dawnlist uses this so a branch edit of the workflow
cannot upload to App Store Connect without that gate.

## After secrets exist

```powershell
gh workflow run Build -R sgf36/ive-moved -f upload_mas=true
```

Approve the `app-store` environment when GitHub asks. The build appears under
App Store Connect → I've Moved → TestFlight / macOS builds a few minutes later.
Attach it to a version yourself. Do not tick Submit for Review until you say so
in a chat.

## Screenshots

Same lane as EasyPost: **macos-latest**, no desk Mac. One job per UI pack
(a single job of every pack times out). Five stages, 1440×900, matching
Partner Center. Do not send a Windows render — reviewers see the fonts.

```powershell
gh workflow run Build -R sgf36/ive-moved -f render_screenshots=true -f screenshots_only=true
# locale=all is the default (every packKey in packaging/mas/listings.json).
# screenshots_only skips the test job and does not mint a MAS build number.

gh run download <id> -R sgf36/ive-moved -D packaging/mas/screenshots -p "mas-screenshots-*"
py packaging/mas/upload_screenshots.py --all-locales
```

`screenshots_only` must stay on for a screenshot dispatch. The MAS upload
uses `github.run_number` as CFBundleVersion; a combined dispatch would
burn a build and can cancel an in-flight `upload_mas` run.
