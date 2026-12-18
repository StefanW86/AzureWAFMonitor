function Invoke-WafDashboardExport {
    <#
    .SYNOPSIS
        Builds the WAF dashboard HTML for a time range.
    .DESCRIPTION
        Resolves the time range, loads the query rows (sample data with -SampleData),
        converts them into the dashboard model and writes the HTML file.
    .PARAMETER WorkspaceId
        Log Analytics workspace; required unless -SampleData is given.
    .PARAMETER Last
        Relative range from 1h to 90d, e.g. 24h or 7d. Default 24h.
    .PARAMETER From
        Start of an absolute range; without offset local time.
    .PARAMETER To
        End of an absolute range; without offset local time.
    .PARAMETER GatewayName
        Restricts the data to these Application Gateways.
    .PARAMETER MaxEvents
        Maximum number of embedded events.
    .PARAMETER IncludeFullValues
        Embeds matched values unshortened and unmasked.
    .PARAMETER SampleData
        Uses fixed sample data instead of Log Analytics.
    .PARAMETER OutputPath
        Target HTML file.
    .EXAMPLE
        Invoke-WafDashboardExport -SampleData -OutputPath ./out/demo.html
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [guid]$WorkspaceId,
        [string]$Last,
        [datetime]$From,
        [datetime]$To,
        [string[]]$GatewayName = @(),
        [ValidateRange(1, 500000)][int]$MaxEvents = 50000,
        [switch]$IncludeFullValues,
        [switch]$SampleData,
        [string]$OutputPath = "./waf-dashboard_$(Get-Date -Format 'yyyyMMdd-HHmm').html"
    )

    $ErrorActionPreference = 'Stop'
    if (-not $SampleData -and -not $PSBoundParameters.ContainsKey('WorkspaceId')) {
        throw '-WorkspaceId fehlt (oder -SampleData für Beispieldaten angeben).'
    }

    $rangeArgs = @{}
    foreach ($name in 'Last', 'From', 'To') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $rangeArgs[$name] = $PSBoundParameters[$name]
        }
    }
    $range = Resolve-WafTimeRange @rangeArgs

    if ($SampleData) {
        $data = New-WafSampleData -From $range.From -To $range.To -MaxEvents $MaxEvents
        $workspace = 'Beispieldaten'
    } else {
        Test-WafPrerequisite
        $workspace = "$WorkspaceId"
        $data = Get-WafLogData -WorkspaceId $workspace -From $range.From -To $range.To -GatewayName $GatewayName -MaxEvents $MaxEvents
    }

    $model = ConvertTo-WafDashboardModel -Data $data -From $range.From -To $range.To -WorkspaceId $workspace `
        -GatewayName $GatewayName -IncludeFullValues:$IncludeFullValues
    New-WafDashboardHtml -Model $model -OutputPath $OutputPath
}
