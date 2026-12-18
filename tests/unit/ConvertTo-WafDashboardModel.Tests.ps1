BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }

    $fact = {
        param($Bucket, $Action, $RuleId, $ClientIp, $UriPath, $Count)
        [pscustomobject]@{
            Bucket = [datetime]$Bucket; Action = $Action; RuleId = $RuleId; ClientIp = $ClientIp
            Host = 'shop.contoso.example'; UriPath = $UriPath; Gateway = 'agw-a'; Policy = 'pol-a'; Count = $Count
        }
    }

    $data = @{
        Facts       = @(
            & $fact '2026-12-16T09:00:00Z' 'Blocked' '949110' '203.0.113.5' '/checkout' 4
            & $fact '2026-12-16T09:15:00Z' 'Matched' '942100' '203.0.113.5' '/checkout' 7
            & $fact '2026-12-16T09:15:00Z' 'Matched' '942100' '198.51.100.7' '/cart' 2
        )
        Candidates  = @()
        IpRules     = @()
        Events      = @(
            [pscustomobject]@{
                TimeGenerated = [datetime]'2026-12-16T09:16:07Z'; Action = 'Matched'; RuleId = '942100'
                RuleGroup = 'REQUEST-942-APPLICATION-ATTACK-SQLI'; ClientIp = '198.51.100.7'; Host = 'shop.contoso.example'
                Uri = '/cart?x=1'; Gateway = 'agw-a'; Policy = 'pol-a'; TransactionId = 'tx1'; MatchVar = 'REQUEST_COOKIES'
                Selector = 'sessionId'; MatchValue = 'abcdefghij' * 5; Message = 'SQL Injection Attack Detected via libinjection'
                AnomalyScore = $null; RuleSetType = 'Microsoft_DefaultRuleSet'; RuleSetVersion = '2.1'
            }
        )
        TotalEvents = 13
        Step        = 15
    }
    $from = [datetime]::new(2026, 12, 16, 0, 0, 0, [DateTimeKind]::Utc)
    $to = [datetime]::new(2026, 12, 17, 0, 0, 0, [DateTimeKind]::Utc)
    $script:model = ConvertTo-WafDashboardModel -Data $data -From $from -To $to -WorkspaceId 'ws-1' -GatewayName @('agw-a')
}

Describe 'ConvertTo-WafDashboardModel' {
    It 'collects dimension values' {
        $model.dims.action | Should -Be @('Blocked', 'Matched')
        $model.dims.ip | Should -Be @('203.0.113.5', '198.51.100.7')
        $model.dims.rule | Should -Be @('949110', '942100')
        @($model.dims.gateway) | Should -Be @('agw-a')
    }

    It 'stores facts column-wise as indices into dims' {
        $model.facts.action | Should -Be @(0, 1, 1)
        $model.facts.ip | Should -Be @(0, 0, 1)
        $model.facts.uri | Should -Be @(0, 0, 1)
        $model.facts.gateway | Should -Be @(0, 0, 0)
        $model.facts.n | Should -Be @(4, 7, 2)
    }

    It 'stores fact buckets as epoch minutes' {
        $model.facts.t | Should -Be @(29956860, 29956875, 29956875)
    }

    It 'fills meta from the query result' {
        $model.meta.workspaceId | Should -Be 'ws-1'
        $model.meta.from | Should -Be '2026-12-16T00:00:00Z'
        $model.meta.to | Should -Be '2026-12-17T00:00:00Z'
        $model.meta.generatedAt | Should -Match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'
        $model.meta.stepMinutes | Should -Be 15
        $model.meta.totalEvents | Should -Be 13
        $model.meta.embeddedEvents | Should -Be 1
        $model.meta.truncated | Should -BeTrue
        $model.meta.fullValues | Should -BeFalse
        @($model.meta.gatewayFilter) | Should -Be @('agw-a')
    }

    It 'converts events and shortens matched values' {
        $first = @($model.events)[0]
        $first.t | Should -Be '2026-12-16T09:16:07Z'
        $first.ruleId | Should -Be '942100'
        $first.tx | Should -Be 'tx1'
        $first.uri | Should -Be '/cart?x=1'
        $first.value | Should -BeExactly ('abcdefghij' * 4 + [char]0x2026)
        $first.score | Should -BeNullOrEmpty
        $first.candidateId | Should -BeNullOrEmpty
    }

    It 'has no candidates without candidate rows' {
        @($model.candidates).Count | Should -Be 0
    }

    It 'keeps full values and is not truncated when everything is embedded' {
        $data.TotalEvents = 1
        $full = ConvertTo-WafDashboardModel -Data $data -From $from -To $to -WorkspaceId 'ws-1' -IncludeFullValues

        @($full.events)[0].value | Should -BeExactly ('abcdefghij' * 5)
        $full.meta.fullValues | Should -BeTrue
        $full.meta.truncated | Should -BeFalse
        @($full.meta.gatewayFilter).Count | Should -Be 0
    }
}

