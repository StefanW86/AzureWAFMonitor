<#
.SYNOPSIS
    Installs the development dependencies (Pester, PSScriptAnalyzer, Playwright Chromium).
.DESCRIPTION
    Installs Pester 5 and PSScriptAnalyzer for PowerShell 7 and, on Windows, for
    Windows PowerShell 5.1 (separate module path), then the Playwright Chromium browser.
    Run `npm ci` first.
.PARAMETER SkipPlaywright
    Skips the Playwright browser download (e.g. in CI, where no E2E tests run).
.EXAMPLE
    pwsh -NoProfile -File tools/Install-DevDependencies.ps1
.NOTES
    Author: Stefan W
    Version: 1.0
#>
#Requires -Version 7.2
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPositionalParameters', '',
    Justification = 'Native commands take positional arguments.')]
[CmdletBinding()]
param(
    [switch]$SkipPlaywright
)

$ErrorActionPreference = 'Stop'

Install-PSResource -Name Pester -Version '[5.0,6.0)' -Scope CurrentUser -Repository PSGallery -TrustRepository -Quiet
Install-PSResource -Name PSScriptAnalyzer -Version '[1.25,2.0)' -Scope CurrentUser -Repository PSGallery -TrustRepository -Quiet

if ($IsWindows) {
    $installLegacy = @'
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
Install-Module -Name Pester -Scope CurrentUser -Repository PSGallery -Force -SkipPublisherCheck -MaximumVersion 5.99
Install-Module -Name PSScriptAnalyzer -Scope CurrentUser -Repository PSGallery -Force -MaximumVersion 1.99
'@
    powershell.exe -NoProfile -Command $installLegacy
    if ($LASTEXITCODE -ne 0) { throw "Installation für Windows PowerShell 5.1 fehlgeschlagen (Exit $LASTEXITCODE)." }
}

if (-not $SkipPlaywright) {
    npx playwright install chromium
    if ($LASTEXITCODE -ne 0) { throw "Playwright-Installation fehlgeschlagen (Exit $LASTEXITCODE)." }
}
