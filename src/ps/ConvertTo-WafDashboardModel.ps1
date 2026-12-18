function ConvertTo-WafDashboardModel {
    <#
    .SYNOPSIS
        Converts query rows into the dashboard model embedded in the HTML.
    .DESCRIPTION
        Builds meta, the dimension lists, the column-wise facts (indices into the dimensions,
        buckets as epoch minutes), the rated candidates and the event list with protected
        matched values, each event linked to its candidate.
    .PARAMETER Data
        Query rows: Facts, Candidates, IpRules, Events, TotalEvents and Step (minutes).
    .PARAMETER From
        Start of the range (UTC).
    .PARAMETER To
        End of the range (UTC).
    .PARAMETER WorkspaceId
        Shown in the dashboard header.
    .PARAMETER GatewayName
        Gateway filter the data was queried with.
    .PARAMETER IncludeFullValues
        Embeds matched values unshortened and unmasked.
    .EXAMPLE
        ConvertTo-WafDashboardModel -Data (New-WafSampleData -From $f -To $t) -From $f -To $t -WorkspaceId 'Beispieldaten'
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param(
        [Parameter(Mandatory)][hashtable]$Data,
        [Parameter(Mandatory)][datetime]$From,
        [Parameter(Mandatory)][datetime]$To,
        [Parameter(Mandatory)][string]$WorkspaceId,
        [string[]]$GatewayName = @(),
        [switch]$IncludeFullValues
    )

    $ErrorActionPreference = 'Stop'
    $epoch = [datetime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
    $toIso = { param([datetime]$Value) $Value.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [cultureinfo]::InvariantCulture) }
    $columns = [ordered]@{
        action = 'Action'; rule = 'RuleId'; ip = 'ClientIp'; host = 'Host'
        uri = 'UriPath'; gateway = 'Gateway'; policy = 'Policy'
    }

    $dims = [ordered]@{}
    $lookup = @{}
    $facts = [ordered]@{ t = [System.Collections.Generic.List[long]]::new() }
    foreach ($dim in $columns.Keys) {
        $dims[$dim] = [System.Collections.Generic.List[string]]::new()
        $lookup[$dim] = [System.Collections.Generic.Dictionary[string, int]]::new()
        $facts[$dim] = [System.Collections.Generic.List[int]]::new()
    }
    $facts['n'] = [System.Collections.Generic.List[long]]::new()

    foreach ($row in $Data.Facts) {
        $facts.t.Add([long](([datetime]$row.Bucket).ToUniversalTime() - $epoch).TotalMinutes)
        foreach ($dim in $columns.Keys) {
            $value = [string]$row.($columns[$dim])
            $index = 0
            if (-not $lookup[$dim].TryGetValue($value, [ref]$index)) {
                $index = $dims[$dim].Count
                $lookup[$dim][$value] = $index
                $dims[$dim].Add($value)
            }
            $facts[$dim].Add($index)
        }
        $facts.n.Add([long]$row.Count)
    }

    $candidates = @(ConvertTo-WafCandidate -Candidates @($Data.Candidates) -IpRules @($Data.IpRules) -From $From -To $To -StepMinutes $Data.Step `
            -IncludeFullValues:$IncludeFullValues)
    # Ordinal keys: KQL compares case-sensitively. The highest-scored candidate wins across gateways.
    $candidateIds = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($candidate in $candidates) {
        $key = "$($candidate.gateway)|$($candidate.policy)|$($candidate.ruleId)|$($candidate.matchVar)|$($candidate.selectorKey)"
        if (-not $candidateIds.ContainsKey($key)) {
            $candidateIds[$key] = $candidate.id
        }
    }

    $events = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Data.Events) {
        # Same selector normalization as the candidate query.
        $selectorKey = [string]$row.Selector -replace '([0-9a-fA-F-]{6,}|\d+)$', '*'
        $candidateId = $null
        $null = $candidateIds.TryGetValue("$($row.Gateway)|$($row.Policy)|$($row.RuleId)|$($row.MatchVar)|$selectorKey", [ref]$candidateId)
        $events.Add([ordered]@{
                t           = & $toIso $row.TimeGenerated
                action      = $row.Action
                ruleId      = [string]$row.RuleId
                ruleGroup   = $row.RuleGroup
                ip          = $row.ClientIp
                host        = $row.Host
                uri         = $row.Uri
                gateway     = $row.Gateway
                policy      = $row.Policy
                tx          = $row.TransactionId
                matchVar    = $row.MatchVar
                selector    = $row.Selector
                value       = Protect-WafValue -Value $row.MatchValue -MatchVar $row.MatchVar -Selector $row.Selector -Full:$IncludeFullValues
                message     = $row.Message
                score       = $row.AnomalyScore
                candidateId = $candidateId
            })
    }

    [ordered]@{
        meta       = [ordered]@{
            workspaceId    = $WorkspaceId
            from           = & $toIso $From
            to             = & $toIso $To
            generatedAt    = & $toIso (Get-Date)
            stepMinutes    = [int]$Data.Step
            totalEvents    = [long]$Data.TotalEvents
            embeddedEvents = $events.Count
            truncated      = [long]$Data.TotalEvents -gt $events.Count
            fullValues     = [bool]$IncludeFullValues
            gatewayFilter  = $GatewayName
        }
        dims       = $dims
        facts      = $facts
        events     = $events
        candidates = $candidates
    }
}

