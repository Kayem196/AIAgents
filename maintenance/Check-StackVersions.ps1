#Requires -Version 7.2
<#
.SYNOPSIS
    Reports where the tools and runtimes in the devpipe stack packs have moved on since the packs were verified.

.DESCRIPTION
    Reads versions.json, looks up the latest release of each item (GitHub releases, npm, PyPI,
    PowerShell Gallery, endoflife.date) and compares it with the recorded baseline. Anything that moved
    past the item's 'track' threshold is listed in a Markdown report, along with end-of-life warnings
    for watched release cycles. A failed lookup is reported, not fatal, so one flaky registry doesn't
    hide the rest.

    This is deliberately deterministic (no AI): it can't invent an update. Guidance changes that
    aren't version bumps are caught by the quarterly review workflow instead.

.PARAMETER UpdateBaseline
    Record the latest versions as the new baseline. Run this after updating the packs, in the same PR.

.EXAMPLE
    ./maintenance/Check-StackVersions.ps1
    ./maintenance/Check-StackVersions.ps1 -ReportPath drift.md
    ./maintenance/Check-StackVersions.ps1 -UpdateBaseline
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'versions.json'),
    [string]$ReportPath,
    [ValidateRange(1, 730)]
    [int]$EolWarningDays = 90,
    [switch]$UpdateBaseline
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Rank = @{ none = 0; patch = 1; minor = 2; major = 3 }

function ConvertTo-VersionParts {
    param([string]$Version)
    $m = [regex]::Match([string]$Version, '(\d+)(?:\.(\d+))?(?:\.(\d+))?')
    if (-not $m.Success) { return $null }
    [pscustomobject]@{
        Major = [int]$m.Groups[1].Value
        Minor = if ($m.Groups[2].Success) { [int]$m.Groups[2].Value } else { 0 }
        Patch = if ($m.Groups[3].Success) { [int]$m.Groups[3].Value } else { 0 }
    }
}

function Get-DriftLevel {
    <# Returns none | patch | minor | major | unknown. In 0.x, a minor bump is breaking by SemVer convention, so it counts as major. #>
    param([string]$Baseline, [string]$Latest)
    $b = ConvertTo-VersionParts $Baseline
    $l = ConvertTo-VersionParts $Latest
    if (-not $b -or -not $l) { return $(if ($Baseline -eq $Latest) { 'none' } else { 'unknown' }) }
    if ($b.Major -ne $l.Major) { return 'major' }
    if ($b.Minor -ne $l.Minor) { return $(if ($b.Major -eq 0) { 'major' } else { 'minor' }) }
    if ($b.Patch -ne $l.Patch) { return $(if ($b.Major -eq 0) { 'minor' } else { 'patch' }) }
    # Same numbers, but a prerelease (8.0.0-rc.20) became stable (8.0.0): the GA is the news.
    if ($Baseline -match '\d-[0-9A-Za-z]' -and $Latest -notmatch '\d-[0-9A-Za-z]') { return 'major' }
    'none'
}

function Test-ShouldReport {
    param([string]$Level, [string]$Track)
    if ($Level -eq 'none') { return $false }
    if ($Level -eq 'unknown') { return $true }
    $script:Rank[$Level] -ge $script:Rank[$Track]
}

function Get-LatestGitHub {
    param([string]$Repo)
    $headers = @{ Accept = 'application/vnd.github+json'; 'User-Agent' = 'devpipe-version-check' }
    if ($env:GITHUB_TOKEN) { $headers.Authorization = "Bearer $env:GITHUB_TOKEN" }
    try {
        (Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers).tag_name
    }
    catch {
        # Some projects tag without publishing GitHub releases.
        if ($_.Exception.Response.StatusCode.value__ -ne 404) { throw }
        $tags = Invoke-RestMethod "https://api.github.com/repos/$Repo/tags?per_page=1" -Headers $headers
        if (-not $tags) { throw "No releases or tags found for $Repo" }
        $tags[0].name
    }
}

function Get-LatestNpm {
    param([string]$Package)
    (Invoke-RestMethod "https://registry.npmjs.org/$Package/latest").version
}

function Get-LatestPyPI {
    param([string]$Package)
    (Invoke-RestMethod "https://pypi.org/pypi/$Package/json").info.version
}

