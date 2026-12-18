BeforeAll {
    . "$PSScriptRoot/../../src/ps/Resolve-WafTimeRange.ps1"
    Mock Get-Date { [datetime]::new(2026, 12, 17, 10, 0, 0, [DateTimeKind]::Utc) }
}

Describe 'Resolve-WafTimeRange' {
    It 'resolves -Last 7d relative to now in UTC' {
        $range = Resolve-WafTimeRange -Last '7d'

        $range.From | Should -Be ([datetime]::new(2026, 12, 10, 10, 0, 0, [DateTimeKind]::Utc))
        $range.To | Should -Be ([datetime]::new(2026, 12, 17, 10, 0, 0, [DateTimeKind]::Utc))
        $range.From.Kind | Should -Be 'Utc'
        $range.To.Kind | Should -Be 'Utc'
    }

    It 'defaults to the last 24 hours' {
        $range = Resolve-WafTimeRange

        $range.From | Should -Be ([datetime]::new(2026, 12, 16, 10, 0, 0, [DateTimeKind]::Utc))
        $range.To | Should -Be ([datetime]::new(2026, 12, 17, 10, 0, 0, [DateTimeKind]::Utc))
    }

    It 'treats -From/-To without offset as local time' {
        $from = [datetime]::new(2026, 12, 1, 8, 0, 0)
        $to = [datetime]::new(2026, 12, 2, 8, 0, 0)

        $range = Resolve-WafTimeRange -From $from -To $to

        $range.From | Should -Be ([DateTimeOffset]::new($from, [TimeZoneInfo]::Local.GetUtcOffset($from)).UtcDateTime)
        $range.To | Should -Be ([DateTimeOffset]::new($to, [TimeZoneInfo]::Local.GetUtcOffset($to)).UtcDateTime)
        $range.From.Kind | Should -Be 'Utc'
    }

    It 'keeps -From/-To given in UTC' {
        $range = Resolve-WafTimeRange -From ([datetime]'2026-12-01T08:00:00Z') -To ([datetime]'2026-12-01T09:30:00Z')

        $range.From | Should -Be ([datetime]::new(2026, 12, 1, 8, 0, 0, [DateTimeKind]::Utc))
        $range.To | Should -Be ([datetime]::new(2026, 12, 1, 9, 30, 0, [DateTimeKind]::Utc))
    }

    It 'rejects -Last combined with -From/-To' {
        { Resolve-WafTimeRange -Last '24h' -From ([datetime]'2026-12-01T08:00:00Z') -To ([datetime]'2026-12-02T08:00:00Z') } |
            Should -Throw '*nicht kombinierbar*'
    }

    It 'rejects -From not before -To' {
        { Resolve-WafTimeRange -From ([datetime]'2026-12-02T08:00:00Z') -To ([datetime]'2026-12-02T08:00:00Z') } |
            Should -Throw '*-From muss vor -To liegen*'
    }

    It 'rejects -From without -To' {
        { Resolve-WafTimeRange -From ([datetime]'2026-12-02T08:00:00Z') } | Should -Throw '*nur zusammen*'
    }

    It 'rejects -To without -From' {
        { Resolve-WafTimeRange -To ([datetime]'2026-12-02T08:00:00Z') } | Should -Throw '*nur zusammen*'
    }

    It 'rejects -Last <Last>' -TestCases @(
        @{ Last = '5x' }, @{ Last = '0h' }, @{ Last = '91d' }, @{ Last = '2161h' }, @{ Last = '7' }, @{ Last = '99999999999d' }
    ) {
        { Resolve-WafTimeRange -Last $Last } | Should -Throw '*Ungültiger Wert für -Last*'
    }

    It 'accepts the limits 1h and 90d' {
        (Resolve-WafTimeRange -Last '1h').From | Should -Be ([datetime]::new(2026, 12, 17, 9, 0, 0, [DateTimeKind]::Utc))
        (Resolve-WafTimeRange -Last '90d').From | Should -Be ([datetime]::new(2026, 9, 18, 10, 0, 0, [DateTimeKind]::Utc))
    }

    It 'rejects -To in the future' {
        { Resolve-WafTimeRange -From ([datetime]'2026-12-17T08:00:00Z') -To ([datetime]'2026-12-17T11:00:00Z') } |
            Should -Throw '*in der Zukunft*'
    }
}
