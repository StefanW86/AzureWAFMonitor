function Invoke-WithRetry {
    <#
    .SYNOPSIS
        Runs a Log Analytics call and retries transient failures.
    .DESCRIPTION
        Retries 429, 5xx and timeouts up to 3 times after 2, 4 and 8 seconds, then stops with a message.
        Any other error is rethrown at once.
    .PARAMETER ScriptBlock
        The call to run.
    .EXAMPLE
        Invoke-WithRetry -ScriptBlock { Invoke-AzOperationalInsightsQuery -WorkspaceId $id -Query $kql -Wait 600 }
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][scriptblock]$ScriptBlock
    )

    $ErrorActionPreference = 'Stop'
    $transient = '\b(429|5\d\d)\b|TooManyRequests|InternalServerError|BadGateway|ServiceUnavailable|Timeout|TimedOut|TaskCanceled'
    $retries = 3
    for ($attempt = 0; ; $attempt++) {
        try {
            return & $ScriptBlock
        } catch {
            if ((Get-WafErrorText -ErrorRecord $_) -notmatch $transient) {
                throw
            }
            if ($attempt -eq $retries) {
                throw "Log Analytics antwortet nicht (nach $retries Versuchen): $($_.Exception.Message)"
            }
            Start-Sleep -Seconds (2 * [math]::Pow(2, $attempt))
        }
    }
}
