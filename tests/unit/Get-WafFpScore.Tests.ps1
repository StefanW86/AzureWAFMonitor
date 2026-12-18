BeforeAll {
    . "$PSScriptRoot/../../src/ps/Get-WafFpScore.ps1"

    $script:row = {
        param($Ips, $Uris, $Hosts, $ActiveHours, [string[]]$IpList)
        [pscustomobject]@{ Ips = $Ips; Uris = $Uris; Hosts = $Hosts; ActiveHours = $ActiveHours; IpList = $IpList }
    }
}

Describe 'Get-WafFpScore' {
    It 'rates many harmless IPs on many URIs as high' {
        $rules = @{ '10.0.0.1' = 1; '10.0.0.2' = 1; '10.0.0.3' = 2; '10.0.0.4' = 4 }
        $candidate = & $row 120 38 1 20 @('10.0.0.1', '10.0.0.2', '10.0.0.3', '10.0.0.4', '10.0.0.5')

        $result = Get-WafFpScore -Candidate $candidate -RulesByIp $rules -Hours 24

        $result.score | Should -Be 0.94
        $result.level | Should -Be 'hoch'
        @($result.factors.label) | Should -Be @(
            '120 verschiedene Client-IPs'
            '38 URIs auf 1 Host(s)'
            'aktiv in 20 von 24 Stunden'
            'Ø 1,8 Regeln je beteiligter IP'
        )
        @($result.factors.strength) | Should -Be @('stark', 'stark', 'stark', 'stark')
    }

    It 'caps the active hours in the label at the range hours' {
        $candidate = & $row 5 3 1 25 @('192.0.2.1')

        $result = Get-WafFpScore -Candidate $candidate -RulesByIp @{} -Hours 24

        $result.factors[2].label | Should -Be 'aktiv in 24 von 24 Stunden'
    }

    It 'rates a single IP hitting many rules as low' {
        $candidate = & $row 1 1 1 1 @('192.0.2.66')

        $result = Get-WafFpScore -Candidate $candidate -RulesByIp @{ '192.0.2.66' = 40 } -Hours 24

        $result.score | Should -Be 0.01
        $result.level | Should -Be 'niedrig'
        @($result.factors.strength) | Should -Be @('schwach', 'schwach', 'schwach', 'schwach')
        $result.factors[3].label | Should -Be 'Ø 40,0 Regeln je beteiligter IP'
    }

    It 'rates a medium spread as medium' {
        $ips = @(1..10 | ForEach-Object { "10.0.0.$_" })
        $rules = @{}
        $ips | ForEach-Object { $rules[$_] = 1 }

        $result = Get-WafFpScore -Candidate (& $row 10 3 1 6 $ips) -RulesByIp $rules -Hours 24

        $result.score | Should -Be 0.59
        $result.level | Should -Be 'mittel'
        @($result.factors.strength) | Should -Be @('mittel', 'schwach', 'schwach', 'stark')
    }
}
