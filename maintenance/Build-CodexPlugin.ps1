#Requires -Version 7.2
<#
.SYNOPSIS
    Builds the Codex edition of devpipe from the Claude Code source files.

.DESCRIPTION
    The Claude Code files are the single source of truth: plugins/devpipe/agents/*.md and
    plugins/devpipe/skills/*/SKILL.md. This script generates everything Codex needs from them:

      plugins/devpipe/.codex-plugin/plugin.json   Codex manifest (Codex prefers it over .claude-plugin/)
      plugins/devpipe/codex/agents/*.toml         the 12 agents as Codex custom agents (+ VERSION)
      plugins/devpipe/codex/skills/ship/          the orchestrator, with a Codex translation preamble
      plugins/devpipe/codex/skills/new-agent/     the agent factory, ditto
      plugins/devpipe/codex/skills/install-agents/ copies the agents into ~/.codex/agents/devpipe/
                                                   (Codex plugins can't ship agents directly)

    Model, effort and sandbox mapping comes from maintenance/codex-map.json.
    Never edit the generated files by hand; edit the sources or the map and re-run this script.

.PARAMETER Check
    Write nothing. Exit 1 if the generated files are missing or out of date (used by CI).

.EXAMPLE
    pwsh ./maintenance/Build-CodexPlugin.ps1
    pwsh ./maintenance/Build-CodexPlugin.ps1 -Check
#>
[CmdletBinding()]
param([switch]$Check)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$plugin = Join-Path $root 'plugins' 'devpipe'
$codexDir = Join-Path $plugin 'codex'
$map = Get-Content -Raw (Join-Path $PSScriptRoot 'codex-map.json') | ConvertFrom-Json
$claudeManifest = Get-Content -Raw (Join-Path $plugin '.claude-plugin' 'plugin.json') | ConvertFrom-Json
$version = $claudeManifest.version

function Split-Frontmatter([string]$Text, [string]$Source) {
    $m = [regex]::Match(($Text -replace "`r`n", "`n"), '\A---\n(.*?)\n---\n(.*)\z', 'Singleline')
    if (-not $m.Success) { throw "No YAML frontmatter in $Source" }
    $fm = [ordered]@{}
    foreach ($line in $m.Groups[1].Value -split "`n") {
        if ($line -match '^([A-Za-z][\w-]*):\s*(.*)$') { $fm[$Matches[1]] = $Matches[2].Trim().Trim('"') }
    }
    [pscustomobject]@{ Frontmatter = $fm; Body = $m.Groups[2].Value.TrimEnd() + "`n" }
}

function ConvertTo-TomlBasicString([string]$s) { '"' + ($s -replace '\\', '\\' -replace '"', '\"') + '"' }

function Get-CodexAgentName([string]$ClaudeName) { $map.agentNamePrefix + ($ClaudeName -replace '-', '_') }

$agentFiles = Get-ChildItem (Join-Path $plugin 'agents') -Filter *.md | Sort-Object Name
$agentNames = $agentFiles.BaseName

function Convert-ToCodexText([string]$Text) {
    # Agent references: devpipe:architect -> devpipe_architect (skills keep their plugin:skill form).
    $pattern = 'devpipe:(' + (($agentNames | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(?![\w-])'
    $Text = [regex]::Replace($Text, $pattern, { param($m) Get-CodexAgentName $m.Groups[1].Value })
    # Paths: generated skills live at codex/skills/<name>/SKILL.md, three levels below the plugin root.
    $Text = $Text.Replace('${CLAUDE_PLUGIN_ROOT}/', '../../../').Replace('${CLAUDE_PLUGIN_ROOT}', '../../..')
    $Text = $Text.Replace('${CLAUDE_SKILL_DIR}/SKILL.md', 'this SKILL.md')
    $Text = $Text.Replace('`$ARGUMENTS`', "the user's request (the text they wrote when invoking this skill)")
    $Text.Replace('$ARGUMENTS', "the user's request")
}

$generated = [ordered]@{}   # relative path (from plugin root) -> content

# ---------- Agents ----------
$efforts = @($map.efforts)
foreach ($file in $agentFiles) {
    $src = Split-Frontmatter (Get-Content -Raw $file.FullName) $file.Name
    $fm = $src.Frontmatter
    $modelMap = $map.models.($fm.model)
    if (-not $modelMap) { throw "codex-map.json has no mapping for model '$($fm.model)' ($($file.Name))" }
    $i = [Math]::Min([Math]::Max($efforts.IndexOf($fm.effort) + [int]$modelMap.effortShift, 0), $efforts.Count - 1)
    if ($efforts.IndexOf($fm.effort) -lt 0) { throw "Unknown effort '$($fm.effort)' in $($file.Name)" }
    $tools = @($fm.tools -split ',\s*')
    $readOnly = $file.BaseName -in @($map.readOnlyAgents)
    $hasShell = ($tools -contains 'Bash') -or ($tools -contains 'PowerShell')

    $notes = [System.Collections.Generic.List[string]]::new()
    $notes.Add("These instructions were written for Claude Code. Tool names map to Codex like this: Read, Grep and Glob mean reading and searching files; Write and Edit mean creating and changing files; Bash and PowerShell mean shell commands; WebSearch and WebFetch mean web search. Other devpipe agents are named with the ``$($map.agentNamePrefix)`` prefix (e.g. ``$(Get-CodexAgentName 'code-reviewer')``).")
    if (-not $hasShell) { $notes.Add("In Claude Code this agent has no shell. Use shell commands only to read and search (``rg``, ``cat``, ``ls``, ``git status``, ``git log``); don't build, install, run tests or change anything with them.") }
    if (($tools -notcontains 'Edit') -and ($tools -contains 'Write') -and -not $readOnly) { $notes.Add("Don't modify existing files. Create only the output file(s) these instructions name.") }
    if ($readOnly) {
        $notes.Add("You run in a **read-only sandbox** and can't write files. Wherever these instructions tell you to write your report file, put its complete contents in your final message instead, between a line ``<<<FILE: <path>>>>`` and a line ``<<<END FILE>>>``, before your return block. The orchestrator saves it. If the instructions say to append a section (e.g. a new review round), give only the new section and mark the opening line ``<<<FILE: <path> (append)>>>``.")
        $notes.Add("Never change source code, tests or config, even if the sandbox would let you. Your independence from the author is the point of your role.")
    }
    $appendix = "`n## Running in Codex`n" + (($notes | ForEach-Object { "- $_" }) -join "`n") + "`n"
    $instructions = $src.Body + $appendix
    if ($instructions.Contains("'''")) { throw "$($file.Name) contains ''' which can't go in a TOML literal string" }

    $toml = [System.Text.StringBuilder]::new()
    [void]$toml.AppendLine("# Generated by maintenance/Build-CodexPlugin.ps1 from agents/$($file.Name) (devpipe $version). Do not edit by hand.")
    [void]$toml.AppendLine("name = $(ConvertTo-TomlBasicString (Get-CodexAgentName $file.BaseName))")
    [void]$toml.AppendLine("description = $(ConvertTo-TomlBasicString $fm.description)")
    [void]$toml.AppendLine("model = $(ConvertTo-TomlBasicString $modelMap.model)")
    [void]$toml.AppendLine("model_reasoning_effort = $(ConvertTo-TomlBasicString $efforts[$i])")
    [void]$toml.AppendLine("sandbox_mode = $(ConvertTo-TomlBasicString $(if ($readOnly) { 'read-only' } else { 'workspace-write' }))")
    if ($tools -notcontains 'WebSearch' -and $tools -notcontains 'WebFetch') { [void]$toml.AppendLine('web_search = "disabled"') }
    [void]$toml.AppendLine("developer_instructions = '''")
    [void]$toml.Append($instructions)
    [void]$toml.AppendLine("'''")
    $generated["codex/agents/$(Get-CodexAgentName $file.BaseName).toml"] = $toml.ToString()
}
$generated['codex/agents/VERSION'] = "$version`n"

# ---------- Skills ----------
$codexPreamble = @"
> **Codex edition**, generated from the Claude Code version by ``maintenance/Build-CodexPlugin.ps1``. Follow it with these translations:
>
> | This skill says (Claude Code) | Do this in Codex |
> |---|---|
> | Agent tool / ``subagent_type`` with a ``devpipe_*`` agent | Spawn that custom agent by name (``spawn_agent`` with ``agent_type: "devpipe_<role>"``), give it the self-contained brief, then ``wait_agent`` for its final message. Don't use ``fork_context`` with named agents. |
> | SendMessage to an agent ID (warm agents) | ``send_input`` (or ``followup_task``) to that agent's id. Don't close warm agents mid-milestone; ``close_agent`` them when the milestone ends. |
> | AskUserQuestion | ``request_user_input`` if it's available (Plan mode). Otherwise end your turn with the question and numbered options, and wait for the reply. |
> | Agent models and effort | Already set in each ``devpipe_*`` agent file. Don't override them. |
> | ``/devpipe:<skill>`` commands | ```$devpipe:<skill>`` skill mentions (e.g. ``/devpipe:full`` → ```$devpipe:full``) |
>
> **Before anything else:** check that the devpipe agents are installed and current. ``$($map.agentsInstallDir)/.version`` must match the ``version`` in ``../../../.codex-plugin/plugin.json``. If it's missing or different, follow the ``devpipe:install-agents`` skill (``../install-agents/SKILL.md``), then tell the user to **start a new Codex session** (agents load at session start) and stop.
>
> **Read-only agents** (``$(Get-CodexAgentName 'code-reviewer')``, ``$(Get-CodexAgentName 'security-auditor')``) can't write files. They return their report between ``<<<FILE: <path>>>>`` and ``<<<END FILE>>>`` lines; save it to that path (append if marked ``(append)``) before routing. After each of their runs, check ``git status`` to confirm they changed nothing: Codex's read-only sandbox isn't enforced everywhere (it's reported ignored on Windows).
>
> **Known Codex limits:** use the Codex CLI or IDE extension for devpipe runs. The desktop app's agent tools may not support picking named agents. If a ``devpipe_*`` agent can't be spawned, tell the user rather than doing its work yourself.

"@

$extraNotes = @{
    'new-agent' = "> **Codex note:** agent-smith writes Claude Code agent files (``agents/*.md``), which stay the source of truth. After it finishes, in the devpipe source repo run ``pwsh ./maintenance/Build-CodexPlugin.ps1``, bump the version, push, then ``codex plugin marketplace upgrade`` and run ``devpipe:install-agents``.`n`n"
}

$openAiYaml = "# Generated by maintenance/Build-CodexPlugin.ps1. Run this skill only when the user asks for it.`npolicy:`n  allow_implicit_invocation: false`n"

foreach ($skillDir in Get-ChildItem (Join-Path $plugin 'skills') -Directory | Sort-Object Name) {
    $src = Split-Frontmatter (Get-Content -Raw (Join-Path $skillDir.FullName 'SKILL.md')) "skills/$($skillDir.Name)/SKILL.md"
    $fm = $src.Frontmatter
    $extra = if ($extraNotes.ContainsKey($skillDir.Name)) { $extraNotes[$skillDir.Name] } else { '' }
    $body = Convert-ToCodexText $src.Body
    $content = "---`nname: $($fm.name)`ndescription: $(ConvertTo-TomlBasicString $fm.description)`n---`n<!-- Generated by maintenance/Build-CodexPlugin.ps1 from skills/$($skillDir.Name)/SKILL.md (devpipe $version). Do not edit by hand. -->`n`n" + $codexPreamble + $extra + $body
    $generated["codex/skills/$($skillDir.Name)/SKILL.md"] = $content
    if ($fm.Contains('disable-model-invocation') -and $fm['disable-model-invocation'] -eq 'true') {
        $generated["codex/skills/$($skillDir.Name)/agents/openai.yaml"] = $openAiYaml
    }
}

# The installer skill exists only in the Codex edition.
$installDir = $map.agentsInstallDir
$installWin = $installDir -replace '^~', '$HOME' -replace '/', '\'
$generated['codex/skills/install-agents/SKILL.md'] = @"
---
name: install-agents
description: "Install or update devpipe's specialist agents for Codex by copying them into $installDir/. Run after installing or upgrading the devpipe plugin, or when devpipe:ship says the agents are missing or out of date."
---
<!-- Generated by maintenance/Build-CodexPlugin.ps1 (devpipe $version). Do not edit by hand. -->

# Install devpipe agents for Codex

Codex plugins can't ship custom agents, so devpipe bundles them in this plugin and this skill copies them to where Codex loads agents from.

1. **Source:** the ``devpipe_*.toml`` files and ``VERSION`` in ``../../agents/`` (relative to this SKILL.md).
2. **Copy them** to ``$installDir/``, replacing any older devpipe agents there (they may have been renamed). Writing outside the project folder may need the user's approval; ask for it.
   - macOS / Linux / Git Bash:
     ``mkdir -p $installDir && rm -f $installDir/devpipe_*.toml && cp <source>/devpipe_*.toml $installDir/ && cp <source>/VERSION $installDir/.version``
   - PowerShell:
     ``New-Item -ItemType Directory -Force "$installWin" | Out-Null; Remove-Item "$installWin\devpipe_*.toml" -ErrorAction SilentlyContinue; Copy-Item "<source>\devpipe_*.toml" "$installWin"; Copy-Item "<source>\VERSION" "$installWin\.version"``
3. **Check:** list ``$installDir/`` and confirm there are $($agentFiles.Count) ``devpipe_*.toml`` files and a ``.version`` containing ``$version``.
4. **Tell the user** that the agents load when a session starts, so they need to **start a new Codex session** before running ``devpipe:ship``. If an older copy of devpipe's agents exists elsewhere (e.g. agents imported from Claude Code into ``~/.codex/agents/`` without the ``devpipe_`` prefix), suggest removing them to avoid confusion.
"@
$generated['codex/skills/install-agents/agents/openai.yaml'] = $openAiYaml

# ---------- Codex manifest ----------
$codexManifest = [ordered]@{
    name        = $claudeManifest.name
    version     = $version
    description = $claudeManifest.description
    keywords    = @($claudeManifest.keywords)
    skills      = './codex/skills/'
    interface   = [ordered]@{
        displayName      = $claudeManifest.displayName
        shortDescription = 'Specialist agents for every stage of building software, with approval gates.'
        developerName    = $claudeManifest.author.name
    }
    extensions  = [ordered]@{ 'com.openai' = [ordered]@{ onboardingSkill = './codex/skills/install-agents/SKILL.md' } }
}
$generated['.codex-plugin/plugin.json'] = ($codexManifest | ConvertTo-Json -Depth 6) + "`n"

# ---------- Write or check ----------
$normalise = { param($s) ($s -replace "`r`n", "`n") }
$expectedPaths = @($generated.Keys | ForEach-Object { (Join-Path $plugin $_) -replace '\\', '/' })
$existing = @()
if (Test-Path $codexDir) { $existing = @(Get-ChildItem $codexDir -Recurse -File | ForEach-Object { $_.FullName -replace '\\', '/' }) }

if ($Check) {
    $problems = [System.Collections.Generic.List[string]]::new()
    foreach ($rel in $generated.Keys) {
        $path = Join-Path $plugin $rel
        if (-not (Test-Path $path)) { $problems.Add("missing: $rel"); continue }
        if ((& $normalise (Get-Content -Raw $path)) -ne (& $normalise $generated[$rel])) { $problems.Add("out of date: $rel") }
    }
    foreach ($e in $existing) { if ($e -notin $expectedPaths) { $problems.Add("stale (not generated any more): $($e.Substring($plugin.Length + 1))") } }
    if ($problems.Count) {
        Write-Host "Codex edition is out of date. Run: pwsh ./maintenance/Build-CodexPlugin.ps1"
        $problems | ForEach-Object { Write-Host "  $_" }
        exit 1
    }
    Write-Host "Codex edition is up to date ($($generated.Count) files, devpipe $version)."
    exit 0
}

foreach ($e in $existing) { if ($e -notin $expectedPaths) { Remove-Item $e } }
foreach ($rel in $generated.Keys) {
    $path = Join-Path $plugin $rel
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    [IO.File]::WriteAllText($path, (& $normalise $generated[$rel]), [Text.UTF8Encoding]::new($false))
}
Write-Host "Generated the Codex edition: $($generated.Count) files for devpipe $version."
