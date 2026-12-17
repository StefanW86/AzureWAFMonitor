BeforeAll {
    $script:repoRoot = (Resolve-Path -Path "$PSScriptRoot/../..").Path
    $script:script = Join-Path $script:repoRoot 'tools/New-ReleaseZip.ps1'

    function Get-ZipEntryName {
        param([string]$Path)
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [System.IO.Compression.ZipFile]::OpenRead($Path)
        try { @($zip.Entries.FullName) } finally { $zip.Dispose() }
    }
}

Describe 'New-ReleaseZip' {
    It 'creates the versioned zip with the customer files only and replaces it on a second call' {
        $path = & $script:script -Version 1.2.3 -OutputDirectory $TestDrive
        & $script:script -Version 1.2.3 -OutputDirectory $TestDrive | Should -Be $path

        Split-Path -Path $path -Leaf | Should -Be 'AzureWAFMonitor-1.2.3.zip'
        $names = Get-ZipEntryName -Path $path
        $names | Should -Contain 'AzureWAFMonitor/Export-WafDashboard.ps1'
        $names | Should -Contain 'AzureWAFMonitor/README.md'
        $names | Should -Contain 'AzureWAFMonitor/src/kql/WafEvents.kql'
        $names | Where-Object { $_ -match '^AzureWAFMonitor/(tests|tools|node_modules|docs)/|/\.|\\' } | Should -BeNullOrEmpty
    }

    It 'leaves out files in dot folders below src' {
        $repo = Join-Path $TestDrive 'repo'
        $null = New-Item -Path (Join-Path $repo 'tools'), (Join-Path $repo 'src/.hidden'), (Join-Path $repo 'src/ps') -ItemType Directory
        Copy-Item -Path $script:script -Destination (Join-Path $repo 'tools')
        Set-Content -Path (Join-Path $repo 'package.json') -Value '{"version":"0.0.1"}'
        foreach ($name in 'Export-WafDashboard.ps1', 'README.md', 'src/ps/a.ps1', 'src/.hidden/secret.txt') {
            Set-Content -Path (Join-Path $repo $name) -Value 'x'
        }

        $path = & (Join-Path $repo 'tools/New-ReleaseZip.ps1') -OutputDirectory (Join-Path $TestDrive 'dist')

        $names = Get-ZipEntryName -Path $path
        $names | Should -Contain 'AzureWAFMonitor/src/ps/a.ps1'
        $names | Should -Not -Contain 'AzureWAFMonitor/src/.hidden/secret.txt'
    }

    It 'rejects an invalid version' {
        { & $script:script -Version 'abc' -OutputDirectory $TestDrive } | Should -Throw
    }

    It 'runs the extracted package with sample data (pwsh)' {
        $path = & $script:script -Version 1.2.3 -OutputDirectory $TestDrive
        $dir = Join-Path $TestDrive 'extract-pwsh'
        Expand-Archive -Path $path -DestinationPath $dir
        $out = Join-Path $TestDrive 'x-pwsh.html'
        & pwsh -NoProfile -File (Join-Path $dir 'AzureWAFMonitor/Export-WafDashboard.ps1') -SampleData -OutputPath $out
        $LASTEXITCODE | Should -Be 0
        $out | Should -Exist
    }

    It 'runs the extracted package with sample data (powershell.exe)' -Skip:(-not (Get-Command -Name powershell.exe -ErrorAction SilentlyContinue)) {
        $path = & $script:script -Version 1.2.3 -OutputDirectory $TestDrive
        $dir = Join-Path $TestDrive 'extract-ps51'
        Expand-Archive -Path $path -DestinationPath $dir
        $out = Join-Path $TestDrive 'x-ps51.html'
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir 'AzureWAFMonitor/Export-WafDashboard.ps1') -SampleData -OutputPath $out
        $LASTEXITCODE | Should -Be 0
        $out | Should -Exist
    }
}

Describe 'README' {
    It 'mentions the parameter <Name>' -ForEach @(
        (Get-Command -Name "$PSScriptRoot/../../Export-WafDashboard.ps1").Parameters.Keys |
            Where-Object { $_ -notin [System.Management.Automation.PSCmdlet]::CommonParameters } |
            ForEach-Object { @{ Name = $_ } }
    ) {
        Get-Content -Path "$script:repoRoot/README.md" -Raw | Should -Match ([regex]::Escape("-$Name"))
    }
}
