# Sets MAS_CERTIFICATE_PASSWORD on sgf36/ive-moved. The password is the one
# typed when dawnlist\secrets\finish-mas-secrets.ps1 built mas-app.p12 /
# mas-ins.p12. It is never written to disk or echoed.
#
# Do not pipe into `gh secret set`. PowerShell adds a newline, and macOS
# `security import` then fails with "MAC verification failed (wrong password?)".
$ErrorActionPreference = 'Stop'
$s1 = Read-Host 'MAS p12 password (same as Dawnlist/EasyPost)' -AsSecureString
$s2 = Read-Host 'Confirm the password' -AsSecureString
$b1 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s1)
$b2 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s2)
try {
  $p1 = [Runtime.InteropServices.Marshal]::PtrToStringAuto($b1)
  $p2 = [Runtime.InteropServices.Marshal]::PtrToStringAuto($b2)
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b1)
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b2)
}
if ($p1 -ne $p2) { throw 'Passwords do not match.' }
if (-not $p1 -or $p1.Length -lt 6) { throw 'Password too short.' }

$tmp = [System.IO.Path]::GetTempFileName()
try {
  [System.IO.File]::WriteAllText($tmp, $p1, [Text.UTF8Encoding]::new($false))
  $code = cmd /c "gh secret set MAS_CERTIFICATE_PASSWORD -R sgf36/ive-moved < `"$tmp`""
  if ($LASTEXITCODE -ne 0) { throw "gh secret set failed ($LASTEXITCODE)." }
} finally {
  [System.IO.File]::Delete($tmp)
  $p1 = $p2 = $null
}
Write-Host 'MAS_CERTIFICATE_PASSWORD set on sgf36/ive-moved (no trailing newline).' -ForegroundColor Green