Describe 'ConvertTo-WafDashboardModel with sample data' {
    BeforeAll {
        $from = [datetime]::new(2026, 12, 16, 10, 0, 0, [DateTimeKind]::Utc)
        $to = [datetime]::new(2026, 12, 17, 10, 0, 0, [DateTimeKind]::Utc)
        $script:demo = ConvertTo-WafDashboardModel -Data (New-WafSampleData -From $from -To $to) -From $from -To $to -WorkspaceId 'Beispieldaten'
    }

    It 'contains four candidates numbered by descending score' {
        $candidates = @($demo.candidates)
        @($candidates.id) | Should -Be @('c1', 'c2', 'c3', 'c4')
        @($candidates.score) | Should -Be @($candidates.score | Sort-Object -Descending)
    }

    It 'links an event with a varying selector to its candidate' {
        $candidate = @($demo.candidates) | Where-Object { $_.selectorKey -eq 'sess_*' }
        $linked = @($demo.events) | Where-Object { $_.selector -eq 'sess_8f3a91' }

        $candidate | Should -HaveCount 1
        $linked | Should -Not -BeNullOrEmpty
        @($linked.candidateId | Select-Object -Unique) | Should -Be @($candidate.id)
    }

    It 'leaves events of rules without candidate unlinked' {
        $other = @($demo.events) | Where-Object { $_.ruleId -eq '949110' } | Select-Object -First 1
        $other.candidateId | Should -BeNullOrEmpty
    }

    It 'shortens sample values' {
        $candidate = @($demo.candidates) | Where-Object { $_.selectorKey -eq 'sessionId' }
        @($candidate.sampleValues) | ForEach-Object { $_ | Should -BeExactly ('eyJ1aWQiOjQ3MTEsInJvbGUiOiJjdXN0b21lciJ9' + [char]0x2026) }
    }
}

Describe 'ConvertTo-WafDashboardModel with the same rule on two gateways' {
    It 'links each event to the candidate of its own gateway' {
        $candidate = {
            param($Gateway, $Events)
            [pscustomobject]@{
                Policy = 'waf-pol-a'; Gateway = $Gateway; RuleSetType = 'OWASP'; RuleSetVersion = '3.2'; RuleId = '942100'
                RuleGroup = ''; MatchVar = 'ARGS'; SelectorKey = 'q'; Events = $Events; Requests = $Events
                BlockedRequests = 0; Ips = 3; Uris = 2; Hosts = 1; ActiveHours = 4; Selectors = 1
                SampleValues = [string[]]@('x'); SampleUris = [string[]]@('/s'); IpList = [string[]]@('10.0.0.1')
            }
        }
        $eventRow = {
            param($Gateway)
            [pscustomobject]@{
                TimeGenerated = [datetime]'2026-12-16T09:16:07Z'; Action = 'Matched'; RuleId = '942100'; RuleGroup = ''
                ClientIp = '10.0.0.1'; Host = 'h'; Uri = '/s'; Gateway = $Gateway; Policy = 'waf-pol-a'; TransactionId = "tx-$Gateway"
                MatchVar = 'ARGS'; Selector = 'q'; MatchValue = 'x'; Message = 'm'; AnomalyScore = $null
                RuleSetType = 'OWASP'; RuleSetVersion = '3.2'
            }
        }
        $data = @{
            Facts = @(); IpRules = @(); TotalEvents = 2; Step = 15
            Candidates = @((& $candidate 'agw-a' 5), (& $candidate 'agw-b' 9))
            Events = @((& $eventRow 'agw-a'), (& $eventRow 'agw-b'))
        }
        $from = [datetime]::new(2026, 12, 16, 0, 0, 0, [DateTimeKind]::Utc)
        $result = ConvertTo-WafDashboardModel -Data $data -From $from -To $from.AddDays(1) -WorkspaceId 'ws-1'

        $candidates = @($result.candidates)
        $candidates | Should -HaveCount 2
        foreach ($eventRow in @($result.events)) {
            $expected = @($candidates | Where-Object { $_.gateway -eq $eventRow.gateway }).id
            $eventRow.candidateId | Should -Be $expected
        }
    }
}
