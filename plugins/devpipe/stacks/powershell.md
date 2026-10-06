# Stack pack: PowerShell

## Detect
`*.ps1`, `*.psm1`, `*.psd1`, `*.Tests.ps1`, `PSScriptAnalyzerSettings.psd1`, `*.cmd` launchers next to `.ps1` files.
If the code calls Microsoft Graph, Entra or Exchange Online, also apply the `microsoft-graph` pack.

## Project layout
Pick the structure based on what the tool is. Don't scaffold a module for a one-off script.

| Archetype | Shape | Minimum bar |
|---|---|---|
| **One-off admin script** (run once or occasionally by its author) | One `.ps1` with a `param()` block and comment-based help | `-WhatIf` on anything that changes state; output a CSV/object list of what it did |
| **Recurring operator tool** (on/offboarding, audits) or **scheduled unattended job** | Module + worker script + launcher (below) | Plan/Execute split, Pester tests for the Plan logic, structured log, non-zero exit code on failure |
| **Distributed tool** (other people or other machines run it) | Same as above + manifest version, vendored dependencies, README | Signed if targets enforce signing; works without admin rights or a pre-installed module set |

```
src/<Module>/
  <Module>.psd1        manifest: ModuleVersion, PowerShellVersion, CompatiblePSEditions, RequiredModules (pinned), FunctionsToExport (explicit list, never '*')
  <Module>.psm1        dot-sources Public/ and Private/, then Export-ModuleMember
  Public/              one exported function per file
  Private/             helpers
tests/                 *.Tests.ps1 mirroring src/
config/                *.psd1 settings (tenant IDs, paths, thresholds), no secrets
Modules/               (distributed tools only) dependencies saved with Save-PSResource
<Tool>.ps1             worker / entry point
<Tool>.cmd             double-clickable launcher
```

**Launcher convention (owner default for user-facing tools).** Ship a `.ps1` worker plus a `.cmd` that opens a real console window. That window also gives interactive sign-in (WAM) the window handle it needs. Prefer `pwsh` and fall back to Windows PowerShell only if the tool supports 5.1:
```bat
@echo off
where pwsh >nul 2>&1 && (pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tool.ps1" %*) || (powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tool.ps1" %*)
pause
```
`-ExecutionPolicy Bypass` only affects that process. It does **not** override an execution policy set by Group Policy, and it does nothing against App Control/WDAC (see Security). For scheduled tasks, call `pwsh.exe` by its full path and don't use the `.cmd` (no `pause`).

## Tooling
- **PowerShell 7.6 LTS** is the default target (GA 2026-03-18, built on .NET 10, supported to 2028-11-14). **7.4 LTS and 7.5 both reach end of support on 2026-11-10**, so move anything still on them now. Don't use 7.7 previews in production.
- **Windows PowerShell 5.1** is still supported as a component of Windows, but it gets no new features. Target it only when you have a concrete reason: the target machines can't get PowerShell 7, or a required module only works in Desktop edition. Record the reason in an ADR. When targeting both versions, set `CompatiblePSEditions = 'Desktop','Core'`, enable PSScriptAnalyzer's `PSUseCompatibleSyntax`/`PSUseCompatibleCommands` rules, and run tests in both.
- Check the module's runtime floor: ExchangeOnlineManagement **3.10+ requires PowerShell 7.6** when run on PS 7 (5.1 is unaffected).
- **PSResourceGet** (`Microsoft.PowerShell.PSResourceGet`, ships with PS 7.4+; 1.2.0 current) replaces PowerShellGet v2 and PackageManagement for `Install-PSResource`, `Save-PSResource` and `Publish-PSResource`. Don't uninstall PowerShellGet v2 on Windows, because EXO V3 REST connections still depend on it.
- **PSScriptAnalyzer 1.25**: `Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1`. Fail CI on Error and Warning.
- **Pester 6** (GA July 2026, 6.2 current; supports 5.1 and 7.4+) for tests, configured through `New-PesterConfiguration` (see Testing). If you're upgrading a v5 suite, read the v5→v6 migration guide: mock calls no longer fall through, an empty `-ForEach` throws, `Assert-MockCalled` is removed, and so are the legacy `Invoke-Pester` parameters.
- **SecretManagement 1.1.2 / SecretStore 1.0.6** are feature-complete, and their repositories are archived (security fixes only). They're fine as a local developer convenience. Don't base a new unattended design on SecretStore; use the identity options in Security instead.

