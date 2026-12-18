<#
.SYNOPSIS
    Runs lint, Pester (pwsh and Windows PowerShell 5.1), node --test and optionally E2E.
.DESCRIPTION
    Runs every step even if one fails and exits with 1 if any step failed.
    -Files limits lint to the given files and E2E to the given *.spec.js files;
    tests otherwise always run completely.
.PARAMETER Files
    Files to lint. Without it, all tracked PowerShell, JavaScript, JSON and CSS files.
.PARAMETER E2E
    Runs Playwright on the desktop project or on all projects.
.EXAMPLE
    pwsh -NoProfile -File tools/Invoke-Check.ps1 -Files src/ps/Protect-WafValue.ps1 -E2E desktop
.NOTES
    Author: Stefan W
    Version: 1.0
#>
#Requires -Version 7.2
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPositionalParameters', '',
    Justification = 'Native commands take positional arguments.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'Colored progress output for the console only.')]
[CmdletBinding()]
param(
    [string[]]$Files,

    [ValidateSet('desktop', 'all')]
    [string]$E2E
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path -Path "$PSScriptRoot/.."
Push-Location -Path $root
$failed = [System.Collections.Generic.List[string]]::new()

function Invoke-Step {
    param([string]$Name, [scriptblock]$Command)

    Write-Host "== $Name" -ForegroundColor Cyan
    & $Command
    if ($LASTEXITCODE -ne 0) {
        $failed.Add($Name)
    }
}

try {
    # pwsh -File passes -Files a,b as the single string "a,b".
    $Files = @($Files | ForEach-Object { $_ -split ',' })
    if (-not $Files) {
        $Files = @(git ls-files --cached --others --exclude-standard)
    }
    $psFiles = @($Files | Where-Object { $_ -match '\.ps(m|d)?1$' })
    $jsFiles = @($Files | Where-Object { $_ -match '\.(js|json|css)$' -and $_ -notmatch '^docs/' })
    $specFiles = @($Files | Where-Object { $_ -match '^tests/e2e/.+\.spec\.js$' })

    Invoke-Step 'PSScriptAnalyzer' {
        $findings = @($psFiles | ForEach-Object {
                Invoke-ScriptAnalyzer -Path $_ -Settings ./PSScriptAnalyzerSettings.psd1
            })
        $findings | Format-Table -AutoSize -Property ScriptName, Line, RuleName, Message | Out-Host
        $global:LASTEXITCODE = [int]($findings.Count -gt 0)
    }

    if ($jsFiles) {
        Invoke-Step 'Biome' { npx biome check $jsFiles }
    }

    $pester = 'Import-Module Pester -MinimumVersion 5.0; ' +
    '$r = Invoke-Pester -Path tests/unit, tests/integration -Output Normal -PassThru; ' +
    'exit [int]($r.Result -ne ''Passed'')'
    Invoke-Step 'Pester (pwsh)' { pwsh -NoProfile -Command $pester }
    if ($IsWindows) {
        Invoke-Step 'Pester (Windows PowerShell 5.1)' { powershell.exe -NoProfile -Command $pester }
    }

    Invoke-Step 'node --test' { node --test 'tests/js/**/*.test.js' }

    if ($E2E) {
        $projectArgs = if ($E2E -eq 'desktop') { @('--project=desktop') } else { @() }
        Invoke-Step "Playwright ($E2E)" { npx playwright test $specFiles $projectArgs --reporter=line }
    }
} finally {
    Pop-Location
}

if ($failed.Count) {
    Write-Host "Fehlgeschlagen: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host 'Alle Prüfungen grün.' -ForegroundColor Green