function Get-LatestPSGallery {
    param([string]$Module)
    if (Get-Command Find-PSResource -ErrorAction SilentlyContinue) {
        $r = Find-PSResource -Name $Module -Repository PSGallery -ErrorAction Stop
    }
    else {
        $r = Find-Module -Name $Module -Repository PSGallery -ErrorAction Stop
    }
    ($r | Sort-Object { [version]($_.Version.ToString() -replace '-.*$') } -Descending | Select-Object -First 1).Version.ToString()
}

function Get-EolCycles {
    <# Release cycles for a product from endoflife.date, newest first: Cycle, Eol ([datetime] or $null), Latest. #>
    param([string]$Product)
    # API fields vary by product and API version, so read them defensively.
    function Get-Field($Object, [string]$Name) { if ($Object.PSObject.Properties[$Name]) { $Object.$Name } else { $null } }
    function ConvertTo-EolDate($Value) { if ($Value -is [datetime]) { $Value } elseif ($Value -is [string] -and $Value) { [datetime]$Value } else { $null } }

    try {
        $releases = (Invoke-RestMethod "https://endoflife.date/api/v1/products/$Product").result.releases
        $cycles = foreach ($r in $releases) {
            $latest = Get-Field $r 'latest'
            [pscustomobject]@{
                Cycle  = [string](Get-Field $r 'name')
                Eol    = ConvertTo-EolDate (Get-Field $r 'eolFrom')
                Latest = if ($latest) { [string](Get-Field $latest 'name') } else { $null }
            }
        }
    }
    catch {
        # Fall back to the legacy API shape.
        $releases = Invoke-RestMethod "https://endoflife.date/api/$Product.json"
        $cycles = foreach ($r in $releases) {
            [pscustomobject]@{
                Cycle  = [string](Get-Field $r 'cycle')
                Eol    = ConvertTo-EolDate (Get-Field $r 'eol')
                Latest = [string](Get-Field $r 'latest')
            }
        }
    }
    $cycles | Where-Object { ConvertTo-VersionParts $_.Cycle } |
        Sort-Object { $p = ConvertTo-VersionParts $_.Cycle; '{0:D6}{1:D6}' -f $p.Major, $p.Minor } -Descending
}

function Get-EolWarnings {
    param($Item, $Cycles, [datetime]$Today, [int]$WindowDays)
    $watch = if ($Item.Contains('watch')) { $Item.watch } else { @() }
    foreach ($w in $watch) {
        $c = $Cycles | Where-Object Cycle -EQ $w | Select-Object -First 1
        if (-not $c -or -not $c.Eol) { continue }
        $days = [int][math]::Floor(($c.Eol.Date - $Today.Date).TotalDays)
        if ($days -le $WindowDays) {
            [pscustomobject]@{
                Id   = $Item.id; Pack = $Item.pack; Cycle = $w; Eol = $c.Eol.ToString('yyyy-MM-dd'); Days = $days
            }
        }
    }
}

function Get-LatestVersion {
    param($Item)
    switch ($Item.source) {
        'github'    { Get-LatestGitHub $Item.ref }
        'npm'       { Get-LatestNpm $Item.ref }
        'pypi'      { Get-LatestPyPI $Item.ref }
        'psgallery' { Get-LatestPSGallery $Item.ref }
        'eol'       { (Get-EolCycles $Item.ref | Select-Object -First 1).Cycle }
        default     { throw "Unknown source '$($Item.source)'" }
    }
}

