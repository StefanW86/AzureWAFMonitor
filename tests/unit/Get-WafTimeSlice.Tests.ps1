BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
    $script:utc = { param([string]$Value) [datetime]::Parse($Value, [cultureinfo]::InvariantCulture, 'AdjustToUniversal') }
}

Describe 'Get-WafTimeSlice' {
    It 'cuts 2.5 days into 1 d, 1 d and 0.5 d without gaps or overlap' {
        $slices = @(Get-WafTimeSlice -From (& $utc '2026-12-08T00:00:00Z') -To (& $utc '2026-12-10T12:00:00Z'))

        $slices.Count | Should -Be 3
        $slices[0].From | Should -Be (& $utc '2026-12-08T00:00:00Z')
        $slices[0].To | Should -Be (& $utc '2026-12-09T00:00:00Z')
        $slices[1].From | Should -Be (& $utc '2026-12-09T00:00:00Z')
        $slices[1].To | Should -Be (& $utc '2026-12-10T00:00:00Z')
        $slices[2].From | Should -Be (& $utc '2026-12-10T00:00:00Z')
        $slices[2].To | Should -Be (& $utc '2026-12-10T12:00:00Z')
    }

    It 'returns one slice for a short range' {
        $slices = @(Get-WafTimeSlice -From (& $utc '2026-12-10T10:00:00Z') -To (& $utc '2026-12-10T12:00:00Z'))

        $slices.Count | Should -Be 1
    }
}
