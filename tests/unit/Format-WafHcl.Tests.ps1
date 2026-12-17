BeforeAll {
    . "$PSScriptRoot/../../src/ps/Format-WafHcl.ps1"
}

Describe 'Format-WafHcl' {
    It 'escapes control characters in <Name> strings' -TestCases @(
        @{ Name = 'attribute'; Node = @{ Name = 'selector'; Value = "a`nb`rc`td$([char]1)e$([char]0x7f)" }; Expected = 'selector = "a\nb\rc\td\u0001e\u007f"' }
        @{ Name = 'array'; Node = @{ Name = 'uris'; Value = [string[]]@("/x`n}") }; Expected = 'uris = ["/x\n}"]' }
        @{ Name = 'label'; Node = @{ Name = 'block'; Labels = @("l`nx"); Body = @() }; Expected = 'block "l\nx" {' }
    ) {
        Format-WafHcl -Body @($Node) | Should -Match ([regex]::Escape($Expected))
        (Format-WafHcl -Body @($Node)) | Should -Not -Match "[\x00-\x08\x0b-\x1f\x7f]"
    }

    It 'cannot be broken out of with a newline in a string' {
        $hcl = Format-WafHcl -Body @(@{ Name = 'selector'; Value = "x`"`n}`nevil = 1" })
        @($hcl -split "`n").Count | Should -Be 1
    }

    It 'keeps a comment on one line' {
        $hcl = Format-WafHcl -Body @(@{ Comment = "a`nevil = 1`r`tb" })
        $hcl | Should -BeExactly '# a evil = 1  b'
    }
}
