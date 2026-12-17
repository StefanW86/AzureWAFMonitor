BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
}

Describe 'Test-WafPrerequisite' {
    BeforeEach {
        Mock Get-Module -ParameterFilter { $ListAvailable } -MockWith {
            [pscustomobject]@{ Name = $Name; Version = [version]'3.0.2' }
        }
        Mock Get-AzContext { [pscustomobject]@{ Account = 'user@contoso.example' } }
        Mock Connect-AzAccount { }
    }

    It 'names Install-Module when Az.OperationalInsights is missing' {
        Mock Get-Module -ParameterFilter { $ListAvailable -and $Name -eq 'Az.OperationalInsights' } -MockWith { }

        { Test-WafPrerequisite } | Should -Throw '*Install-Module Az.OperationalInsights -Scope CurrentUser*'
    }

    It 'names Install-Module when only an old Az.Accounts exists' {
        Mock Get-Module -ParameterFilter { $ListAvailable -and $Name -eq 'Az.Accounts' } -MockWith {
            [pscustomobject]@{ Name = 'Az.Accounts'; Version = [version]'2.19.0' }
        }

        { Test-WafPrerequisite } | Should -Throw '*Install-Module Az.Accounts -Scope CurrentUser*'
    }

    It 'reports a failed or cancelled sign-in' {
        Mock Get-AzContext { }
        Mock Connect-AzAccount { throw 'User canceled authentication.' }

        { Test-WafPrerequisite } | Should -Throw '*Anmeldung an Azure fehlgeschlagen oder abgebrochen*'
    }

    It 'signs in without a context' {
        Mock Get-AzContext { }

        Test-WafPrerequisite

        Should -Invoke Connect-AzAccount -Times 1 -Exactly
    }

    It 'keeps an existing context' {
        Test-WafPrerequisite

        Should -Invoke Connect-AzAccount -Times 0 -Exactly
    }
}
