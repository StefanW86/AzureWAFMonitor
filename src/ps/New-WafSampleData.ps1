function New-WafSampleData {
    <#
    .SYNOPSIS
        Creates fixed sample query rows for a demo dashboard without Azure access.
    .DESCRIPTION
        Generates deterministic requests within the range and derives Facts, Candidates,
        IpRules and Events from them, in the shape the Log Analytics query returns.
        Covers two gateways, three policies, the actions Blocked, Matched and Detected,
        an excludable cookie candidate, a cookie with varying names, a REQUEST_URI candidate
        and one attacking IP. At most 1000 events are embedded, so the result is truncated.
    .PARAMETER From
        Start of the range (UTC).
    .PARAMETER To
        End of the range (UTC).
    .PARAMETER MaxEvents
        Maximum number of returned events.
    .EXAMPLE
        New-WafSampleData -From (Get-Date).AddDays(-1) -To (Get-Date)
    .NOTES
        Author: Stefan W
        Version: 1.0
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Creates objects in memory only.')]
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)][datetime]$From,
        [Parameter(Mandatory)][datetime]$To,
        [int]$MaxEvents = 50000
    )

    $ErrorActionPreference = 'Stop'
    $step = 15
    $random = [Random]::new(42)
    $seconds = ($To - $From).TotalSeconds
    $events = [System.Collections.Generic.List[object]]::new()
    $matchRows = [System.Collections.Generic.List[object]]::new()

    # One request: one to three rule matches plus the anomaly evaluation 949110.
    $addRequest = {
        param([datetime]$Time, [string]$Gateway, [string]$Policy, [string]$HostName, [string]$Uri,
            [string]$Ip, [object[]]$RuleMatches, [string]$Mode)

        $tx = -join (1..16 | ForEach-Object { '{0:x2}' -f $random.Next(256) })
        $base = [ordered]@{
            TimeGenerated = $Time; Action = $null; RuleId = $null; RuleGroup = $null; ClientIp = $Ip; Host = $HostName
            Uri = $Uri; Gateway = $Gateway; Policy = $Policy; TransactionId = $tx; MatchVar = ''; Selector = ''
            MatchValue = ''; Message = $null; AnomalyScore = $null
            RuleSetType = 'Microsoft_DefaultRuleSet'; RuleSetVersion = '2.1'
        }
        foreach ($ruleMatch in $RuleMatches) {
            $wafEvent = [pscustomobject]$base
            $wafEvent.Action = if ($Mode -eq 'Detection') { 'Detected' } else { 'Matched' }
            $wafEvent.RuleId = $ruleMatch.RuleId
            $wafEvent.RuleGroup = $ruleMatch.RuleGroup
            $wafEvent.MatchVar = $ruleMatch.MatchVar
            $wafEvent.Selector = $ruleMatch.Selector
            $wafEvent.MatchValue = $ruleMatch.Value
            $wafEvent.Message = $ruleMatch.Message
            $events.Add($wafEvent)
            if ($ruleMatch.Candidate) { $matchRows.Add(@{ Event = $wafEvent; SelectorKey = $ruleMatch.SelectorKey }) }
        }
        $evaluation = [pscustomobject]$base
        $evaluation.Action = if ($Mode -eq 'Detection') { 'Detected' } else { 'Blocked' }
        $evaluation.RuleId = '949110'
        $evaluation.RuleGroup = 'BLOCKING-EVALUATION'
        $evaluation.Message = 'Inbound Anomaly Score Exceeded (Total Score: 8)'
        $evaluation.AnomalyScore = 8
        $events.Add($evaluation)
    }
    $randomTime = { $From.AddSeconds($random.NextDouble() * $seconds) }
    $match = {
        param($RuleId, $RuleGroup, $MatchVar, $Selector, $Value, $Message, $SelectorKey = $Selector, $Candidate = $true)
        @{ RuleId = $RuleId; RuleGroup = $RuleGroup; MatchVar = $MatchVar; Selector = $Selector
            SelectorKey = $SelectorKey; Value = $Value; Message = $Message; Candidate = $Candidate
        }
    }
    $sqli = 'SQLI'
    $sqliExtras = @(
        @('942200', 'Detects MySQL comment-/space-obfuscated injections and backtick termination'),
        @('942260', 'Detects basic SQL authentication bypass attempts 2/3')
    )
    $withExtras = {
        param($Primary)
        $result = @($Primary)
        foreach ($extra in $sqliExtras | Select-Object -First $random.Next(3)) {
            $result += & $match $extra[0] $sqli $Primary.MatchVar $Primary.Selector $Primary.Value $extra[1] $Primary.SelectorKey $false
        }
        $result
    }

    # False positive: a session cookie that libinjection mistakes for SQL, from many clients.
    $shopUris = '/checkout', '/cart', '/account/orders', '/product/4711?variant=blue'
    for ($i = 0; $i -lt 400; $i++) {
        $value = "eyJ1aWQiOjQ3MTEsInJvbGUiOiJjdXN0b21lciJ9'$($random.Next(100000, 999999))--x"
        $primary = & $match '942100' $sqli 'REQUEST_COOKIES' 'sessionId' $value 'SQL Injection Attack Detected via libinjection'
        & $addRequest (& $randomTime) 'agw-prod-weu' 'waf-pol-shop' 'shop.contoso.example' $shopUris[$i % 4] `
            "203.0.113.$($i % 130 + 1)" (& $withExtras $primary) 'Prevention'
    }

    # False positive: a cookie whose name varies per session.
    for ($i = 0; $i -lt 160; $i++) {
        $selector = 'sess_{0:x6}' -f (0x8f3a91 + ($i % 27) * 0x111)
        $primary = & $match '942430' $sqli 'REQUEST_COOKIES' $selector "a1;b2;c3;d4;e5;f6;g7;h8;i9;j0;k1;l2;$i" `
            'Restricted SQL Character Anomaly Detection (cookies): # of special characters exceeded (12)' 'sess_*'
        & $addRequest (& $randomTime) 'agw-prod-weu' 'waf-pol-shop' 'shop.contoso.example' $shopUris[$i % 4] `
            "198.51.100.$($i % 45 + 1)" @($primary) 'Prevention'
    }

    # False positive: a partner import passes a feed URL in the query string.
    for ($i = 0; $i -lt 90; $i++) {
        $uri = "/api/v1/import?source=https://partner$($i % 5).example/feed.xml"
        $primary = & $match '931130' 'RFI' 'REQUEST_URI' '' $uri `
            'Possible Remote File Inclusion (RFI) Attack: Off-Domain Reference/Link'
        & $addRequest (& $randomTime) 'agw-prod-neu' 'waf-pol-api' 'api.contoso.example' $uri `
            "198.18.0.$($i % 25 + 1)" @($primary) 'Prevention'
    }

    # Sensitive header: its value must not appear unmasked.
    for ($i = 0; $i -lt 20; $i++) {
        $primary = & $match '942440' $sqli 'REQUEST_HEADERS' 'Authorization' `
            "Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiI0NzExIn0.c2lnbmF0dXJl--$i" 'SQL Comment Sequence Detected' 'Authorization' $false
        & $addRequest (& $randomTime) 'agw-prod-neu' 'waf-pol-api' 'api.contoso.example' '/api/v1/orders' `
            "198.18.0.$($i % 25 + 1)" @($primary) 'Prevention'
    }

    # Detection-mode policy: logged only.
    for ($i = 0; $i -lt 70; $i++) {
        $primary = & $match '920320' 'PROTOCOL-ENFORCEMENT' 'REQUEST_HEADERS' 'User-Agent' '' 'Missing User Agent Header' 'User-Agent' $false
        & $addRequest (& $randomTime) 'agw-prod-neu' 'waf-pol-default' 'intranet.contoso.example' '/reports' `
            "10.20.0.$($i % 12 + 1)" @($primary) 'Detection'
    }

    # Attacker: one IP probing 40 rules within 20 minutes.
    $groups = @{
        '930' = 'LFI'; '931' = 'RFI'; '932' = 'RCE'; '933' = 'PHP'; '941' = 'XSS'; '942' = $sqli; '944' = 'JAVA'
    }
    $attackRules = @(
        '930100', '930110', '930120', '930130', '931100', '931110', '931120',
        '932100', '932105', '932110', '932115', '932120', '932130', '932140', '932150', '932160', '932170', '932171',
        '933100', '933110', '933120', '933130', '933140', '933150', '933160',
        '941100', '941110', '941120', '941130', '941140', '941150', '941160',
        '942110', '942120', '942130', '942140', '942150', '942160', '942170', '944100'
    )
    $attackStart = $From.AddSeconds($seconds * 0.6)
    $attackUris = '/wp-login.php', '/.env', '/admin/config.php', '/cgi-bin/test.cgi', '/search?q=x'
    for ($i = 0; $i -lt $attackRules.Count; $i++) {
        $rule = $attackRules[$i]
        $primary = & $match $rule $groups[$rule.Substring(0, 3)] 'ARGS' 'q' "../../etc/passwd<script>alert($i)</script>" `
            "Attack pattern detected (rule $rule)" 'q' ($rule -eq '942110')
        $target = if ($i % 2) { @('agw-prod-neu', 'waf-pol-api', 'api.contoso.example') } else { @('agw-prod-weu', 'waf-pol-shop', 'shop.contoso.example') }
        & $addRequest $attackStart.AddSeconds($i * 30) $target[0] $target[1] $target[2] $attackUris[$i % 5] `
            '192.0.2.66' @($primary) 'Prevention'
    }

    $uriPath = { param($Uri) ($Uri -split '\?', 2)[0] }

    # Aligned to the step in epoch time, like KQL bin().
    $bucketTicks = [long]$step * [TimeSpan]::TicksPerMinute
    $bucketOf = { param([datetime]$Time) [datetime]::new([math]::Floor($Time.ToUniversalTime().Ticks / $bucketTicks) * $bucketTicks, [DateTimeKind]::Utc) }
    $factIndex = [ordered]@{}
    foreach ($wafEvent in $events) {
        $bucket = & $bucketOf $wafEvent.TimeGenerated
        $path = & $uriPath $wafEvent.Uri
        $key = "$($bucket.Ticks)|$($wafEvent.Action)|$($wafEvent.RuleId)|$($wafEvent.ClientIp)|$($wafEvent.Host)|$path|$($wafEvent.Gateway)|$($wafEvent.Policy)"
        if (-not $factIndex.Contains($key)) {
            $factIndex[$key] = [pscustomobject]@{
                Bucket = $bucket; Action = $wafEvent.Action; RuleId = $wafEvent.RuleId; ClientIp = $wafEvent.ClientIp; Host = $wafEvent.Host
                UriPath = $path; Gateway = $wafEvent.Gateway; Policy = $wafEvent.Policy; Count = 0
            }
        }
        $factIndex[$key].Count++
    }

    $blockedTx = @{}
    foreach ($wafEvent in $events) {
        if ($wafEvent.Action -eq 'Blocked') { $blockedTx[$wafEvent.TransactionId] = $true }
    }
    $candidates = foreach ($group in $matchRows | Group-Object -Property {
            $e = $_.Event
            "$($e.Policy)|$($e.Gateway)|$($e.RuleId)|$($e.MatchVar)|$($_.SelectorKey)"
        }) {
        $rows = @($group.Group.Event)
        $first = $rows[0]
        $transactions = @($rows.TransactionId | Select-Object -Unique)
        $uris = @($rows | ForEach-Object { & $uriPath $_.Uri } | Select-Object -Unique)
        $ips = @($rows.ClientIp | Select-Object -Unique)
        [pscustomobject]@{
            Policy = $first.Policy; Gateway = $first.Gateway; RuleSetType = $first.RuleSetType
            RuleSetVersion = $first.RuleSetVersion; RuleId = $first.RuleId; RuleGroup = $first.RuleGroup
            MatchVar = $first.MatchVar; SelectorKey = $group.Group[0].SelectorKey
            Events          = $rows.Count
            Requests        = $transactions.Count
            BlockedRequests = @($transactions | Where-Object { $blockedTx.ContainsKey($_) }).Count
            Ips             = $ips.Count
            Uris            = $uris.Count
            Hosts           = @($rows.Host | Select-Object -Unique).Count
            ActiveHours     = @($rows | ForEach-Object { $_.TimeGenerated.ToString('yyyyMMddHH') } | Select-Object -Unique).Count
            Selectors       = @($rows.Selector | Select-Object -Unique).Count
            SampleValues    = [string[]]@($rows.MatchValue | Select-Object -Unique -First 5)
            SampleUris      = [string[]]@($uris | Select-Object -First 5)
            IpList          = [string[]]$ips
            HostList        = [string[]]@($rows.Host | Select-Object -Unique)
            UriList         = [string[]]$uris
            Buckets         = [long[]]@($rows | ForEach-Object { ((& $bucketOf $_.TimeGenerated) - [datetime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).TotalMinutes } | Sort-Object -Unique)
        }
    }

    $ipRules = foreach ($group in $events | Where-Object { $_.RuleId -ne '949110' } | Group-Object -Property ClientIp) {
        [pscustomobject]@{ ClientIp = $group.Name; Rules = @($group.Group.RuleId | Select-Object -Unique).Count }
    }

    @{
        Facts       = @($factIndex.Values)
        Candidates  = @($candidates)
        IpRules     = @($ipRules)
        Events      = @($events | Sort-Object -Property TimeGenerated -Descending | Select-Object -First ([math]::Min($MaxEvents, 1000)))
        TotalEvents = $events.Count
        Step        = $step
    }
}
