BeforeAll {
    . "$PSScriptRoot/../../src/ps/Protect-WafValue.ps1"
    . "$PSScriptRoot/../../src/ps/Get-WafFpScore.ps1"
    . "$PSScriptRoot/../../src/ps/Get-WafRuleGroup.ps1"
    . "$PSScriptRoot/../../src/ps/Format-WafHcl.ps1"
    . "$PSScriptRoot/../../src/ps/Get-WafExclusionSuggestion.ps1"
    . "$PSScriptRoot/../../src/ps/ConvertTo-WafCandidate.ps1"

    $row = {
        param($RuleId, $RuleGroup, $MatchVar, $SelectorKey, $Ips, [string[]]$IpList, [string[]]$SampleValues)
        [pscustomobject]@{
            Policy = 'waf-pol-a'; Gateway = 'agw-a'; RuleSetType = 'OWASP'; RuleSetVersion = '3.2'; RuleId = $RuleId
            RuleGroup = $RuleGroup; MatchVar = $MatchVar; SelectorKey = $SelectorKey; Events = 12; Requests = 10
            BlockedRequests = 3; Ips = $Ips; Uris = 2; Hosts = 1; ActiveHours = 4; Selectors = 1
            SampleValues = $SampleValues; SampleUris = [string[]]@('/search', '/list'); IpList = $IpList
            HostList = [string[]]@('shop.example'); UriList = [string[]]@('/search', '/list')
            Buckets = [datetime[]]@($bucketTimes)
        }
    }
    # Step 60 from 00:00: 08:00 is bucket 8, 09:00 bucket 9; the day before lies outside the range.
    $script:bucketTimes = @('2026-12-16T09:00:00Z', '2026-12-16T08:00:00Z', '2026-12-15T23:00:00Z') |
        ForEach-Object { [datetime]::Parse($_, [cultureinfo]::InvariantCulture, 'AdjustToUniversal') }
    $candidates = @(
        & $row '942110' '' 'ARGS' 'q' 1 @('192.0.2.66') @('x')
        & $row '920230' '' 'ARGS' 'q' 60 @('10.0.0.1', '10.0.0.2') @('%2541' * 20)
    )
    $ipRules = @(
        [pscustomobject]@{ ClientIp = '192.0.2.66'; Rules = 40 }
        [pscustomobject]@{ ClientIp = '10.0.0.1'; Rules = 1 }
    )
    $from = [datetime]::new(2026, 12, 16, 0, 0, 0, [DateTimeKind]::Utc)
    $to = [datetime]::new(2026, 12, 16, 23, 30, 0, [DateTimeKind]::Utc)
    $script:result = @(ConvertTo-WafCandidate -Candidates $candidates -IpRules $ipRules -From $from -To $to -StepMinutes 60)
}

Describe 'ConvertTo-WafCandidate' {
    It 'numbers candidates by descending score' {
        @($result.id) | Should -Be @('c1', 'c2')
        @($result.ruleId) | Should -Be @('920230', '942110')
        $result[0].score | Should -BeGreaterThan $result[1].score
    }

    It 'resolves the rule group and suggests an exclusion' {
        $first = $result[0]
        $first.ruleGroup | Should -Be 'REQUEST-920-PROTOCOL-ENFORCEMENT'
        $first.solution.kind | Should -Be 'exclusion'
        $first.solution.hcl | Should -Match 'match_variable\s+= "RequestArgValues"'
        $first.solution.hcl | Should -Match 'rule_group_name = "REQUEST-920-PROTOCOL-ENFORCEMENT"'
    }

    It 'rounds the range up to whole hours' {
        $result[0].factors[2].label | Should -Be 'aktiv in 4 von 24 Stunden'
    }

    It 'counts an IP without IpRules entry as one rule' {
        $result[0].factors[3].label | Should -Be 'Ø 1,0 Regeln je beteiligter IP'
    }

    It 'copies the row fields and shortens sample values' {
        $first = $result[0]
        $first.policy | Should -Be 'waf-pol-a'
        $first.gateway | Should -Be 'agw-a'
        $first.events | Should -Be 12
        $first.blockedRequests | Should -Be 3
        @($first.ipList) | Should -Be @('10.0.0.1', '10.0.0.2')
        @($first.sampleUris) | Should -Be @('/search', '/list')
        @($first.sampleValues) | Should -Be @(('%2541' * 8) + [char]0x2026)
    }

    It 'adds bucket indexes from the step origin, hosts and uris' {
        $first = $result[0]
        @($first.buckets) | Should -Be @(8, 9)
        @($first.hostList) | Should -Be @('shop.example')
        @($first.uriList) | Should -Be @('/search', '/list')
    }

    It 'counts bucket indexes from the start rounded down to the step' {
        $halfPast = [datetime]::new(2026, 12, 16, 7, 30, 0, [DateTimeKind]::Utc)
        $one = ConvertTo-WafCandidate -Candidates @($candidates[0]) -IpRules @() -From $halfPast -To $to -StepMinutes 60
        @($one.buckets) | Should -Be @(1, 2)
    }

    It 'gives a row without buckets, hosts and uris empty lists' {
        $bare = & $row '942110' '' 'ARGS' 'q' 1 @('192.0.2.66') @('x')
        $bare.Buckets = $null; $bare.HostList = $null; $bare.UriList = $null
        $one = ConvertTo-WafCandidate -Candidates @($bare) -IpRules @() -From $from -To $to -StepMinutes 60
        @($one.buckets).Count | Should -Be 0
        @($one.hostList).Count | Should -Be 0
        @($one.uriList).Count | Should -Be 0
    }
}
