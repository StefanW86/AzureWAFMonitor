function Get-WafLogData {
    <#
    .SYNOPSIS
        Reads the WAF query rows for the dashboard from Log Analytics.
    .DESCRIPTION
        Runs Facts and Events in time slices of at most one day (Events newest first until MaxEvents),
        Candidates and IpRules over the whole range. A truncated slice is halved and queried again
        while the halves stay at least 5 minutes.
        Returns Facts, Candidates, IpRules, Events, TotalEvents and Step (minutes)
        with numbers and make_set arrays converted from the strings Log Analytics returns.
    .PARAMETER WorkspaceId
        Log Analytics workspace ID.
    .PARAMETER From
        Start of the range (UTC).
    .PARAMETER To
        End of the range (UTC).
    .PARAMETER GatewayName
        Restricts all queries to these Application Gateways.
    .PARAMETER MaxEvents
        Maximum number of returned events.
    .EXAMPLE
        Get-WafLogData -WorkspaceId $id -From $range.From -To $range.To -GatewayName 'agw-prod-weu'
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'WorkspaceId',
        Justification = 'Used inside a script block, which the rule does not see.')]
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)][string]$WorkspaceId,
        [Parameter(Mandatory)][datetime]$From,
        [Parameter(Mandatory)][datetime]$To,
        [string[]]$GatewayName = @(),
        [int]$MaxEvents = 50000
    )

    $ErrorActionPreference = 'Stop'
    $kqlDir = "$PSScriptRoot/../kql"
    $prefix = [IO.File]::ReadAllText("$kqlDir/WafEvents.kql")
    $minHalvable = [timespan]::FromMinutes(10)
    $step = if ($To - $From -le [timespan]::FromDays(1)) { 5 } elseif ($To - $From -le [timespan]::FromDays(7)) { 60 } else { 360 }
    $gatewayFilter = ''
    if ($GatewayName) {
        $names = $GatewayName | ForEach-Object { "'" + ($_ -replace '\\', '\\' -replace "'", "\'") + "'" }
        $gatewayFilter = "| where Gateway in~ ($($names -join ', '))"
    }
    $toKql = { param([datetime]$Value) 'datetime(' + $Value.ToString("yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'", [cultureinfo]::InvariantCulture) + ')' }

    $query = {
        param([string]$Name, [datetime]$SliceFrom, [datetime]$SliceTo, [hashtable]$Values = @{})
        $Values['FROM'] = & $toKql $SliceFrom
        $Values['TO'] = & $toKql $SliceTo
        $Values['GATEWAYFILTER'] = $gatewayFilter
        $text = $prefix + "`n" + [IO.File]::ReadAllText("$kqlDir/$Name.kql")
        foreach ($key in $Values.Keys) {
            $text = $text.Replace("{{$key}}", $Values[$key])
        }
        Invoke-WafQuery -WorkspaceId $WorkspaceId -Query $text -Top ([int]$Values['TOP'])
    }

    # Newest slice first; a truncated slice is replaced by its two halves, the newer half first.
    $sliced = {
        param([string]$Name, [hashtable]$Values, [int]$Limit)
        $rows = [System.Collections.Generic.List[object]]::new()
        $pending = [System.Collections.Generic.List[object]]::new()
        $pending.AddRange(@(Get-WafTimeSlice -From $From -To $To | Sort-Object -Property From -Descending))
        while ($pending.Count -and (-not $Limit -or $rows.Count -lt $Limit)) {
            $slice = $pending[0]
            $pending.RemoveAt(0)
            $sliceValues = $Values.Clone()
            if ($Limit) {
                $sliceValues['TOP'] = $Limit - $rows.Count
            }
            $result = & $query $Name $slice.From $slice.To $sliceValues
            if (-not $result.Truncated) {
                $take = if ($Limit) { $Limit - $rows.Count } else { $result.Rows.Count }
                $rows.AddRange(@($result.Rows | Select-Object -First $take))
                continue
            }
            if ($slice.To - $slice.From -lt $minHalvable) {
                $range = '{0:yyyy-MM-dd HH:mm:ss} – {1:yyyy-MM-dd HH:mm:ss} UTC' -f $slice.From, $slice.To
                throw "Zu viele Daten in $range; bitte Zeitraum oder -GatewayName eingrenzen"
            }
            $middle = $slice.From.AddTicks(($slice.To - $slice.From).Ticks / 2)
            $pending.InsertRange(0, @(
                    [pscustomobject]@{ From = $middle; To = $slice.To },
                    [pscustomobject]@{ From = $slice.From; To = $middle }))
        }
        , $rows.ToArray()
    }

    $convert = {
        param([object[]]$Rows, [string[]]$Numbers, [string[]]$Arrays)
        foreach ($row in $Rows) {
            foreach ($column in $Numbers) {
                $row.$column = if ([string]$row.$column -eq '') { $null } else { [int]$row.$column }
            }
            foreach ($column in $Arrays) {
                $row.$column = [string[]]@($row.$column | ConvertFrom-Json | ForEach-Object { $_ })
            }
        }
        , $Rows
    }

    $facts = & $convert (& $sliced 'Facts' @{ STEP = "$($step)m" }) 'Count'
    $events = & $convert (& $sliced 'Events' @{} $MaxEvents) 'AnomalyScore'
    $whole = {
        param([string]$Name, [hashtable]$Values = @{})
        $result = & $query $Name $From $To $Values
        if ($result.Truncated) {
            throw ('Zu viele Daten für die FP-Auswertung im Zeitraum {0:yyyy-MM-dd HH:mm:ss} – {1:yyyy-MM-dd HH:mm:ss} UTC; bitte Zeitraum oder -GatewayName eingrenzen' -f $From, $To)
        }
        , $result.Rows
    }
    $candidates = & $convert (& $whole 'Candidates' @{ STEP = "$($step)m" }) `
        'Events', 'Requests', 'BlockedRequests', 'Ips', 'Uris', 'Hosts', 'ActiveHours', 'Selectors' `
        'SampleValues', 'SampleUris', 'IpList', 'HostList', 'UriList'
    foreach ($row in $candidates) {
        # Parsed from the raw JSON text: ConvertFrom-Json turns ISO dates into local or culture-formatted values.
        $row.Buckets = [datetime[]]@([regex]::Matches([string]$row.Buckets, '"([^"]+)"') | ForEach-Object {
                [datetime]::Parse($_.Groups[1].Value, [cultureinfo]::InvariantCulture, 'AdjustToUniversal')
            })
    }
    $ipRules = & $convert (& $whole 'IpRules') 'Rules'

    $total = [long]0
    foreach ($row in $facts) {
        $total += $row.Count
    }
    @{
        Facts       = $facts
        Candidates  = $candidates
        IpRules     = $ipRules
        Events      = $events
        TotalEvents = $total
        Step        = $step
    }
}
