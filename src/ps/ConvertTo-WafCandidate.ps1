function ConvertTo-WafCandidate {
    <#
    .SYNOPSIS
        Converts candidate rows into rated false-positive candidates with a suggested fix.
    .DESCRIPTION
        Adds rule group, FP score with level and factors and the Terraform suggestion to each row,
        protects the sample values and numbers the candidates c1, c2, ... by descending score.
    .PARAMETER Candidates
        Candidate rows of the query.
    .PARAMETER IpRules
        Rows with ClientIp and the number of distinct rules it triggered.
    .PARAMETER From
        Start of the range (UTC).
    .PARAMETER To
        End of the range (UTC).
    .PARAMETER IncludeFullValues
        Keeps sample values unshortened and unmasked.
    .EXAMPLE
        ConvertTo-WafCandidate -Candidates $data.Candidates -IpRules $data.IpRules -From $from -To $to
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Candidates,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$IpRules,
        [Parameter(Mandatory)][datetime]$From,
        [Parameter(Mandatory)][datetime]$To,
        [switch]$IncludeFullValues
    )

    $ErrorActionPreference = 'Stop'
    $hours = [int][math]::Ceiling(($To - $From).TotalHours)
    $rulesByIp = @{}
    foreach ($ip in $IpRules) {
        $rulesByIp[$ip.ClientIp] = $ip.Rules
    }

    $rated = foreach ($row in $Candidates) {
        $group = Get-WafRuleGroup -RuleSetType $row.RuleSetType -RuleId $row.RuleId -RuleGroup $row.RuleGroup
        $rating = Get-WafFpScore -Candidate $row -RulesByIp $rulesByIp -Hours $hours
        [ordered]@{
            id              = $null
            policy          = $row.Policy
            gateway         = $row.Gateway
            ruleSetType     = $row.RuleSetType
            ruleSetVersion  = $row.RuleSetVersion
            ruleId          = [string]$row.RuleId
            ruleGroup       = $group
            matchVar        = $row.MatchVar
            selectorKey     = $row.SelectorKey
            selectors       = $row.Selectors
            events          = $row.Events
            requests        = $row.Requests
            blockedRequests = $row.BlockedRequests
            ips             = $row.Ips
            uris            = $row.Uris
            hosts           = $row.Hosts
            sampleValues    = @($row.SampleValues | ForEach-Object {
                    Protect-WafValue -Value $_ -MatchVar $row.MatchVar -Selector $row.SelectorKey -Full:$IncludeFullValues
                })
            sampleUris      = @($row.SampleUris)
            ipList          = @($row.IpList)
            hostList        = @($row.HostList | Where-Object { $_ })
            uriList         = @($row.UriList | Where-Object { $_ })
            buckets         = [long[]]@($row.Buckets | Where-Object { $null -ne $_ })
            score           = $rating.score
            level           = $rating.level
            factors         = $rating.factors
            solution        = Get-WafExclusionSuggestion -Candidate $row -RuleGroup $group
        }
    }

    $number = 0
    # Events as tie-breaker keep the numbering stable in Windows PowerShell, whose sort is not stable.
    foreach ($candidate in $rated | Sort-Object -Property { $_.score }, { $_.events } -Descending) {
        $number++
        $candidate.id = "c$number"
        $candidate
    }
}