## Conventions
- Approved verbs (`Get-Verb`), `[CmdletBinding()]` everywhere, typed parameters with validation (`[ValidateSet()]`, `[ValidatePattern()]`, `[ValidateScript()]`), comment-based help on public functions.
- **State changes:** declare `SupportsShouldProcess` (with `ConfirmImpact='High'` for destructive operations) and wrap **each** mutation in your own `if ($PSCmdlet.ShouldProcess($target, $action))`. `$WhatIfPreference` doesn't reliably propagate across script-module boundaries or into third-party cmdlets, so never rely on a downstream cmdlet to honour `-WhatIf`.
- **Plan / Execute**, scaled to risk:
  - A one-off script that touches a few objects: `-WhatIf` is enough.
  - Anything that touches many objects, runs on a schedule, or is run by someone else: `Get-<X>Plan` only reads and returns plan items (`[pscustomobject]`: target, action, current value, desired value, reason). It can be exported to CSV/JSON for review. `Invoke-<X>Plan` re-checks each item's current state before writing (the plan may be stale), skips items already in the desired state (idempotent re-run), and isolates each item in its own `try/catch`. It returns a result object per item.
  - Add a **blast-radius guard** to unattended jobs: abort if the plan would change more than N objects or more than X% of the population, unless an override is passed. This guard catches the classic sync bug where an empty source deletes everything.
- `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'Stop'` at the top of entry scripts. Inside per-item loops, catch, record and continue. At the end, `exit 1` if any item failed, because Task Scheduler and CI only see the exit code.
- Return objects; format only at the edge. No aliases in committed code. Splat long parameter lists. Use `$PSScriptRoot` for paths (scheduled tasks start in `System32`).
- **Configuration** goes in a `.psd1` read with `Import-PowerShellDataFile` (data only, no code execution), or in JSON. Never dot-source config.
- **Dependencies:** pin exact versions in `RequiredModules` or `#Requires -Modules @{ModuleName='X'; RequiredVersion='1.2.3'}`, and import with `-RequiredVersion`. For scheduled jobs and distributed tools, `Save-PSResource` dependencies into `Modules/` and prepend that folder to `$env:PSModulePath` in the entry script. The tool then never depends on what happens to be installed on the machine.
- **Logging:** use `Write-Verbose`/`Write-Information` for humans. Unattended jobs also write a structured log (JSON lines: timestamp UTC, run ID, target, action, result, error) to a known folder with retention. `Start-Transcript` is a backup only.
- **Encoding:** save scripts as UTF-8. If 5.1 must run a script that contains non-ASCII characters, save it **with a BOM** (5.1 reads BOM-less files as the ANSI code page).

## Testing
- Run with a configuration object:
  ```powershell
  $c = New-PesterConfiguration
  $c.Run.Path = 'tests'; $c.Run.Exit = $true
  $c.Output.Verbosity = 'Detailed'
  $c.TestResult.Enabled = $true; $c.TestResult.OutputFormat = 'JUnitXml'   # CI only
  Invoke-Pester -Configuration $c
  ```
- **Mock every external command** (Graph, EXO, AD, REST, file system outside `TestDrive:`). Tests never touch a real tenant or server.
  - When the call is made from inside your module, mock it with `Mock -ModuleName <YourModule>`.
  - A command must exist before it can be mocked. In CI without Graph/EXO installed, define empty stub functions in `BeforeAll`, then `Mock` them.
  - Pester 6 fails calls that don't match a mock's `-ParameterFilter`, so add a default mock or write filters deliberately.
- Put most effort into **Plan logic** as pure functions fed with fixture objects shaped like real API output (captured once, PII scrubbed). That gives the most value per test.
- Execute tests: `Should -Invoke <WriteCmd> -Times 0` under `-WhatIf`. A second run against the post-change state makes zero writes (idempotency). One failing item doesn't stop the others. The blast-radius guard trips.
- Proportionality: a one-off script needs no Pester suite. Validate it with `-WhatIf` against the real target. Recurring tools and scheduled jobs need the tests above.
- For dual-target tools, run the suite under both `powershell.exe` and `pwsh`.

## Security
- **No secrets in code, config, the repo or transcripts.** Preference order for unattended credentials:
  1. Managed identity (Azure Automation, Functions or a VM)
  2. Workload identity federation (CI)
  3. A certificate with a non-exportable private key in the run-as account's store (on-premises scheduled task), or one in Key Vault
  4. A secret: last resort

  Details are in the `microsoft-graph` pack.
- Run scheduled tasks as a dedicated low-privilege account (a gMSA where AD exists), not as an admin's user account. Only elevate for machine-level changes.
- **Injection:** never `Invoke-Expression` input. Call native commands with an argument array, not a built string. Escape values interpolated into filters: OData `$filter` doubles single quotes (`'` → `''`); LDAP filters escape `* ( ) \ NUL`. Prefer `-Identity` or IDs over filters. Validate CSV input (`[mailaddress]`/UPN pattern, `[guid]::TryParse`).
- Don't log tokens or secrets. `Start-Transcript` records everything written to the host. `ConvertFrom-SecureString` without a key is DPAPI-bound to that user and machine, which is fine for local caching but useless across machines.
- **Execution policy is not a security boundary.** Code signing matters when the targets enforce `AllSigned` or App Control, or when you distribute to machines you don't manage:
  - Sign at release time (any edit invalidates the signature).
  - SHA256 is the default in 7.3+; pass `-HashAlgorithm SHA256` on 5.1.
  - Always use `-TimestampServer` (an `http://` URL; HTTPS silently produces no timestamp), so signatures outlive the certificate.
  - Certificate source: internal ADCS for internal tools, Azure Artifact Signing (formerly Trusted Signing) for public trust.
