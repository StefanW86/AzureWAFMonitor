function Test-WafPrerequisite {
    <#
    .SYNOPSIS
        Ensures the Az modules are installed and an Azure sign-in exists.
    .DESCRIPTION
        Throws a German message naming the Install-Module command for a missing module (version 3.0 or later).
        Without an Azure context it signs in interactively with Connect-AzAccount.
    .EXAMPLE
        Test-WafPrerequisite
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    param()

    $ErrorActionPreference = 'Stop'
    foreach ($module in 'Az.Accounts', 'Az.OperationalInsights') {
        $installed = @(Get-Module -ListAvailable -Name $module | Where-Object { $_.Version -ge [version]'3.0' })
        if (-not $installed) {
            throw "PowerShell-Modul $module (ab Version 3.0) fehlt. Installieren mit: Install-Module $module -Scope CurrentUser"
        }
    }

    if (-not (Get-AzContext)) {
        try {
            $null = Connect-AzAccount
        } catch {
            throw "Anmeldung an Azure fehlgeschlagen oder abgebrochen: $($_.Exception.Message)"
        }
    }
}
