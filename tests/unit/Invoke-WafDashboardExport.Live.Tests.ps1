BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
    . "$PSScriptRoot/../fixtures/New-WafQueryResponse.ps1"
    $script:readModel = {
        param([System.IO.FileInfo]$File)
        $html = [IO.File]::ReadAllText($File.FullName)
        [regex]::Match($html, '<script id="waf-data" type="application/json">(.*?)</script>', 'Singleline').Groups[1].Value |
            ConvertFrom-Json
    }
    $script:live = @{
        WorkspaceId = '11111111-2222-3333-4444-555555555555'
        From        = [datetime]::new(2026, 12, 10, 10, 0, 0, [DateTimeKind]::Utc)
        To          = [datetime]::new(2026, 12, 10, 12, 0, 0, [DateTimeKind]::Utc)
    }
}

Describe 'Invoke-WafDashboardExport (live)' {
    BeforeEach {
        Mock Get-Module -ParameterFilter { $ListAvailable } -MockWith {
            [pscustomobject]@{ Name = $Name; Version = [version]'3.3.0' }
        }
        Mock Get-AzContext { [pscustomobject]@{ Account = 'user@contoso.example' } }
        Mock Start-Sleep { }
    }

    It 'writes a dashboard from the queried rows with the gateway filter' {
        Mock Invoke-AzOperationalInsightsQuery { New-WafQueryResponse }
        Mock Invoke-AzOperationalInsightsQuery -ParameterFilter { $Query -match 'summarize Count=count\(\)' } {
            New-WafQueryResponse -Fixture facts
        }

        $file = Invoke-WafDashboardExport @live -GatewayName 'agw-prod-weu' -OutputPath 'TestDrive:/live.html'

        $model = & $readModel $file
        $model.meta.workspaceId | Should -Be '11111111-2222-3333-4444-555555555555'
        $model.meta.totalEvents | Should -Be 12
        $model.meta.stepMinutes | Should -Be 5
        $model.meta.gatewayFilter | Should -Be 'agw-prod-weu'
        @($model.facts.n) | Should -Be @(7, 5)
    }

    It 'writes an empty dashboard when neither table exists' {
        Mock Invoke-AzOperationalInsightsQuery { throw "BadRequest: Failed to resolve table expression named 'AzureDiagnostics'" }

        $file = Invoke-WafDashboardExport @live -OutputPath 'TestDrive:/empty.html'

        $model = & $readModel $file
        $model.meta.totalEvents | Should -Be 0
        @($model.events).Count | Should -Be 0
        @($model.facts.n).Count | Should -Be 0
    }

    It 'checks the prerequisites before querying' {
        Mock Get-AzContext { }
        Mock Connect-AzAccount { throw 'canceled' }
        Mock Invoke-AzOperationalInsightsQuery { New-WafQueryResponse }

        { Invoke-WafDashboardExport @live -OutputPath 'TestDrive:/x.html' } | Should -Throw '*Anmeldung*'
        Should -Invoke Invoke-AzOperationalInsightsQuery -Times 0 -Exactly
        'TestDrive:/x.html' | Should -Not -Exist
    }
}
