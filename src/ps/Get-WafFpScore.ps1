function Get-WafFpScore {
    <#
    .SYNOPSIS
        Rates how likely a candidate is a false positive.
    .DESCRIPTION
        Combines the spread over client IPs, URIs and hosts, the active hours and how harmless
        the involved IPs are (few distinct rules per IP) into a score from 0 to 1 with a level
        and the factors behind it.
    .PARAMETER Candidate
        Candidate row with Ips, Uris, Hosts, ActiveHours and IpList.
    .PARAMETER RulesByIp
        Number of distinct rules per client IP; missing IPs count as one rule.
    .PARAMETER Hours
        Whole hours of the queried range.
    .EXAMPLE
        Get-WafFpScore -Candidate $row -RulesByIp @{ '203.0.113.5' = 2 } -Hours 24
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param(
        [Parameter(Mandatory)][psobject]$Candidate,
        [Parameter(Mandatory)][hashtable]$RulesByIp,
        [Parameter(Mandatory)][int]$Hours
    )

    $ErrorActionPreference = 'Stop'
    $german = [cultureinfo]'de-DE'
    $rules = @(foreach ($ip in $Candidate.IpList) {
            if ($RulesByIp.ContainsKey($ip)) { [int]$RulesByIp[$ip] } else { 1 }
        })
    $average = { param([double[]]$Values) if ($Values.Count) { ($Values | Measure-Object -Average).Average } else { 0 } }

    $ips = [int]$Candidate.Ips
    $fIp = if ($ips -le 1) { 0 } else { [math]::Min(1.0, [math]::Log($ips) / [math]::Log(50)) }
    $fWidth = [math]::Min(1.0, ($Candidate.Uris + $Candidate.Hosts - 2) / 10)
    # KQL bins count partial hours at both range edges, so the count can exceed $Hours
    $activeHours = [math]::Min([int]$Candidate.ActiveHours, $Hours)
    $fTime = $activeHours / $Hours
    $fHarmless = 1 - (& $average @($rules | ForEach-Object { [math]::Min(1.0, ($_ - 1) / 9) }))
    $score = [math]::Round(0.35 * $fIp + 0.15 * $fWidth + 0.2 * $fTime + 0.3 * $fHarmless, 2, [MidpointRounding]::AwayFromZero)

    $factor = {
        param([string]$Label, [double]$Value)
        $strength = if ($Value -ge 0.66) { 'stark' } elseif ($Value -ge 0.33) { 'mittel' } else { 'schwach' }
        [ordered]@{ label = $Label; strength = $strength }
    }
    [ordered]@{
        score   = $score
        level   = if ($score -ge 0.7) { 'hoch' } elseif ($score -ge 0.4) { 'mittel' } else { 'niedrig' }
        factors = @(
            & $factor "$ips verschiedene Client-IPs" $fIp
            & $factor "$($Candidate.Uris) URIs auf $($Candidate.Hosts) Host(s)" $fWidth
            & $factor "aktiv in $activeHours von $Hours Stunden" $fTime
            & $factor ("Ø {0} Regeln je beteiligter IP" -f (& $average $rules).ToString('0.0', $german)) $fHarmless
        )
    }
}
