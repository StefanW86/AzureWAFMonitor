BeforeAll {
    . "$PSScriptRoot/../../src/ps/New-WafSampleData.ps1"
    $script:from = [datetime]::new(2026, 12, 16, 10, 0, 0, [DateTimeKind]::Utc)
    $script:to = [datetime]::new(2026, 12, 17, 10, 0, 0, [DateTimeKind]::Utc)
    $script:data = New-WafSampleData -From $from -To $to
}

Describe 'New-WafSampleData' {
    It 'covers two gateways, three policies and all actions' {
        @($data.Facts.Gateway | Sort-Object -Unique).Count | Should -Be 2
        @($data.Facts.Policy | Sort-Object -Unique).Count | Should -Be 3
        $data.Facts.Action | Sort-Object -Unique | Should -Be @('Blocked', 'Detected', 'Matched')
    }

    It 'keeps all rows inside the time range' {
        $data.Events.TimeGenerated | Where-Object { $_ -lt $from -or $_ -ge $to } | Should -BeNullOrEmpty
        $data.Facts.Bucket | Where-Object { $_ -lt $from.AddMinutes(-$data.Step) -or $_ -ge $to } | Should -BeNullOrEmpty
    }

    It 'aligns the fact buckets to the step in epoch time' {
        $epoch = [datetime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
        $data.Facts.Bucket | Where-Object { (($_.ToUniversalTime() - $epoch).TotalMinutes % $data.Step) -ne 0 } | Should -BeNullOrEmpty
    }

    It 'gives every candidate buckets inside the range, hosts and uris' {
        foreach ($candidate in $data.Candidates) {
            @($candidate.Buckets).Count | Should -BeGreaterThan 0
            $epoch = [datetime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
            $candidate.Buckets | Where-Object { $_ -lt ($from - $epoch).TotalMinutes - $data.Step -or $_ -ge ($to - $epoch).TotalMinutes -or $_ % $data.Step } | Should -BeNullOrEmpty
            @($candidate.HostList).Count | Should -BeGreaterThan 0
            @($candidate.UriList).Count | Should -BeGreaterThan 0
        }
    }

    It 'contains the excludable sessionId candidate' {
        $candidate = $data.Candidates | Where-Object { $_.MatchVar -eq 'REQUEST_COOKIES' -and $_.SelectorKey -eq 'sessionId' -and $_.RuleId -eq '942100' }
        $candidate | Should -HaveCount 1
        $candidate.Ips | Should -BeGreaterThan 100
    }

    It 'contains the candidate with varying selector' {
        $candidate = $data.Candidates | Where-Object { $_.MatchVar -eq 'REQUEST_COOKIES' -and $_.SelectorKey -eq 'sess_*' }
        $candidate | Should -HaveCount 1
        $candidate.Selectors | Should -Be 27
    }

    It 'contains the REQUEST_URI candidate on one path' {
        $candidate = $data.Candidates | Where-Object { $_.MatchVar -eq 'REQUEST_URI' -and $_.RuleId -eq '931130' }
        $candidate | Should -HaveCount 1
        $candidate.SampleUris | Should -Be @('/api/v1/import')
    }

    It 'contains an attacker IP with 40 rules' {
        @($data.IpRules | Where-Object Rules -EQ 40) | Should -HaveCount 1
    }

    It 'has exactly four candidate rows' {
        @($data.Candidates) | Should -HaveCount 4
    }

    It 'has one attacker candidate whose IP has 40 rules' {
        $attackerIp = ($data.IpRules | Where-Object Rules -EQ 40).ClientIp
        @($data.Candidates | Where-Object { $_.IpList -contains $attackerIp -and $_.IpList.Count -eq 1 }) | Should -HaveCount 1
    }

    It 'uses selectors that the SelectorKey rule maps to sess_*' {
        $selectors = @($data.Events | Where-Object { $_.Selector -like 'sess_*' } | ForEach-Object Selector | Sort-Object -Unique)
        $selectors | ForEach-Object { $_ -replace '([0-9a-fA-F-]{6,}|\d+)$', '*' } | Sort-Object -Unique | Should -Be 'sess_*'
    }

    It 'uses DRS rule group names' {
        $groups = @($data.Candidates.RuleGroup) + @($data.Events.RuleGroup) | Sort-Object -Unique
        $groups | Where-Object { $_ -like 'REQUEST-*' } | Should -BeNullOrEmpty
        ($data.Candidates | Where-Object RuleId -EQ '942100').RuleGroup | Should -Be 'SQLI'
        ($data.Candidates | Where-Object RuleId -EQ '931130').RuleGroup | Should -Be 'RFI'
        ($data.Events | Where-Object RuleId -EQ '920320' | Select-Object -First 1).RuleGroup | Should -Be 'PROTOCOL-ENFORCEMENT'
        ($data.Events | Where-Object RuleId -EQ '941100' | Select-Object -First 1).RuleGroup | Should -Be 'XSS'
    }

    It 'is truncated' {
        $data.TotalEvents | Should -BeGreaterThan @($data.Events).Count
        ($data.Facts | Measure-Object -Property Count -Sum).Sum | Should -Be $data.TotalEvents
    }

    It 'pairs one to three matched events with one blocking event per blocked request' {
        $blocked = $data.Events | Where-Object { $_.Action -eq 'Blocked' } | Select-Object -First 20
        foreach ($block in $blocked) {
            $block.RuleId | Should -Be '949110'
            $block.Message | Should -Be 'Inbound Anomaly Score Exceeded (Total Score: 8)'
            $matched = @($data.Events | Where-Object { $_.TransactionId -eq $block.TransactionId -and $_.Action -eq 'Matched' })
            $matched.Count | Should -BeIn @(1, 2, 3)
        }
    }
}
