# Audit: microsoft area (PowerShell + Microsoft Graph)

Auditor scope: `stacks/powershell.md` (rewritten), `stacks/microsoft-graph.md` (new). Verified 2026-10-06 against primary sources (URLs inline and in each pack's References section).

## Verdict per file (before)

| File | Verdict |
|---|---|
| `stacks/powershell.md` | **Sound but generic and partly stale.** The core conventions were right: ShouldProcess, Plan/Execute, pinning, mocking, no plaintext secrets. Gaps: no version or lifecycle facts (7.6 LTS, the 7.4/7.5 EOL on 2026-11-10), a wrong `Write-Host` claim, no Pester 6 or PSResourceGet, no WDAC/CLM guidance, no proportionality guidance (every project nudged toward a module), and a launcher that would silently break on machines without `pwsh`. Graph-specific content was squeezed into one bullet. |
| `stacks/microsoft-graph.md` | **Did not exist.** The pipeline had no guidance on identity choice, Graph permissions, throttling, paging, delta, EXO coexistence or admin-automation safety, which is the owner's main day-job domain. |

## Findings

### Wrong
1. **"`Write-Host` output can't be captured."** False since PowerShell 5.0: `Write-Host` writes to the Information stream (6) and can be redirected (`6>&1`). Fixed. Source: about_Redirection / about_Output_Streams (PS 5.0+ behaviour). The advice to prefer Write-Information/Verbose/Output is still kept.
2. **Launcher used `pwsh` unconditionally**, while the owner's real launchers (and memory note `cmd-launcher-preference`) use `powershell.exe`. A `pwsh`-only launcher fails on machines without PS 7. Replaced with "pwsh with fallback", plus a note that `-ExecutionPolicy Bypass` doesn't override GPO-set policy or App Control.
3. **"Multiple installed versions conflict at load time"** was vague and implied path order decides. Microsoft documents that PowerShell loads the **highest** version by default. The real failure mode is whichever version loads **first** in the session (unpinned import, profile, or another module's `RequiredModules` pin). Rewritten. Source: https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_psmodulepath

### Outdated
4. **"PowerShell 7+"** with no version. Current LTS is **7.6** (GA 2026-03-18, EOS 2028-11-14). **7.4 LTS and 7.5 both reach EOS on 2026-11-10.** Source: https://learn.microsoft.com/powershell/scripting/install/powershell-support-lifecycle and https://devblogs.microsoft.com/powershell/announcing-powershell-7-6/
5. **"Pester 5".** Pester 6 is GA (6.0.0 on 2026-07-07; 6.2.0 on 2026-09-09) and supports 5.1 + 7.4+. Breaking changes: no mock fall-through, empty `-ForEach` throws, `Assert-MockCalled` and legacy `Invoke-Pester` params removed. `Invoke-Pester -Output Detailed -CI` was replaced with the `New-PesterConfiguration` style. Source: https://pester.dev/docs/v6/migrations/v5-to-v6, https://www.powershellgallery.com/packages/Pester
6. **`Publish-Module`** (PowerShellGet v2). Default is now PSResourceGet (`Install/Save/Publish-PSResource`; ships in 7.4+; 1.2.0 Mar 2026). Caveat added: EXO V3 REST connections still require PowerShellGet v2, so don't uninstall it. Source: https://learn.microsoft.com/powershell/gallery/overview, https://learn.microsoft.com/powershell/exchange/exchange-online-powershell-v2
7. **SecretManagement + SecretStore recommended for local secrets.** Microsoft has declared both feature-complete, and the repos are **archived** (security fixes only; 1.1.2 / 1.0.6). Downgraded to "local dev convenience; not for new unattended designs". Source: https://learn.microsoft.com/powershell/utility-modules/secretmanagement/overview
8. **Signing guidance was a single line.** Added: SHA256 default only on 7.3+, always timestamp, HTTPS timestamp URLs silently fail, sign at release, and Trusted Signing is now **Azure Artifact Signing**. Source: https://learn.microsoft.com/powershell/module/microsoft.powershell.security/set-authenticodesignature, https://azure.microsoft.com/products/artifact-signing

### Missing (added)
9. **App Control / Constrained Language Mode.** Untrusted scripts run in CLM under App Control (no Add-Type, COM or arbitrary .NET). Bypass doesn't help. 7.4+ supports audit mode. AppLocker is security-fix-only. Source: https://learn.microsoft.com/powershell/scripting/security/app-control/application-control
10. **EXO module floor.** ExchangeOnlineManagement 3.10+ requires PS **7.6** on PS 7 (5.1 unaffected), which directly affects the owner's tooling. Source: EXO V3 page above.
11. **Proportionality / archetypes** (one-off vs recurring tool vs scheduled job vs distributed tool), with a minimum bar for each, in both packs.
12. **Blast-radius guard, exit codes, structured audit log, per-item isolation, `$WhatIfPreference` not reliably crossing module boundaries.** These are senior-level admin-automation practices the old pack lacked.
13. **Vendoring dependencies** (`Save-PSResource` into `Modules/` + PSModulePath prepend) for scheduled and distributed tools. This is the structural fix for the owner's Graph Auth version-conflict class of bug.
14. **OneDrive Known Folder Move** relocating CurrentUser modules (documented on about_PSModulePath). This is the root cause of the owner's stray Graph Auth 2.25.0.
15. **Graph pack, all new:**
    - Retirements: MSOnline (Apr–May 2025) and AzureAD (mid-Oct 2025). Sources: Entra blog / techcommunity identity post (linked in the pack); office365itpros/petri used only as secondary confirmation.
    - Entra PowerShell GA (1.3.0) and when to use it. https://learn.microsoft.com/powershell/entra-powershell/overview
    - Graph PS SDK 2.41.0; install only the needed submodules; beta guidance. https://learn.microsoft.com/powershell/microsoftgraph/installation
    - **WAM facts:**
      - WAM is default since 2.34.
      - `DisableLoginByWAM` is **ignored with the default client ID** and only honoured with a custom app. This explains why the owner's mitigation may not have taken effect.
      - Device code is classed high-risk and Microsoft recommends blocking it via CA.

      Sources: https://learn.microsoft.com/powershell/module/microsoft.graph.authentication/set-mggraphoption, https://learn.microsoft.com/entra/identity/conditional-access/concept-authentication-flows (+ msendpointmgr 2026-08 article for the version timeline, secondary).
    - Auth matrix including `-EnvironmentVariable`, MI, WIF for GitHub Actions, cert; "Don't use password credentials". https://learn.microsoft.com/powershell/module/microsoft.graph.authentication/connect-mggraph, https://learn.microsoft.com/entra/identity-platform/security-best-practices-for-app-registration, https://learn.microsoft.com/entra/workload-id/workload-identity-federation
    - Least privilege:
      - delegated preferred; granular permissions (`LicenseAssignment.ReadWrite.All` verified as least privileged for assignLicense)
      - **RBAC for Applications replaces Application Access Policies**, and the unscoped Entra grant must be removed for scoping to work
      - Sites.Selected, RSC

      https://learn.microsoft.com/graph/permissions-overview, https://learn.microsoft.com/graph/api/user-assignlicense, https://learn.microsoft.com/exchange/permissions-exo/application-rbac
    - EXO app-only (Exchange.ManageAsApp + role, CSP not CNG cert); where Graph can't replace EXO (DL/MESG writes read-only in Graph, etc.). https://learn.microsoft.com/powershell/exchange/app-only-auth-powershell-v2, https://learn.microsoft.com/graph/api/resources/groups-overview
    - Throttling (Retry-After; batch inner 429s **not** retried by SDKs), batching (20), advanced queries, delta (7-day directory tokens, 410 Gone), change notifications (10 s validation, 3 s response, lifecycle URL set at creation only, rich-notification JWT `azp` check), eventual consistency (2026-03 Entra blog). URLs in the pack.
    - SDK choice: Python `msgraph-sdk` 1.63 stable (PyPI); TS `@microsoft/msgraph-sdk` **still preview** (npm 1.0.0-preview.90), so it's not for production per Microsoft's SDK overview; legacy client 3.0.7 last released 2023 (npm). Specific credentials over `DefaultAzureCredential` in prod. https://learn.microsoft.com/graph/sdks/sdks-overview, https://learn.microsoft.com/azure/developer/python/sdk/authentication/credential-chains
    - CA for workload identities (Workload ID Premium; MIs not covered). https://learn.microsoft.com/entra/identity/conditional-access/workload-identity

### Over-engineered / bloat (removed or avoided)
16. The old layout implicitly pushed a full module structure for everything. Now gated by archetype: a one-off script gets a single `.ps1` and no Pester.
17. "Validate and quote any path…watch for injection into LDAP, OData, SQL" was a generic list. Replaced with concrete escaping rules (OData `''`, RFC 4515 LDAP chars) and "prefer IDs over filters".

## Changes applied
- `stacks/powershell.md`: full rewrite (139 lines). Same heading structure plus `## References`. Graph-specific material moved to the new pack, with cross-references between them.
- `stacks/microsoft-graph.md`: new (167 lines), same heading structure plus `## References`. Requires a `PERMISSIONS.md` project file (a project artifact, not a `docs/pipeline/` contract change).

## Deliberately NOT added (and why)
- **Microsoft Graph Data Connect, Kiota client generation in depth, PowerShell classes/DSC, JEA, Azure Automation runbook specifics, GCC/GCC High endpoint tables.** Too niche for this owner's scale. National clouds get a single "derive from one config value" rule.
- **Exhaustive permission lists.** The pack teaches "use the API page's least-privileged column + PERMISSIONS.md" instead.
- **Specific `Set-MgRequestContext` retry parameters.** Couldn't verify current parameter names against a primary source; the pack states only the verified behaviour (SDKs retry non-batched 429s).
- **M365 Developer Program sandbox as the test tenant.** Eligibility has narrowed and couldn't be verified as generally available; the pack says "a separate test tenant if one exists, otherwise Plan-only smoke against prod".
- **PS Gallery trusted publishing / OIDC.** No primary source found; kept "API key in CI secret store, package-scoped".
- **A pinned exact Graph SDK version as the pack default.** Versions move monthly (2.38→2.41 in 3 months). The pack says "pin one version per project" and cites the current one for orientation.

## Proposals for files I don't own
1. **`skills/ship/SKILL.md`, Stage 0 step 1:** add `microsoft-graph` to the available packs. Detection should *add* it as an overlay alongside the language pack (it's cross-language), not replace it. Suggested wording: "`microsoft-graph` is an overlay: offer it in addition to the language pack whenever its Detect rules match."
2. **`skills/ship/SKILL.md`, Quick mode step 4:** the trust-boundary list should include "**cloud tenant permissions / app registrations / identity credentials**". A small change that adds a Graph permission or a new `Remove-*` call is security-relevant even when it touches no network input.
3. **`agents/threat-modeler.md`:** when `stack.md` contains the microsoft-graph pack, require one SR per granted permission (each traceable to `PERMISSIONS.md`) and an SR for the blast-radius guard on any unattended write job. No contract change, just guidance in Rules.
4. **`agents/security-auditor.md`, Audit step 3/4:** for PowerShell projects, name the audit tools explicitly: `Invoke-ScriptAnalyzer` (incl. `PSAvoidUsingPlainTextForPassword`, `PSAvoidUsingConvertToSecureStringWithPlainText`, `PSAvoidUsingInvokeExpression`), and verify that granted permissions match `PERMISSIONS.md`. PowerShell has no `npm audit` equivalent; the auditor should check pinned versions and that modules come from PSGallery under Microsoft-owned or known authors.
5. **`agents/test-engineer.md`:** add the line "Pester commands must exist to be mocked: stub external module commands (Graph/EXO) in `BeforeAll` when the module isn't installed in CI." Without it, test-first tasks fail for harness reasons and get misreported as "unexpected failures".
6. **`stacks/python.md` / `stacks/typescript.md` owners:** cross-reference the microsoft-graph pack. Don't duplicate Graph guidance; just "if the project calls Microsoft Graph, see microsoft-graph.md". TypeScript owner, note: `@microsoft/msgraph-sdk` is still preview (npm 1.0.0-preview.90, 2026-09-16).
7. **Owner memory (`graph-sdk-auth-gotchas.md`):** worth noting that `Set-MgGraphOption -DisableLoginByWAM $true` is documented as a no-op with the default Graph CLI client ID. The browser fallback only works with a custom app registration, so device code may have been what actually rescued sign-in. (I did not edit memory; flagging it for the orchestrator or owner.)
