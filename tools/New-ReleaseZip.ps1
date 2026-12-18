<#
.SYNOPSIS
    Builds the customer release zip of the WAF dashboard exporter.
.DESCRIPTION
    Packs Export-WafDashboard.ps1, src/ and README.md under the root folder AzureWAFMonitor/
    into <OutputDirectory>/AzureWAFMonitor-<Version>.zip, replacing an existing zip of that version,
    and returns the path. Dotfiles are left out.
.PARAMETER Version
    Semantic version for the file name; default is the version from package.json.
.PARAMETER OutputDirectory
    Target folder, default dist/ in the repository.
.EXAMPLE
    pwsh -NoProfile -File tools/New-ReleaseZip.ps1 -Version 1.2.3
.NOTES
    Author: Stefan W
    Version: 1.0
#>
#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
[OutputType([string])]
param(
    [ValidatePattern('^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$')]
    [string]$Version,

    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = (Resolve-Path -Path "$PSScriptRoot/..").Path
if (-not $Version) {
    $Version = (Get-Content -Path (Join-Path $root 'package.json') -Raw | ConvertFrom-Json).version
}
if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $root 'dist'
}
$null = New-Item -Path $OutputDirectory -ItemType Directory -Force
$zipPath = Join-Path (Resolve-Path -Path $OutputDirectory).Path "AzureWAFMonitor-$Version.zip"

$files = @(
    Get-Item -Path (Join-Path $root 'Export-WafDashboard.ps1'), (Join-Path $root 'README.md')
    Get-ChildItem -Path (Join-Path $root 'src') -Recurse -File
) | Where-Object { $_.FullName.Substring($root.Length) -notmatch '[\\/]\.' }

if ($PSCmdlet.ShouldProcess($zipPath, 'Create release zip')) {
    Remove-Item -Path $zipPath -ErrorAction SilentlyContinue
    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
    try {
        foreach ($file in $files) {
            $entry = 'AzureWAFMonitor/' + $file.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
            $null = [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entry)
        }
    } finally {
        $zip.Dispose()
    }
}
$zipPath
