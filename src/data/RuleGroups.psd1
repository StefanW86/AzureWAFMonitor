@{
    Microsoft_DefaultRuleSet = @{
        '911'   = 'METHOD-ENFORCEMENT'
        '920'   = 'PROTOCOL-ENFORCEMENT'
        '921'   = 'PROTOCOL-ATTACK'
        '930'   = 'LFI'
        '931'   = 'RFI'
        '932'   = 'RCE'
        '933'   = 'PHP'
        '934'   = 'NODEJS'
        '941'   = 'XSS'
        '942'   = 'SQLI'
        '943'   = 'FIX'
        '944'   = 'JAVA'
        '99005' = 'MS-ThreatIntel-WebShells'
    }
    OWASP                    = @{
        '911' = 'REQUEST-911-METHOD-ENFORCEMENT'
        '913' = 'REQUEST-913-SCANNER-DETECTION'
        '920' = 'REQUEST-920-PROTOCOL-ENFORCEMENT'
        '921' = 'REQUEST-921-PROTOCOL-ATTACK'
        '930' = 'REQUEST-930-APPLICATION-ATTACK-LFI'
        '931' = 'REQUEST-931-APPLICATION-ATTACK-RFI'
        '932' = 'REQUEST-932-APPLICATION-ATTACK-RCE'
        '933' = 'REQUEST-933-APPLICATION-ATTACK-PHP'
        '941' = 'REQUEST-941-APPLICATION-ATTACK-XSS'
        '942' = 'REQUEST-942-APPLICATION-ATTACK-SQLI'
        '943' = 'REQUEST-943-APPLICATION-ATTACK-SESSION-FIXATION'
        '944' = 'REQUEST-944-APPLICATION-ATTACK-JAVA'
    }
}
