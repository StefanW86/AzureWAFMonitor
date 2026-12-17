BeforeAll {
    Get-ChildItem -Path "$PSScriptRoot/../../src/ps/*.ps1" | ForEach-Object { . $_.FullName }
}

Describe 'Invoke-WithRetry' {
    BeforeEach {
        Mock Start-Sleep { }
        $script:calls = 0
    }

    It 'retries 429 with 2 and 4 seconds and returns the result' {
        $result = Invoke-WithRetry -ScriptBlock {
            $script:calls++
            if ($script:calls -le 2) { throw "Operation returned an invalid status code 'TooManyRequests'" }
            'ok'
        }

        $result | Should -Be 'ok'
        Should -Invoke Start-Sleep -Times 2 -Exactly
        Should -Invoke Start-Sleep -Times 1 -Exactly -ParameterFilter { $Seconds -eq 2 }
        Should -Invoke Start-Sleep -Times 1 -Exactly -ParameterFilter { $Seconds -eq 4 }
    }

    It 'gives up after 3 retries of 503' {
        {
            Invoke-WithRetry -ScriptBlock {
                $script:calls++
                throw "Operation returned an invalid status code 'ServiceUnavailable'"
            }
        } | Should -Throw "Log Analytics antwortet nicht (nach 3 Versuchen): *ServiceUnavailable*"

        $script:calls | Should -Be 4
        Should -Invoke Start-Sleep -Times 1 -Exactly -ParameterFilter { $Seconds -eq 8 }
    }

    It 'retries a timeout from an inner exception' {
        $result = Invoke-WithRetry -ScriptBlock {
            $script:calls++
            if ($script:calls -eq 1) {
                throw [System.AggregateException]::new([System.Threading.Tasks.TaskCanceledException]::new())
            }
            'ok'
        }

        $result | Should -Be 'ok'
    }

    It 'does not retry a 400' {
        {
            Invoke-WithRetry -ScriptBlock {
                $script:calls++
                throw "Operation returned an invalid status code 'BadRequest'"
            }
        } | Should -Throw '*BadRequest*'

        $script:calls | Should -Be 1
        Should -Invoke Start-Sleep -Times 0 -Exactly
    }
}
