BeforeAll {
    $script:exporter = (Resolve-Path -Path "$PSScriptRoot/../../Export-WafDashboard.ps1").Path
}

Describe 'Export-WafDashboard.ps1' {
    It 'writes exactly one dashboard with <Shell>' -TestCases @(
        @{ Shell = 'pwsh' }, @{ Shell = 'powershell.exe' }
    ) {
        if ($Shell -eq 'powershell.exe' -and [Environment]::OSVersion.Platform -ne 'Win32NT') {
            Set-ItResult -Skipped -Because 'Windows PowerShell 5.1 needs Windows'
        }
        $dir = Join-Path $TestDrive $Shell
        $null = New-Item -ItemType Directory -Path $dir
        $out = Join-Path $dir 'd.html'

        $null = & $Shell -NoProfile -File $exporter -SampleData -OutputPath $out

        $LASTEXITCODE | Should -Be 0
        $out | Should -Exist
        @(Get-ChildItem -Path $dir).Count | Should -Be 1
    }

    It 'fails with exit code 1 and writes nothing for an invalid -Last' {
        $out = Join-Path $TestDrive 'bad.html'

        $null = & pwsh -NoProfile -File $exporter -SampleData -Last '5x' -OutputPath $out 2>&1

        $LASTEXITCODE | Should -Be 1
        $out | Should -Not -Exist
    }
}
