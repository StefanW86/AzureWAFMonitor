BeforeDiscovery {
    $script:noWorkspace = -not $env:WAF_TEST_WORKSPACE_ID
}

BeforeAll {
    $script:root = (Resolve-Path -Path "$PSScriptRoot/../..").Path
    Get-ChildItem -Path "$root/src/ps/*.ps1" | ForEach-Object { . $_.FullName }
}

Describe 'Log Analytics' -Skip:$noWorkspace {
    It 'exports the last 7 days with exit code 0' {
        $out = Join-Path $TestDrive 'live.html'

        $null = & pwsh -NoProfile -File "$root/Export-WafDashboard.ps1" -WorkspaceId $env:WAF_TEST_WORKSPACE_ID -Last 7d -OutputPath $out

        $LASTEXITCODE | Should -Be 0
        $html = [IO.File]::ReadAllText($out)
        $model = [regex]::Match($html, '<script id="waf-data" type="application/json">(.*?)</script>', 'Singleline').Groups[1].Value |
            ConvertFrom-Json
        $model.meta.totalEvents | Should -BeGreaterOrEqual 0
    }

    It 'runs every query without an error and fills the facts columns' {
        $script:responses = [System.Collections.Generic.List[object]]::new()
        $realQuery = Get-Command -Name Invoke-AzOperationalInsightsQuery -CommandType Cmdlet
        Mock Invoke-AzOperationalInsightsQuery {
            $response = & $realQuery -WorkspaceId $WorkspaceId -Query $Query -Wait $Wait
            $script:responses.Add($response)
            $response
        }
        $now = (Get-Date).ToUniversalTime()

        Test-WafPrerequisite
        $data = Get-WafLogData -WorkspaceId $env:WAF_TEST_WORKSPACE_ID -From $now.AddDays(-7) -To $now -MaxEvents 100

        $script:responses.Count | Should -BeGreaterThan 0
        @($script:responses | Where-Object { $_.Error }).Count | Should -Be 0
        foreach ($row in @($data.Facts)) {
            foreach ($column in 'Bucket', 'Action', 'RuleId', 'Gateway', 'Policy') {
                $row.$column | Should -Not -BeNullOrEmpty -Because "Facts.$column"
            }
        }
    }
}
