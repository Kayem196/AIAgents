#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# Static contract tests for the devpipe plugin. Free and deterministic, so they run on every push.
# They catch the breakages that make the orchestrator misroute: bad frontmatter, a missing return block,
# a skill naming an agent or pack that doesn't exist, a pack missing a section agents rely on, or a pack
# whose "Last verified" date has gone stale. Behaviour is tested separately by the evals.

BeforeDiscovery {
    $root = Resolve-Path (Join-Path $PSScriptRoot '..' '..')
    $plugin = Join-Path $root 'plugins' 'devpipe'
    $agentCases = Get-ChildItem (Join-Path $plugin 'agents') -Filter *.md | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } }
    $packCases = Get-ChildItem (Join-Path $plugin 'stacks') -Filter *.md | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } }
    $evalCases = Get-ChildItem (Join-Path $plugin 'evals') -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notin @('mocks', 'results') } | ForEach-Object { @{ Name = $_.Name; Path = $_.FullName } }
}

BeforeAll {
    $root = Resolve-Path (Join-Path $PSScriptRoot '..' '..')
    $plugin = Join-Path $root 'plugins' 'devpipe'

    function Get-Frontmatter([string]$Path) {
        $text = Get-Content -Raw $Path
        $m = [regex]::Match($text, '\A---\r?\n(.*?)\r?\n---\r?\n', 'Singleline')
        if (-not $m.Success) { return $null }
        $fm = @{}
        foreach ($line in $m.Groups[1].Value -split '\r?\n') {
            if ($line -match '^([A-Za-z][\w-]*):\s*(.*)$') { $fm[$Matches[1]] = $Matches[2].Trim().Trim('"') }
        }
        $fm
    }
}

Describe 'Agent <Name>' -ForEach $agentCases {
    BeforeAll {
        $fm = Get-Frontmatter $Path
        $body = Get-Content -Raw $Path
    }
    It 'has frontmatter whose name matches the file name' {
        $fm | Should -Not -BeNullOrEmpty
        $fm.name | Should -Be $Name
    }
    It 'has a description that says when to use it' {
        $fm.description.Length | Should -BeGreaterThan 60
        $fm.description | Should -Match '(?i)\buse\b'
    }
    It 'uses an allowed model' {
        $fm.model | Should -BeIn @('opus', 'sonnet', 'haiku', 'fable', 'inherit')
    }
    It 'sets an explicit effort level (unset effort may inherit a slow session default)' {
        $fm.effort | Should -BeIn @('low', 'medium', 'high', 'xhigh', 'max')
    }
    It 'uses an allowed color' {
        if ($fm.color) { $fm.color | Should -BeIn @('red', 'blue', 'green', 'yellow', 'purple', 'orange', 'pink', 'cyan') }
    }
    It 'declares an explicit tool list (least privilege)' {
        $fm.tools | Should -Not -BeNullOrEmpty
    }
    It 'does not use frontmatter fields that plugin agents ignore' {
        $fm.Keys | Should -Not -Contain 'hooks'
        $fm.Keys | Should -Not -Contain 'mcpServers'
        $fm.Keys | Should -Not -Contain 'permissionMode'
    }
    It 'ends with a fixed return block the orchestrator can route on' {
        $body | Should -Match '(?s)## Return.*```\s*\r?\n(STATUS|VERDICT):'
    }
}

Describe 'Read-only reviewers' {
    It '<_> cannot edit files' -ForEach @('code-reviewer', 'security-auditor') {
        (Get-Frontmatter (Join-Path $plugin 'agents' "$_.md")).tools | Should -Not -Match '\bEdit\b'
    }
}