- **App Control for Business (WDAC) / AppLocker:** on locked-down machines, scripts the policy doesn't allow run in **ConstrainedLanguage** mode. That blocks `Add-Type`, inline C#, COM and most arbitrary .NET, and `-ExecutionPolicy Bypass` doesn't change it. If the targets are locked down:
  - Get the scripts signed and allowed by the policy, or avoid those constructs.
  - Check `$ExecutionContext.SessionState.LanguageMode` at startup and fail with a clear message.
  - PowerShell 7.4+ logs would-be violations when the policy is in audit mode.

  Microsoft recommends App Control over AppLocker, which now gets security fixes only.

## Release
- **One-off script:** commit it with a note of when and where it ran, plus its output. Nothing else.
- **Internal tool:**
  1. Bump `ModuleVersion` and update the CHANGELOG.
  2. PSScriptAnalyzer clean, Pester green.
  3. Sign if required.
  4. Zip the scripts, vendored `Modules/`, `.cmd` and README, or `Publish-PSResource` to an internal feed.
- **Scheduled job:** also update the runbook: run-as account, schedule, log location, how to re-run safely, credential expiry date and who gets alerted.
- **Public module:** `Publish-PSResource` to the PowerShell Gallery from CI, with the API key held in the CI secret store and scoped to that package.

## Common pitfalls
- **Several installed versions of one module:** PowerShell loads the highest version by default. But whatever loads **first** in a session wins: an unpinned import, a profile, or another module's `RequiredModules` pin. Submodules of a different version then fail with assembly errors that look like auth failures. Run `Get-Module X -ListAvailable | Select Name,Version,Path` to find duplicates, remove stray copies, and import every needed module with `-RequiredVersion` before first use.
- **OneDrive Known Folder Move** redirects `Documents`, so CurrentUser-scope modules land in OneDrive and drift between machines. Install shared dependencies with AllUsers scope, or vendor them.
- **Two modules bundling different versions of the same .NET assembly** (e.g. MSAL in Graph and EXO) in one session: the first one loaded wins. Control load order (in 5.1: connect EXO **before** Graph), or run the workloads in separate processes.
- Modules export **functions** that silently replace your same-named functions on import or connect (Graph cmdlets, and EXO's proxy functions created at `Connect-ExchangeOnline`). Implement dry runs as an explicit branch or with Pester mocks, never by shadowing functions.
- **5.1 vs 7:**
  - In 5.1, `Out-File` and `>` write UTF-16LE.
  - `ForEach-Object -Parallel`, ternary, `??` and `?.` are 7-only.
  - The two versions use separate module folders (`Documents\WindowsPowerShell\Modules` vs `Documents\PowerShell\Modules`), so install modules in each.
- A single pipeline result is a scalar. Wrap it as `@(...)` before using `.Count` or indexing.
- Put `$null` on the left: `$null -eq $x`.
- `Write-Host` writes to the Information stream (6) since 5.0, so it can be captured with `6>&1`. Still, use `Write-Information`/`Write-Verbose` for messages and `Write-Output` for data.
- An elevated shell may not see per-user environment variables set after login. Use Machine scope for values that elevated or scheduled runs need.
- A scheduled task set to "Run whether user is logged on or not" has no desktop, so interactive or WAM sign-in can't work there. Unattended jobs must use app-only auth.

## References
Last verified 2026-10-06. Re-check versions and dates when they matter.
- PowerShell support lifecycle: https://learn.microsoft.com/powershell/scripting/install/powershell-support-lifecycle
- PowerShell 7.6 LTS announcement: https://devblogs.microsoft.com/powershell/announcing-powershell-7-6/
- about_PSModulePath (search order, version selection, OneDrive): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_psmodulepath
- PSResourceGet / PowerShellGet overview: https://learn.microsoft.com/powershell/gallery/overview
- Pester v5→v6 migration: https://pester.dev/docs/v6/migrations/v5-to-v6 · Gallery: https://www.powershellgallery.com/packages/Pester
- PSScriptAnalyzer: https://www.powershellgallery.com/packages/PSScriptAnalyzer
- SecretManagement status: https://learn.microsoft.com/powershell/utility-modules/secretmanagement/overview
- Set-AuthenticodeSignature (7.6): https://learn.microsoft.com/powershell/module/microsoft.powershell.security/set-authenticodesignature
- Azure Artifact Signing: https://azure.microsoft.com/products/artifact-signing
- App Control and PowerShell: https://learn.microsoft.com/powershell/scripting/security/app-control/application-control
- EXO module requirements and release notes: https://learn.microsoft.com/powershell/exchange/exchange-online-powershell-v2
- PowerShell 2.0 removal from Windows (KB5065506): https://support.microsoft.com/help/5065506
