BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
}

Describe 'Invoke-WafDashboardExport' {
    It 'requires -WorkspaceId without -SampleData' {
        { Invoke-WafDashboardExport -OutputPath 'TestDrive:/x.html' } | Should -Throw '*-WorkspaceId fehlt*'
        'TestDrive:/x.html' | Should -Not -Exist
    }

    It 'stops at an invalid time range before writing' {
        { Invoke-WafDashboardExport -SampleData -Last '5x' -OutputPath 'TestDrive:/x.html' } | Should -Throw '*-Last*'
        'TestDrive:/x.html' | Should -Not -Exist
    }

    It 'writes the sample dashboard' {
        $file = Invoke-WafDashboardExport -SampleData -OutputPath 'TestDrive:/sample.html'

        $file | Should -BeOfType [System.IO.FileInfo]
        $html = [IO.File]::ReadAllText($file.FullName)
        $json = [regex]::Match($html, '<script id="waf-data" type="application/json">(.*?)</script>', 'Singleline').Groups[1].Value
        $model = $json | ConvertFrom-Json
        $model.meta.truncated | Should -BeTrue
        @($model.dims.gateway).Count | Should -Be 2
        @($model.dims.policy).Count | Should -Be 3
        $model.dims.action | Sort-Object | Should -Be @('Blocked', 'Detected', 'Matched')
    }
}
