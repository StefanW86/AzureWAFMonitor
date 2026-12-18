<#
.SYNOPSIS
    Builds the dashboards the E2E tests open from .e2e/.
.NOTES
    Author: Stefan W
    Version: 1.0
#>
#Requires -Version 7.2
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Resolve-Path -Path "$PSScriptRoot/../.."

& "$root/Export-WafDashboard.ps1" -SampleData -OutputPath "$root/.e2e/sample.html" | Out-Null
if ($LASTEXITCODE) { throw "Export-WafDashboard.ps1 fehlgeschlagen (Exit $LASTEXITCODE)." }

. "$root/src/ps/New-WafDashboardHtml.ps1"
$empty = Get-Content -Raw -Path "$root/tests/fixtures/model-empty.json" | ConvertFrom-Json -AsHashtable
New-WafDashboardHtml -Model $empty -OutputPath "$root/.e2e/empty.html" | Out-Null

& "$root/Export-WafDashboard.ps1" -SampleData -IncludeFullValues -OutputPath "$root/.e2e/full-values.html" | Out-Null
if ($LASTEXITCODE) { throw "Export-WafDashboard.ps1 -IncludeFullValues fehlgeschlagen (Exit $LASTEXITCODE)." }