Describe 'Stack pack <Name>' -ForEach $packCases {
    BeforeAll { $text = Get-Content -Raw $Path }
    It 'has every section the agents rely on' {
        foreach ($h in 'Detect', 'Project layout', 'Tooling', 'Conventions', 'Testing', 'Security', 'Release', 'Common pitfalls', 'References') {
            $text | Should -Match "(?m)^## $h" -Because "agents read the '$h' section"
        }
    }
    It 'records when it was last verified, within the last 200 days' {
        $m = [regex]::Match($text, 'Last verified (\d{4}-\d{2}(?:-\d{2})?)')
        $m.Success | Should -BeTrue
        $date = [datetime]::ParseExact(($m.Groups[1].Value + '-01').Substring(0, 10), 'yyyy-MM-dd', $null)
        ((Get-Date) - $date).TotalDays | Should -BeLessThan 200 -Because 'a stale pack teaches outdated practice; run the quarterly review'
    }
    It 'stays under the size budget (every agent reads it in full)' {
        (Get-Content $Path).Count | Should -BeLessOrEqual 260
    }
}

Describe 'Orchestrator (ship skill)' {
    BeforeAll {
        $ship = Get-Content -Raw (Join-Path $plugin 'skills' 'ship' 'SKILL.md')
        $agents = (Get-ChildItem (Join-Path $plugin 'agents') -Filter *.md).BaseName
        $packs = (Get-ChildItem (Join-Path $plugin 'stacks') -Filter *.md).BaseName
    }
    It 'only dispatches agents that exist' {
        $referenced = [regex]::Matches($ship, 'devpipe:([a-z][a-z-]+)') | ForEach-Object { $_.Groups[1].Value } |
            Where-Object { $_ -notin @('ship', 'new-agent', '<agent>') } | Sort-Object -Unique
        $referenced | Should -Not -BeNullOrEmpty
        foreach ($a in $referenced) { $agents | Should -Contain $a }
    }
    It 'lists exactly the stack packs that exist' {
        $line = ($ship -split '\r?\n' | Where-Object { $_ -match 'Packs:' } | Select-Object -First 1)
        $listed = [regex]::Matches($line, '`([a-z-]+)`') | ForEach-Object { $_.Groups[1].Value }
        ($listed | Sort-Object) | Should -Be ($packs | Sort-Object)
    }
    It 'stays small enough to survive context compaction (~5k tokens re-attached)' {
        (Get-Content -Raw (Join-Path $plugin 'skills' 'ship' 'SKILL.md')).Length | Should -BeLessThan 19000
    }
}

Describe 'Eval case <Name>' -ForEach $evalCases {
    # Mirrors the documented `claude plugin eval` case format, so a malformed case fails here for free
    # instead of failing a paid eval run. Format reference: https://code.claude.com/docs/en/plugin-evals
    BeforeAll {
        $promptPath = Join-Path $Path 'prompt.md'
        $fm = Get-Frontmatter $promptPath
        $graders = Get-ChildItem (Join-Path $Path 'graders') -Filter *.md -ErrorAction SilentlyContinue
        $caseYaml = Join-Path $Path 'case.yaml'
    }
    It 'has a prompt.md with only documented frontmatter keys' {
        $fm | Should -Not -BeNullOrEmpty
        $allowed = 'schema_version', 'name', 'description', 'tags', 'plugins', 'runs', 'expected_outcome', 'model',
            'max_turns', 'timeout_seconds', 'allowed_tools', 'append_system_prompt', 'env'
        foreach ($k in $fm.Keys) { $k | Should -BeIn $allowed -Because 'an unknown key fails the case at load time' }
    }
    It 'keeps runs, max_turns and timeout within the documented limits' {
        if ($fm.runs) { [int]$fm.runs | Should -BeIn (1..50) }
        if ($fm.max_turns) { [int]$fm.max_turns | Should -BeIn (1..200) }
        if ($fm.timeout_seconds) { [int]$fm.timeout_seconds | Should -BeIn (1..3600) }
    }
    It 'points at the plugin under test' {
        $fm.plugins | Should -Match '\.\./\.\.'
        Test-Path (Join-Path $Path '..' '..' '.claude-plugin' 'plugin.json') | Should -BeTrue
    }
    It 'has at least one grader, each with a valid type and its required options' {
        $graders | Should -Not -BeNullOrEmpty
        $required = @{ regex = @('pattern'); tool_used = @('tool'); tool_order = @('before', 'after'); file_exists = @('path'); llm = @(); baseline = @('baseline_file') }
        foreach ($g in $graders) {
            $gfm = Get-Frontmatter $g.FullName
            $gfm.type | Should -BeIn $required.Keys -Because "$($g.Name) needs a known type"
            foreach ($opt in $required[$gfm.type]) { $gfm.Keys | Should -Contain $opt -Because "$($g.Name) ($($gfm.type)) needs '$opt'" }
            if ($gfm.type -eq 'llm') {
                $rubric = (Get-Content -Raw $g.FullName) -replace '(?s)\A---.*?---\s*', ''
                $rubric | Should -Match 'PASS' -Because 'an llm rubric needs explicit PASS/FAIL conditions'
                $rubric | Should -Match 'FAIL'
            }
        }
    }
    It 'has a valid case.yaml whose scaffold script exists, if it has one' {
        if (-not (Test-Path $caseYaml)) { return }
        $y = Get-Content -Raw $caseYaml
        $y | Should -Match '(?m)^schema_version:\s*"1\.1"'
        $y | Should -Match "(?m)^name:\s*$([regex]::Escape($Name))\s*$"
        $m = [regex]::Match($y, '(?m)^\s+scaffold_script:\s*(\S+)')
        if ($m.Success) { Test-Path (Join-Path $Path $m.Groups[1].Value) | Should -BeTrue }
    }
}

