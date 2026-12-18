BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
    . "$PSScriptRoot/../fixtures/New-WafQueryResponse.ps1"
    $script:utc = { param([string]$Value) [datetime]::Parse($Value, [cultureinfo]::InvariantCulture, 'AdjustToUniversal') }
    $script:workspace = '11111111-2222-3333-4444-555555555555'
    $script:twoHours = @{
        WorkspaceId = $workspace
        From        = & $utc '2026-12-10T10:00:00Z'
        To          = & $utc '2026-12-10T12:00:00Z'
    }
    $script:isFacts = { $Query -match 'summarize Count=count\(\)' }
    $script:isEvents = { $Query -match '\| top \d+ by TimeGenerated desc' }
    $script:isCandidates = { $Query -match 'BlockedRequests=' }
    $script:isIpRules = { $Query -match 'summarize Rules=' }
}

Describe 'Get-WafLogData' {
    BeforeEach {
        Mock Start-Sleep { }
        Mock Invoke-AzOperationalInsightsQuery { New-WafQueryResponse }
    }

    It 'converts numbers and make_set arrays from strings' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Fixture facts }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isCandidates { New-WafQueryResponse -Fixture candidates }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isIpRules { New-WafQueryResponse -Fixture iprules }

        $data = Get-WafLogData @twoHours

        $candidate = @($data.Candidates)[0]
        $candidate.Events | Should -Be 12
        $candidate.Events | Should -BeOfType [int]
        $candidate.BlockedRequests | Should -Be 9
        , $candidate.SampleValues | Should -BeOfType [string[]]
        $candidate.SampleValues | Should -Be @('a', 'b')
        , $candidate.SampleUris | Should -BeOfType [string[]]
        @($candidate.SampleUris).Count | Should -Be 1
        @($candidate.IpList).Count | Should -Be 4
        $candidate.HostList | Should -Be @('shop.contoso.example')
        $candidate.UriList | Should -Be @('/checkout', '/cart')
        $candidate.Buckets | Should -Be @((& $utc '2026-12-10T10:05:00Z'), (& $utc '2026-12-10T10:10:00Z'))
        $candidate.Buckets[0].Kind | Should -Be 'Utc'
        @($data.IpRules)[0].Rules | Should -Be 40
        @($data.Facts).Count | Should -Be 2
        $data.TotalEvents | Should -Be 12
        $data.Step | Should -Be 5
    }

    It 'bins the candidate buckets with the step of the facts' {
        $data = Get-WafLogData @twoHours
        Should -Invoke Invoke-AzOperationalInsightsQuery -ParameterFilter {
            $Query -match 'BlockedRequests=' -and $Query -match 'Buckets=make_set\(bin\(TimeGenerated, 5m\)'
        } -Times 1 -Exactly
        $data.Step | Should -Be 5
    }

    It 'sends every query with the WafEvents prefix, the range and the escaped gateway name' {
        $prefix = (Get-Content -Raw -Path "$PSScriptRoot/../../src/kql/WafEvents.kql") -replace '(?s)\{\{.*$'

        $null = Get-WafLogData @twoHours -GatewayName "AGW'x"

        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 4 -Exactly
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 4 -Exactly -ParameterFilter {
            $Query.StartsWith($prefix) -and
            $Query.Contains('datetime(2026-12-10T10:00:00Z)') -and
            $Query.Contains("in~ ('AGW\'x')") -and
            $WorkspaceId -eq $workspace -and $Wait -eq 600
        }
    }

    It 'halves a full facts slice and merges both halves' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Fixture facts }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter {
            (& $isFacts) -and $Query.Contains('datetime(2026-12-10T12:00:00Z)') -and $Query.Contains('datetime(2026-12-10T10:00:00Z)')
        } { New-WafQueryResponse -Rows ([object[]]::new(500000)) }

        $data = Get-WafLogData @twoHours

        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 3 -Exactly -ParameterFilter $isFacts
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 1 -Exactly -ParameterFilter {
            (& $isFacts) -and $Query.Contains('datetime(2026-12-10T11:00:00Z)') -and $Query.Contains('datetime(2026-12-10T12:00:00Z)')
        }
        @($data.Facts).Count | Should -Be 4
        $data.TotalEvents | Should -Be 24
    }

    It 'halves a facts slice that reports a partial error' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Fixture facts }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter {
            (& $isFacts) -and $Query.Contains('datetime(2026-12-10T12:00:00Z)') -and $Query.Contains('datetime(2026-12-10T10:00:00Z)')
        } { New-WafQueryResponse -Fixture facts -QueryError ([pscustomobject]@{ Code = 'PartialError' }) }

        $data = Get-WafLogData @twoHours

        @($data.Facts).Count | Should -Be 4
    }

    It 'does not halve a slice whose only partial error is an unresolvable table' {
        $missing = [pscustomobject]@{
            Code    = 'PartialError'
            Message = 'There were some errors when processing your query.'
            Details = @([pscustomobject]@{ Code = 'SemanticError'; Message = "Failed to resolve table expression named 'AzureDiagnostics'"; Details = $null })
        }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Fixture facts -QueryError $missing }

        $data = Get-WafLogData @twoHours

        @($data.Facts).Count | Should -Be 2
    }

    It 'halves a slice when a limit error accompanies an unresolvable table' {
        $mixed = [pscustomobject]@{
            Code    = 'PartialError'
            Message = 'There were some errors when processing your query.'
            Details = @(
                [pscustomobject]@{ Code = 'SemanticError'; Message = "Failed to resolve table expression named 'X'" },
                [pscustomobject]@{ Code = 'LimitsExceeded'; Message = 'Query result set has exceeded the internal limit' })
        }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Fixture facts }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter {
            (& $isFacts) -and $Query.Contains('datetime(2026-12-10T12:00:00Z)') -and $Query.Contains('datetime(2026-12-10T10:00:00Z)')
        } { New-WafQueryResponse -Fixture facts -QueryError $mixed }

        $data = Get-WafLogData @twoHours

        @($data.Facts).Count | Should -Be 4
    }

    It 'stops when the candidates result is truncated' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isCandidates {
            New-WafQueryResponse -Fixture candidates -QueryError ([pscustomobject]@{ Code = 'PartialError'; Message = 'limit' })
        }

        { Get-WafLogData @twoHours } |
            Should -Throw 'Zu viele Daten für die FP-Auswertung im Zeitraum *; bitte Zeitraum oder -GatewayName eingrenzen'
    }

    It 'stops when the IP rules result is truncated' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isIpRules { New-WafQueryResponse -Rows ([object[]]::new(500000)) }

        { Get-WafLogData @twoHours } |
            Should -Throw 'Zu viele Daten für die FP-Auswertung im Zeitraum *; bitte Zeitraum oder -GatewayName eingrenzen'
    }

    It 'stops when a 5-minute slice is still full' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Rows ([object[]]::new(500000)) }

        { Get-WafLogData -WorkspaceId $workspace -From (& $utc '2026-12-10T10:00:00Z') -To (& $utc '2026-12-10T10:10:00Z') } |
            Should -Throw 'Zu viele Daten in *; bitte Zeitraum oder -GatewayName eingrenzen'
    }

    It 'does not halve a slice shorter than 10 minutes' {
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isFacts { New-WafQueryResponse -Rows ([object[]]::new(500000)) }

        { Get-WafLogData -WorkspaceId $workspace -From (& $utc '2026-12-10T10:00:00Z') -To (& $utc '2026-12-10T10:09:00Z') } |
            Should -Throw 'Zu viele Daten in *'
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 1 -Exactly -ParameterFilter $isFacts
    }

    # 500000 events exhaust the memory of Windows PowerShell 5.1 (pipeline copies); the logic is the same there.
    It 'does not treat exactly the requested number of events as truncated' -Skip:($PSVersionTable.PSVersion.Major -lt 7) {
        $eventRow = [pscustomobject]@{ TransactionId = 'tx'; AnomalyScore = '' }
        $script:full = [object[]]::new(500000)
        for ($i = 0; $i -lt $script:full.Length; $i++) { $script:full[$i] = $eventRow }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isEvents { New-WafQueryResponse -Rows $script:full }

        $data = Get-WafLogData @twoHours -MaxEvents 500000

        @($data.Events).Count | Should -Be 500000
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 1 -Exactly -ParameterFilter $isEvents
    }

    It 'takes the newest events first and stops at MaxEvents' {
        $script:eventCalls = 0
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter $isEvents {
            $script:eventCalls++
            $rows = Get-Content -Raw -Path "$PSScriptRoot/../fixtures/query-events.json" | ConvertFrom-Json
            $slice = if ($script:eventCalls -eq 1) { $rows[0..2] } else { $rows[3..6] }
            New-WafQueryResponse -Rows $slice
        }

        $data = Get-WafLogData -WorkspaceId $workspace -From (& $utc '2026-12-08T00:00:00Z') -To (& $utc '2026-12-10T12:00:00Z') -MaxEvents 5

        @($data.Events).TransactionId | Should -Be @('tx1', 'tx2', 'tx3', 'tx4', 'tx5')
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 2 -Exactly -ParameterFilter $isEvents
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 1 -Exactly -ParameterFilter {
            $Query.Contains('| top 5 by') -and $Query.Contains('datetime(2026-12-10T12:00:00Z)')
        }
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 1 -Exactly -ParameterFilter {
            $Query.Contains('| top 2 by') -and $Query.Contains('datetime(2026-12-09T00:00:00Z)')
        }
        $data.Step | Should -Be 60
    }

    It 'treats missing tables as an empty result' {
        Mock Invoke-AzOperationalInsightsQuery {
            throw "Operation returned an invalid status code 'BadRequest': Failed to resolve table expression named 'AGWFirewallLogs'"
        }

        $data = Get-WafLogData @twoHours

        @($data.Facts).Count | Should -Be 0
        @($data.Candidates).Count | Should -Be 0
        @($data.Events).Count | Should -Be 0
        $data.TotalEvents | Should -Be 0
    }

    It 'names the role Log Analytics Reader on 403' {
        Mock Invoke-AzOperationalInsightsQuery { throw "Operation returned an invalid status code 'Forbidden'" }

        { Get-WafLogData @twoHours } | Should -Throw '*Log Analytics Reader*'
    }

    It 'names the workspace ID on 404' {
        Mock Invoke-AzOperationalInsightsQuery { throw "Operation returned an invalid status code 'NotFound'" }

        { Get-WafLogData @twoHours } | Should -Throw "*$workspace*"
    }
}
