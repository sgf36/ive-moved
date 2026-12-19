# Set iOS App Store signing secrets on sgf36/ive-moved.
#
# Reuses the team Apple Distribution .p12 (same identity as MAS / EasyPost
# mobile, cert 4BX6KZ5K6Y) and the I've Moved iOS profile already on disk.
#
# Password: typed twice via SecureString, written to a temp file with NO
# trailing newline, then fed to `gh secret set` via cmd redirection.
# Do NOT pipe into `gh secret set` — PowerShell adds a newline and macOS
# `security import` fails with "MAC verification failed".
#
#   cd C:\Users\SpencerFields\ive-moved
#   powershell -NoProfile -ExecutionPolicy Bypass -File packaging\tablet\set-ios-secrets.ps1
#
# Optional overrides:
#   -P12Path      path to Apple Distribution .p12 (default: dawnlist mas-app.p12)
#   -ProfilePath  path to .mobileprovision (default: OneDrive signing copy)

[CmdletBinding()]
param(
  [string]$P12Path = "C:\Users\SpencerFields\OneDrive - Spencer Fields\Apps\Claude MacOS\signing\IveMoved_Apple_Distribution.p12",
  [string]$ProfilePath = "C:\Users\SpencerFields\OneDrive - Spencer Fields\Apps\Claude MacOS\signing\IveMoved_iOS.mobileprovision",
  [string]$Repo = "sgf36/ive-moved",
  [string]$ProfileName = "I've Moved iOS"
)

$ErrorActionPreference = "Stop"

function Set-GhSecretFromFile {
  param(
    [Parameter(Mandatory)][string]$Name,
    [Parameter(Mandatory)][string]$Path
  )
  if (-not (Test-Path -LiteralPath $Path)) {
    throw "Missing file for ${Name}: $Path"
  }
  $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($Path))
  $tmp = [IO.Path]::GetTempFileName()
  try {
    [IO.File]::WriteAllText($tmp, $b64, [Text.UTF8Encoding]::new($false))
    cmd /c "gh secret set $Name -R $Repo < `"$tmp`""
    if ($LASTEXITCODE -ne 0) { throw "gh secret set $Name failed ($LASTEXITCODE)." }
  }
  finally {
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
  }
  Write-Host "$Name set from $Path ($(([IO.FileInfo]$Path).Length) bytes)." -ForegroundColor Green
}

function Set-GhSecretBody {
  param(
    [Parameter(Mandatory)][string]$Name,
    [Parameter(Mandatory)][string]$Body
  )
  $tmp = [IO.Path]::GetTempFileName()
  try {
    [IO.File]::WriteAllText($tmp, $Body, [Text.UTF8Encoding]::new($false))
    cmd /c "gh secret set $Name -R $Repo < `"$tmp`""
    if ($LASTEXITCODE -ne 0) { throw "gh secret set $Name failed ($LASTEXITCODE)." }
  }
  finally {
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
  }
  Write-Host "$Name set." -ForegroundColor Green
}

function Set-GhSecretPassword {
  param([Parameter(Mandatory)][string]$Name)
  $s1 = Read-Host "Apple Distribution .p12 password (same as Dawnlist/EasyPost MAS)" -AsSecureString
  $s2 = Read-Host "Confirm the password" -AsSecureString
  $b1 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s1)
  $b2 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s2)
  try {
    $p1 = [Runtime.InteropServices.Marshal]::PtrToStringAuto($b1)
    $p2 = [Runtime.InteropServices.Marshal]::PtrToStringAuto($b2)
  }
  finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b1)
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b2)
  }
  if ($p1 -ne $p2) { throw "Passwords do not match." }
  if (-not $p1 -or $p1.Length -lt 6) { throw "Password too short." }

  $tmp = [IO.Path]::GetTempFileName()
  try {
    [IO.File]::WriteAllText($tmp, $p1, [Text.UTF8Encoding]::new($false))
    cmd /c "gh secret set $Name -R $Repo < `"$tmp`""
    if ($LASTEXITCODE -ne 0) { throw "gh secret set $Name failed ($LASTEXITCODE)." }
  }
  finally {
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    $p1 = $p2 = $null
  }
  Write-Host "$Name set (no trailing newline)." -ForegroundColor Green
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
  throw "GitHub CLI (gh) not found on PATH. Install/auth it first."
}

Write-Host "Setting iOS signing secrets on $Repo ..." -ForegroundColor Cyan
Write-Host "  P12:     $P12Path"
Write-Host "  Profile: $ProfilePath"
Write-Host "  Name:    $ProfileName"

Set-GhSecretFromFile -Name "IOS_P12_BASE64" -Path $P12Path
Set-GhSecretFromFile -Name "IOS_PROVISION_PROFILE_BASE64" -Path $ProfilePath
Set-GhSecretBody -Name "IOS_PROVISION_PROFILE_NAME" -Body $ProfileName
Set-GhSecretPassword -Name "IOS_P12_PASSWORD"

Write-Host ""
Write-Host "Done. APPLE_TEAM_ID and ASC_* secrets are already set for MAS — reuse them." -ForegroundColor Green
Write-Host "Do NOT dispatch upload_ios until MAS runners finish and you say so." -ForegroundColor Yellow
