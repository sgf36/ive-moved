# Sets MAS_CERTIFICATE_PASSWORD on sgf36/ive-moved. The password is the one
# typed when dawnlist\secrets\finish-mas-secrets.ps1 built mas-app.p12 /
# mas-ins.p12. It is never written to disk or echoed.
$ErrorActionPreference = 'Stop'
$s = Read-Host 'MAS p12 password (same as Dawnlist/EasyPost)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
try {
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}
if (-not $plain -or $plain.Length -lt 6) { throw 'Password too short.' }
$plain | gh secret set MAS_CERTIFICATE_PASSWORD -R sgf36/ive-moved
$plain = $null
Write-Host 'MAS_CERTIFICATE_PASSWORD set on sgf36/ive-moved.' -ForegroundColor Green