Describe 'Codex edition' {
    It 'is regenerated from the current Claude sources (run maintenance/Build-CodexPlugin.ps1)' {
        $script = Join-Path $root 'maintenance' 'Build-CodexPlugin.ps1'
        $out = & pwsh -NoProfile -File $script -Check 2>&1
        $LASTEXITCODE | Should -Be 0 -Because ($out -join "`n")
    }
    It 'has one Codex agent per Claude agent, each with the required keys' {
        $claude = (Get-ChildItem (Join-Path $plugin 'agents') -Filter *.md).Count
        $tomls = Get-ChildItem (Join-Path $plugin 'codex' 'agents') -Filter *.toml
        $tomls.Count | Should -Be $claude
        foreach ($t in $tomls) {
            $text = Get-Content -Raw $t.FullName
            foreach ($key in 'name', 'description', 'developer_instructions', 'model', 'model_reasoning_effort', 'sandbox_mode') {
                $text | Should -Match "(?m)^$key = " -Because "$($t.Name) needs '$key'"
            }
        }
    }
}

Describe 'Release hygiene' {
    It 'plugin.json has a SemVer version that CHANGELOG.md documents' {
        $version = (Get-Content -Raw (Join-Path $plugin '.claude-plugin' 'plugin.json') | ConvertFrom-Json).version
        $version | Should -Match '^\d+\.\d+\.\d+$'
        Get-Content -Raw (Join-Path $root 'CHANGELOG.md') | Should -Match ([regex]::Escape("## [$version]"))
    }
}

Describe 'versions.json' {
    BeforeAll {
        $items = (Get-Content -Raw (Join-Path $root 'maintenance' 'versions.json') | ConvertFrom-Json).items
        $packs = (Get-ChildItem (Join-Path $plugin 'stacks') -Filter *.md).BaseName
    }
    It 'has unique ids' {
        ($items.id | Sort-Object -Unique).Count | Should -Be $items.Count
    }
    It 'uses known sources, track levels and packs' {
        foreach ($i in $items) {
            $i.source | Should -BeIn @('github', 'npm', 'pypi', 'psgallery', 'eol')
            $i.track | Should -BeIn @('patch', 'minor', 'major')
            $i.pack | Should -BeIn $packs
        }
    }
    It 'has a baseline for every item' {
        foreach ($i in $items) { $i.PSObject.Properties['baseline'] | Should -Not -BeNullOrEmpty -Because "$($i.id) needs a baseline; run Check-StackVersions.ps1 -UpdateBaseline" }
    }
}