function Format-DriftReport {
    param($Drift, $Warnings, $Errors, [datetime]$Today)
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("# Stack pack version check: $($Today.ToString('yyyy-MM-dd'))")
    [void]$sb.AppendLine()
    if (-not $Drift -and -not $Warnings -and -not $Errors) {
        [void]$sb.AppendLine('No drift past the tracked thresholds, and no watched release cycle is near end of life.')
        return $sb.ToString()
    }
    [void]$sb.AppendLine('Automated, deterministic check (no AI). For each item below: read the release notes, decide whether the pack''s guidance changes, update the pack and its `## References` "Last verified" date, then re-baseline in the same PR with `./maintenance/Check-StackVersions.ps1 -UpdateBaseline`.')
    if ($Drift) {
        [void]$sb.AppendLine()
        [void]$sb.AppendLine('## Version drift')
        [void]$sb.AppendLine('| Item | Pack | Baseline | Latest | Change |')
        [void]$sb.AppendLine('|---|---|---|---|---|')
        foreach ($d in $Drift) { [void]$sb.AppendLine("| $($d.Id) | $($d.Pack) | $($d.Baseline) | $($d.Latest) | $($d.Level) |") }
    }
    if ($Warnings) {
        [void]$sb.AppendLine()
        [void]$sb.AppendLine('## End-of-life warnings')
        foreach ($w in $Warnings) {
            $when = if ($w.Days -lt 0) { "reached end of life on $($w.Eol)" } else { "ends support on $($w.Eol) (in $($w.Days) days)" }
            [void]$sb.AppendLine("- **$($w.Id) $($w.Cycle)** $when. Check the $($w.Pack) pack's guidance on which version to target.")
        }
    }
    if ($Errors) {
        [void]$sb.AppendLine()
        [void]$sb.AppendLine('## Lookup errors')
        [void]$sb.AppendLine('These items could not be checked this run. A persistent error usually means a package was renamed, moved or archived, which is worth a look in itself.')
        foreach ($e in $Errors) { [void]$sb.AppendLine("- **$($e.Id)** ($($e.Source) ``$($e.Ref)``): $($e.Message)") }
    }
    $sb.ToString()
}

function Invoke-StackVersionCheck {
    param([string]$ConfigPath, [string]$ReportPath, [int]$EolWarningDays, [switch]$UpdateBaseline, [datetime]$Today = (Get-Date))

    $config = Get-Content -Raw $ConfigPath | ConvertFrom-Json -AsHashtable
    $drift = [System.Collections.Generic.List[object]]::new()
    $warnings = [System.Collections.Generic.List[object]]::new()
    $errors = [System.Collections.Generic.List[object]]::new()

    foreach ($item in $config.items) {
        try {
            $latest = [string](Get-LatestVersion $item)
            if (-not $latest) { throw 'Lookup returned no version' }
            if ($item.source -eq 'eol') {
                foreach ($w in (Get-EolWarnings -Item $item -Cycles (Get-EolCycles $item.ref) -Today $Today -WindowDays $EolWarningDays)) { $warnings.Add($w) }
            }
        }
        catch {
            $errors.Add([pscustomobject]@{ Id = $item.id; Source = $item.source; Ref = $item.ref; Message = $_.Exception.Message })
            continue
        }

        if ($UpdateBaseline) {
            $item.baseline = $latest
            $item.baselineDate = $Today.ToString('yyyy-MM-dd')
            continue
        }

        $baseline = if ($item.Contains('baseline')) { [string]$item.baseline } else { '' }
        $level = if ($baseline) { Get-DriftLevel -Baseline $baseline -Latest $latest } else { 'unknown' }
        if (Test-ShouldReport -Level $level -Track $item.track) {
            $drift.Add([pscustomobject]@{
                Id = $item.id; Pack = $item.pack; Baseline = $(if ($baseline) { $baseline } else { '(none)' }); Latest = $latest; Level = $level
            })
        }
    }

    if ($UpdateBaseline) {
        $config | ConvertTo-Json -Depth 6 | Set-Content -Path $ConfigPath -Encoding utf8NoBOM
        Write-Host "Baseline updated for $($config.items.Count - $errors.Count) item(s)."
        if ($errors) {
            Write-Warning "$($errors.Count) item(s) kept their old baseline because the lookup failed:"
            $errors | ForEach-Object { Write-Warning "  $($_.Id): $($_.Message)" }
        }
        return
    }

    $report = Format-DriftReport -Drift $drift -Warnings $warnings -Errors $errors -Today $Today
    if ($ReportPath) { Set-Content -Path $ReportPath -Value $report -Encoding utf8NoBOM } else { Write-Output $report }

    # Let a GitHub Actions workflow decide whether to open an issue.
    if ($env:GITHUB_OUTPUT) {
        $needsAttention = ($drift.Count + $warnings.Count + $errors.Count) -gt 0
        "attention=$($needsAttention.ToString().ToLower())" | Add-Content -Path $env:GITHUB_OUTPUT
    }
}

# Run unless dot-sourced (the Pester tests dot-source this file to reach the functions).
if ($MyInvocation.InvocationName -ne '.') {
    Invoke-StackVersionCheck -ConfigPath $ConfigPath -ReportPath $ReportPath -EolWarningDays $EolWarningDays -UpdateBaseline:$UpdateBaseline
}
