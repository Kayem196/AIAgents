#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . (Join-Path $PSScriptRoot '..' 'Check-StackVersions.ps1')
}

Describe 'Get-DriftLevel' {
    It 'reports <Expected> for <Baseline> -> <Latest>' -ForEach @(
        @{ Baseline = '7.7.1';        Latest = '7.7.1';  Expected = 'none' }
        @{ Baseline = 'v7.7.1';       Latest = '7.7.2';  Expected = 'patch' }
        @{ Baseline = '7.7.1';        Latest = '7.8.0';  Expected = 'minor' }
        @{ Baseline = '7.7.1';        Latest = '8.0.0';  Expected = 'major' }
        @{ Baseline = '0.12.23';      Latest = '0.13.0'; Expected = 'major' }   # 0.x minor is breaking
        @{ Baseline = '0.12.23';      Latest = '0.12.24'; Expected = 'minor' }
        @{ Baseline = '3.14';         Latest = '3.15';   Expected = 'minor' }   # endoflife cycles
        @{ Baseline = '26';           Latest = '27';     Expected = 'major' }
        @{ Baseline = '8.0.0-rc.20';  Latest = '8.0.0';  Expected = 'major' }   # prerelease went GA
        @{ Baseline = 'latest';       Latest = 'stable'; Expected = 'unknown' }
    ) {
        Get-DriftLevel -Baseline $Baseline -Latest $Latest | Should -Be $Expected
    }
}

Describe 'Test-ShouldReport' {
    It 'reports drift at or above the tracked level only' {
        Test-ShouldReport -Level 'patch' -Track 'minor' | Should -BeFalse
        Test-ShouldReport -Level 'minor' -Track 'minor' | Should -BeTrue
        Test-ShouldReport -Level 'major' -Track 'minor' | Should -BeTrue
        Test-ShouldReport -Level 'minor' -Track 'major' | Should -BeFalse
    }
    It 'never reports no change, and always reports an unparseable change' {
        Test-ShouldReport -Level 'none' -Track 'patch' | Should -BeFalse
        Test-ShouldReport -Level 'unknown' -Track 'major' | Should -BeTrue
    }
}

Describe 'Get-EolWarnings' {
    BeforeAll {
        $cycles = @(
            [pscustomobject]@{ Cycle = '7.6'; Eol = [datetime]'2028-11-14'; Latest = '7.6.1' }
            [pscustomobject]@{ Cycle = '7.5'; Eol = [datetime]'2026-11-10'; Latest = '7.5.4' }
            [pscustomobject]@{ Cycle = '7.4'; Eol = [datetime]'2026-09-01'; Latest = '7.4.9' }
        )
        $item = @{ id = 'powershell'; pack = 'powershell'; watch = @('7.6', '7.5', '7.4', '7.3') }
    }
    It 'warns for watched cycles inside the window, including ones already past end of life' {
        $w = Get-EolWarnings -Item $item -Cycles $cycles -Today ([datetime]'2026-10-06') -WindowDays 90
        $w.Cycle | Should -Be @('7.5', '7.4')
        ($w | Where-Object Cycle -EQ '7.5').Days | Should -Be 35
        ($w | Where-Object Cycle -EQ '7.4').Days | Should -BeLessThan 0
    }
    It 'ignores cycles outside the window and cycles the API does not list' {
        $w = Get-EolWarnings -Item $item -Cycles $cycles -Today ([datetime]'2026-10-06') -WindowDays 10
        $w.Cycle | Should -Be @('7.4')
    }
}

Describe 'Invoke-StackVersionCheck' {
    BeforeEach {
        $config = Join-Path $TestDrive 'versions.json'
        @{ items = @(
                @{ id = 'tool-a'; pack = 'python'; source = 'pypi'; ref = 'a'; track = 'minor'; baseline = '1.2.0' }
                @{ id = 'tool-b'; pack = 'python'; source = 'pypi'; ref = 'b'; track = 'major'; baseline = '2.0.0' }
                @{ id = 'tool-c'; pack = 'luau';   source = 'github'; ref = 'x/c'; track = 'minor'; baseline = '1.0.0' }
            ) } | ConvertTo-Json -Depth 5 | Set-Content $config
        Mock Get-LatestPyPI { if ($Package -eq 'a') { '1.3.0' } else { '2.9.0' } }
        Mock Get-LatestGitHub { throw 'rate limited' }
    }

    It 'reports drift past the threshold, skips drift below it, and lists lookup errors without failing' {
        $report = Join-Path $TestDrive 'drift.md'
        Invoke-StackVersionCheck -ConfigPath $config -ReportPath $report -EolWarningDays 90 -Today ([datetime]'2026-10-06')
        $text = Get-Content -Raw $report
        $text | Should -Match '\| tool-a \| python \| 1\.2\.0 \| 1\.3\.0 \| minor \|'
        $text | Should -Not -Match 'tool-b'
        $text | Should -Match '## Lookup errors'
        $text | Should -Match 'tool-c.*rate limited'
    }

    It 'updates baselines only for items whose lookup succeeded' {
        Invoke-StackVersionCheck -ConfigPath $config -EolWarningDays 90 -UpdateBaseline -Today ([datetime]'2026-10-06') 3>$null 6>$null
        $items = (Get-Content -Raw $config | ConvertFrom-Json).items
        ($items | Where-Object id -EQ 'tool-a').baseline | Should -Be '1.3.0'
        ($items | Where-Object id -EQ 'tool-a').baselineDate | Should -Be '2026-10-06'
        ($items | Where-Object id -EQ 'tool-c').baseline | Should -Be '1.0.0'
    }

    It 'says so plainly when nothing needs attention' {
        Mock Get-LatestPyPI { if ($Package -eq 'a') { '1.2.5' } else { '2.0.0' } }
        Mock Get-LatestGitHub { 'v1.0.3' }
        $report = Join-Path $TestDrive 'clean.md'
        Invoke-StackVersionCheck -ConfigPath $config -ReportPath $report -EolWarningDays 90 -Today ([datetime]'2026-10-06')
        Get-Content -Raw $report | Should -Match 'No drift past the tracked thresholds'
    }
}
