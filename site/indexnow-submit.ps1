<#
.SYNOPSIS
    Ping IndexNow so Bing / DuckDuckGo / Yandex / Seznam re-crawl changed pages
    within minutes instead of waiting for the next scheduled crawl. (Google does
    not participate in IndexNow — use Search Console's Request Indexing there.)

.DESCRIPTION
    IndexNow works off a key published at the site root:
        https://ivemoved.spencerfields.com/7d0e48726f0de5f49e86037231587c20.txt
    A single submission to any participating engine is shared with all of them.

    Run after deploying a page change. With no arguments it submits every
    <loc> from sitemap.xml (homepages + legal). Pass -Urls to submit only the
    pages you actually changed.

        .\site\indexnow-submit.ps1
        .\site\indexnow-submit.ps1 -Urls "https://ivemoved.spencerfields.com/privacy.html"
#>
[CmdletBinding()]
param(
    [string[]]$Urls
)

$ErrorActionPreference = "Stop"

$host_    = "ivemoved.spencerfields.com"
$key      = "7d0e48726f0de5f49e86037231587c20"
$keyUrl   = "https://$host_/$key.txt"
$siteDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$sitemap  = Join-Path $siteDir "sitemap.xml"

if (-not $Urls -or $Urls.Count -eq 0) {
    if (Test-Path $sitemap) {
        [xml]$doc = Get-Content -LiteralPath $sitemap -Raw -Encoding UTF8
        $Urls = @($doc.urlset.url | ForEach-Object { $_.loc })
    } else {
        $Urls = @(
            "https://$host_/",
            "https://$host_/privacy.html",
            "https://$host_/terms.html",
            "https://$host_/contact.html"
        )
    }
}

$body = @{
    host        = $host_
    key         = $key
    keyLocation = $keyUrl
    urlList     = $Urls
} | ConvertTo-Json

Write-Host "Submitting $($Urls.Count) URL(s) to IndexNow ..."
try {
    $resp = Invoke-WebRequest -Uri "https://api.indexnow.org/indexnow" `
        -Method Post -ContentType "application/json; charset=utf-8" `
        -Body $body -UseBasicParsing
    Write-Host ("IndexNow responded HTTP {0} {1}" -f [int]$resp.StatusCode, $resp.StatusDescription)
    if ([int]$resp.StatusCode -in 200,202) { Write-Host "Submitted OK." }
} catch {
    $code = $_.Exception.Response.StatusCode.value__
    Write-Host "IndexNow error: HTTP $code"
    Write-Host "  400 invalid format · 403 key not found/valid at keyLocation · 422 URL/host mismatch · 429 too many requests"
    throw
}
