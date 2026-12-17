<#
.SYNOPSIS
    Exports Application Gateway WAF logs from Log Analytics as a self-contained HTML dashboard.
.DESCRIPTION
    Writes one HTML file with cross filters, false-positive candidates and Terraform exclusions
    and returns it as FileInfo. On errors it writes a message and exits with code 1.
.PARAMETER WorkspaceId
    Log Analytics workspace ID; required unless -SampleData is given.
.PARAMETER Last
    Relative range from 1h to 90d, e.g. 24h or 7d. Default 24h; not combinable with -From/-To.
.PARAMETER From
    Start of an absolute range together with -To; without offset local time.
.PARAMETER To
    End of an absolute range together with -From; must not lie in the future.
.PARAMETER GatewayName
    Restricts the data to these Application Gateways.
.PARAMETER MaxEvents
    Maximum number of embedded events (1-500000, default 50000).
.PARAMETER IncludeFullValues
    Embeds matched values unshortened and unmasked.
.PARAMETER SampleData
    Uses fixed sample data instead of Log Analytics.
.PARAMETER OutputPath
    Target HTML file, default ./waf-dashboard_<yyyyMMdd-HHmm>.html.
.EXAMPLE
    pwsh -NoProfile -File ./Export-WafDashboard.ps1 -SampleData -OutputPath ./out/demo.html
.EXAMPLE
    ./Export-WafDashboard.ps1 -WorkspaceId 00000000-0000-0000-0000-000000000000 -Last 7d
.NOTES
    Author: Stefan W
    Version: 1.0
#>
#Requires -Version 5.1
[CmdletBinding()]
[OutputType([System.IO.FileInfo])]
param(
    [guid]$WorkspaceId,
    [string]$Last,
    [datetime]$From,
    [datetime]$To,
    [string[]]$GatewayName,
    [ValidateRange(1, 500000)][int]$MaxEvents = 50000,
    [switch]$IncludeFullValues,
    [switch]$SampleData,
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'
Get-ChildItem -Path "$PSScriptRoot/src/ps/*.ps1" | ForEach-Object { . $_.FullName }

try {
    Invoke-WafDashboardExport @PSBoundParameters
} catch {
    Write-Error -Message $_.Exception.Message -ErrorAction Continue
    exit 1
}
