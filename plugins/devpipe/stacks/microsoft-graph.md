# Stack pack: Microsoft Graph / Entra / Microsoft 365

Cross-language overlay. Use it **together with** the language pack (`powershell`, `python` or `typescript`). It covers identity, permissions, the API layer and safety for admin automation, not language conventions.

## Detect
- PowerShell: `Connect-MgGraph`, `Microsoft.Graph*`, `Microsoft.Entra`, `ExchangeOnlineManagement`, `Connect-ExchangeOnline`
- Python: `msgraph`/`msgraph-sdk`, `azure-identity`, `msal`
- TS/JS: `@microsoft/microsoft-graph-client`, `@microsoft/msgraph-sdk`, `@azure/identity`, `@azure/msal-*`
- Any `graph.microsoft.com` / `login.microsoftonline.com` URL
- **Red flags that need immediate action:** any use of `MSOnline` (`Connect-MsolService`) or `AzureAD`/`AzureADPreview` (`Connect-AzureAD`). Both modules are retired and no longer work.

## Project layout
**First decide which archetype this is.** It sets the identity model and how much ceremony is justified.

| Archetype | Identity | Ceremony |
|---|---|---|
| **One-off admin script** (author runs it by hand) | Delegated, interactive; operator activates a least-privilege role via PIM | `-WhatIf`/dry run, CSV of changes. No app registration, no tests. |
| **Recurring operator tool** (on/offboarding, GAL audit run by IT staff) | Delegated, through a **dedicated app registration** with "Assignment required = Yes" for named operators | Plan/Execute, audit log, Pester/pytest on the plan logic |
| **Unattended scheduled job** (licence or SaaS sync, nightly reports) | App-only: managed identity > federated credential > certificate | Everything above + blast-radius guard, failure alerting, credential-expiry alerting, runbook |
| **Event-driven service** (react within minutes) | App-only + a public HTTPS endpoint | Only when a delta poll on a schedule isn't fast enough (see Conventions) |
| **Multi-tenant / distributed app** | Each tenant consents to your app; never ship a credential | Rare for this owner. Requires an ADR. |

Required file in every non-one-off project: **`PERMISSIONS.md`**, a table with one row per permission or role: permission, type (delegated/application/Entra role/Exchange RBAC), the API calls that need it, why no lesser permission works, and who consented when. The threat modeler and security auditor check the code against it.

Tenant ID, client ID, certificate thumbprint and cloud name go in config, not code. They are identifiers, not secrets.

## Tooling
- **Graph PowerShell SDK v2** (`Microsoft.Graph` 2.41.0, Sept 2026; v1.0 endpoint). Install **only the submodules you use** (`Microsoft.Graph.Authentication` + e.g. `.Users`, `.Groups`, `.Identity.DirectoryManagement`, `.Users.Actions`), all at **one pinned version**. Pre-import them with `-RequiredVersion` before calling anything.
  - `Microsoft.Graph.Beta` (`*-MgBeta*`) only when the API you need exists only in beta. Microsoft says beta can break without notice, so isolate those calls and note them in an ADR.
  - `Invoke-MgGraphRequest` for gaps in the cmdlets. It uses the same auth but **does not page** for you.
  - `Find-MgGraphCommand -Uri '/users/{id}'` maps URLs to cmdlets, but its permission list doesn't rank privilege. Take least privilege from each API page's permissions table.
- **Microsoft Entra PowerShell** (`Microsoft.Entra` 1.3.0) is GA and built on the Graph SDK. Use it to migrate old AzureAD scripts (`Enable-EntraAzureADAlias`), or when its cmdlets are clearly simpler. Don't combine it with the raw Graph SDK in one tool without a reason, because that doubles the module-version surface.
- **MSOnline is retired** (stopped working April–May 2025). **AzureAD/AzureADPreview are retired** (from mid-October 2025). Migrate them to the Graph SDK, or to Entra PowerShell with aliases.
- **Exchange Online:** `ExchangeOnlineManagement` 3.10.1, REST-based. Remote PowerShell is gone, and `-UseRPSSession` is deprecated (3.9.2). 3.10+ needs PowerShell 7.6 when run on PS 7; Windows PowerShell 5.1 is fine. Use `Get-EXO*` cmdlets with `-PropertySets`/`-Properties` for bulk reads.
  - **Graph can't replace EXO** for:
    - mailbox permissions (FullAccess, SendAs, SendOnBehalf)
    - converting a mailbox to shared
    - **writing distribution groups and mail-enabled security groups** (read-only in Graph)
    - mailbox GAL visibility (`HiddenFromAddressListsEnabled`)
    - transport rules, calendar processing, holds
    - configuring RBAC for Applications
  - Dynamic distribution groups aren't in Graph at all.
- **Python:** `msgraph-sdk` 1.x (stable; Python ≥ 3.10; async-only; large install) + `azure-identity` 1.26. For a handful of endpoints, `azure-identity` + `httpx` with your own paging and retry is lighter and perfectly acceptable. In production use a **specific** credential (`CertificateCredential`, `ManagedIdentityCredential`, `WorkloadIdentityCredential`). Microsoft advises replacing `DefaultAzureCredential` outside development because it's unpredictable and hard to debug.
- **TypeScript/JS:** the Kiota-based `@microsoft/msgraph-sdk` is **still preview** (1.0.0-preview.90, Sept 2026), and Microsoft says not to use preview SDKs in production. Default to `@azure/identity` 4.x plus either `@microsoft/microsoft-graph-client` 3.0.7 (stable, but last released 2023) or plain `fetch` with your own paging and retry for small surfaces. Record the choice in an ADR.

## Conventions
**Authentication: pick by context**

| Context | Use |
|---|---|
| Operator at a Windows console | `Connect-MgGraph -Scopes <minimal> -ContextScope Process -NoWelcome`, with WAM (the default since SDK 2.34). If WAM fails ("window handle", prompt hidden behind VS Code), work down this list: (1) run from a real console via the `.cmd` launcher; (2) use a **custom app registration** plus `Set-MgGraphOption -DisableLoginByWAM $true` to get browser sign-in (the switch is **ignored for the default Graph CLI app**); (3) `-UseDeviceCode` as a last resort only. Microsoft classes device code as high-risk and recommends blocking it with Conditional Access, so expect hardened tenants to refuse it. |
| Azure-hosted job | Managed identity (`Connect-MgGraph -Identity`; `ManagedIdentityCredential`). Grant app roles to the MI's service principal with Graph/PowerShell; the portal can't do it. |
| On-premises scheduled task | Certificate in `Cert:\LocalMachine\My` (non-exportable key, ACL to the run-as account) or in Key Vault. `Connect-MgGraph -ClientId -TenantId -CertificateThumbprint`. |
| CI (GitHub Actions etc.) | **Workload identity federation**: a federated credential on the app or user-assigned MI, with the subject pinned to repo + branch/environment. `azure/login` (OIDC, `allow-no-subscriptions`), then `az account get-access-token --resource-type ms-graph` → `Connect-MgGraph -AccessToken`. No stored secret. |
| Containers / generic hosts | `Connect-MgGraph -EnvironmentVariable` / `EnvironmentCredential` with `AZURE_CLIENT_CERTIFICATE_PATH`, not a client secret. |
| Client secret | Avoid. Microsoft: "Don't use password credentials." If a third party forces it: Key Vault, shortest lifetime, rotation runbook. |

- For EXO, call `Connect-ExchangeOnline` with the same identity: `-CertificateThumbprint -AppId -Organization <tenant>.onmicrosoft.com`, or `-ManagedIdentity`. App-only EXO needs `Exchange.ManageAsApp` plus a role. Exchange Recipient Administrator is enough for recipient work; for tighter scope, assign a custom role group to the service principal. The certificate must use a CSP key, not CNG.
- In Windows PowerShell 5.1, connect EXO **before** Graph. They bundle different MSAL versions; Graph-first broke EXO here with "Method not found … WithBroker".

**Permissions (least privilege)**
- If a human runs it, use **delegated**. Effective access is the app's scopes ∩ the user's role, so pair it with a PIM-activated narrow role (User Administrator, Groups Administrator, Exchange Recipient Administrator), never Global Administrator.
- **Application** permissions apply tenant-wide. Pick the "least privileged" entry on each API page, and prefer granular permissions:
  - `User.EnableDisableAccount.All` and `User-PasswordProfile.ReadWrite.All` over `User.ReadWrite.All`
  - `GroupMember.ReadWrite.All` over `Group.ReadWrite.All`
  - `LicenseAssignment.ReadWrite.All` for licences
  - Never `Directory.ReadWrite.All` or `Directory.AccessAsUser.All` unless the ADR proves nothing smaller works.
  - Some operations also need an Entra role assigned to the service principal. Graph permissions and RBAC can both be required.
- **Scope app-only access when the API allows it:**
  - Mailboxes: **Exchange RBAC for Applications** (management scope or administrative unit). It replaces Application Access Policies. You must **remove the unscoped Entra grant** for the same permission, or the union makes the scoping meaningless. Changes take 30 min–2 h to apply; verify with `Test-ServicePrincipalAuthorization`.
  - SharePoint: `Sites.Selected`.
  - Teams: resource-specific consent.
- For a recurring delegated tool, use its own app registration, not the shared "Microsoft Graph Command Line Tools" app, which accumulates every scope any admin ever consented to.

**Querying**
- Always `$select` (`-Property`) the fields you use. Filter server-side with `$filter`. Escape `'` as `''` inside OData literals.
- **Paging:** follow `@odata.nextLink` until it's absent. Cmdlets: `-All`. `Invoke-MgGraphRequest`/raw HTTP: loop yourself. SDKs: page iterator. `$top` is page size, not a total.
- **Advanced queries** on directory objects (`ne`, `not`, `endsWith`, `$count`, `$search`, `$orderby` with `$filter`) need the header `ConsistencyLevel: eventual` **and** `$count=true` (PowerShell: `-ConsistencyLevel eventual -CountVariable n`). Results can lag recent writes, so never use them for read-after-write checks.
- **Throttling:** on 429, wait for `Retry-After` and retry, with exponential backoff if the header is absent. The SDKs do this for normal requests. Hand-written HTTP clients must implement it. Prefer fewer, larger reads to polling.
- **JSON batching** (`$batch`, max **20** requests): worth it for many small independent calls (e.g. per-user lookups across hundreds of users), not for a 30-object script. Each inner response has its own status. **Throttled inner requests return 429 inside a 200 batch, and the SDKs do not retry them.** Use `dependsOn` only when order matters (failed dependencies return 424).
- **Change detection:**
  - Scheduled sync: **delta query** (`/users/delta`, `/groups/delta`). Persist the `@odata.deltaLink` and handle `@removed` and replays.
  - Directory delta tokens expire after **7 days**. On expiry or `410 Gone`, do a full resync, so a paused job must cope with it.
  - Use **change notifications** only for near-real-time needs:
    - public HTTPS endpoint; echo `validationToken` as `text/plain` within 10 s
    - answer notifications with 2xx within **3 s** (queue, then `202`)
    - verify `clientState`
    - renew before expiry (directory resources < 29 days; Outlook < 7 days, < 1 day with resource data)
    - set `lifecycleNotificationUrl` at creation (it can't be added later); on `reauthorizationRequired`, `subscriptionRemoved` or `missed`, reauthorize, recreate and resync with delta
  - Rich notifications (`includeResourceData`) also need an RSA encryption certificate and validation of every `validationTokens` JWT (audience = your app ID; `azp`/`appid` = `0bf30f3b-4a52-48df-9a82-234910c4a086`).
  - If the endpoint can't meet the latency rules, deliver to Event Hubs or Event Grid instead.
- **Eventual consistency:** Entra replicates asynchronously, so a fresh object can return 404 and an update may not be visible yet. Trust the write response and use the returned `id`; don't re-read to confirm. Treat 404-after-create as transient (backoff retry) and keep every step idempotent, so an operator can simply re-run. Set `usageLocation` before assigning licences.
- **National clouds:** derive the authority and Graph endpoint from one config value (`Connect-MgGraph -Environment`, `Connect-ExchangeOnline -ExchangeEnvironmentName`). Sovereign clouds need their own app registration.

**Safety for state-changing admin work** (applies to recurring tools and unattended jobs)
- **Plan / Execute** as in the PowerShell pack: Plan only reads. Execute re-validates each item, no-ops when the item is already in the desired state, isolates failures per item, and returns per-item results.
- **Blast-radius guard:** abort when a plan changes more than N objects or more than X% of the population, or when a source returns zero rows. A broken vendor API must not de-license everyone.
- **Audit log** (JSON lines, append-only, retained ≥ 1 year or per policy): run ID, operator UPN or app ID, tenant, UTC timestamp, target ID + UPN, action, before → after, result, error, Graph `request-id`/`client-request-id`.
- **Reversibility:** record before-state so group, licence and attribute changes can be undone by replaying the log. Prefer reversible steps: block sign-in before delete. Deleted users stay restorable for 30 days. Irreversible actions (hard delete, mailbox purge, sent mail) need an explicit flag plus confirmation and are never part of a default run.
- **Unattended jobs:** non-zero exit on any failed item, alerting on failure **and** on "didn't run" (heartbeat), and a credential-expiry alert ≥ 30 days ahead.

## Testing
- Wrap Graph and EXO calls in a thin adapter (your own functions or a client class) and mock **that**. Fixtures are captured real responses for your `$select`, with PII scrubbed.
- Cases that must exist for recurring and unattended work:
  - paging (≥ 2 pages)
  - 429 then success
  - 404 right after create
  - partial batch failure
  - empty source tripping the blast-radius guard
  - dry run making zero writes
  - idempotent re-run
  - permission-denied (403) reported per item, not crashing the run
- Integration: a separate test tenant if one exists. Otherwise a **Plan-only** smoke run against production with read permissions, reviewed by a human. CI never runs Execute against a production tenant, and CI credentials are read-only unless a human approves the job.
- Quick check of what a token actually holds: `(Get-MgContext).Scopes` (delegated). For app-only, decode the token's `roles` claim in a debug session and never log it.

## Security
- Credential preference: **managed identity > workload identity federation > certificate (Key Vault or non-exportable store) > secret**. Use a CA-issued certificate where practical. Self-signed is acceptable, and still better than a secret.
- **App registration hygiene:**
  - one app per workload, never a shared "automation" app holding the union of permissions
  - a minimal set of named owners (not zero), reviewed periodically
  - description with purpose and contact
  - no unused credentials or redirect URIs
  - app instance property lock
  - app management policies to block or shorten secrets
  - revoke the default `User.Read` if unused
- **Admin consent** is an explicit, logged step per permission (who, when, why → `PERMISSIONS.md`). Only Privileged Role Administrator or Global Administrator can consent to application permissions.
- **Conditional Access for workload identities** blocks single-tenant service principals outside named locations or at elevated risk. It requires **Workload ID Premium**, and managed identities aren't covered. Use it for high-privilege unattended apps when licensed. Otherwise record an accepted risk and monitor service-principal sign-in logs.
- Threats to model explicitly:
  - stolen certificate or secret, which means tenant-wide app permissions
  - over-consented delegated app
  - CSV or ticket input injected into OData filters or UPNs
  - malicious or typosquatted modules (pin versions; install from PSGallery or PyPI/npm only)
  - webhook spoofing (`clientState`/JWT validation)
  - a sync bug at scale (blast-radius guard)
- Never log tokens, `Authorization` headers or certificate passwords. Keep `-Debug` (raw HTTP traces with PII) out of logged and transcribed runs.

## Release
- Before the first production run:
  - Granted permissions exactly match `PERMISSIONS.md` (no extras).
  - Consent is recorded.
  - Certificate expiry is in the runbook and the alert is set up.
  - A Plan-only run against production has been reviewed by a human.
- Runbook entries: how to re-run safely, rotate the credential, re-consent, read the audit log, and the **kill switch** (disable the service principal: `accountEnabled = false`).
- Module and SDK upgrades are deliberate: bump the pinned version in one place, run the tests, then a Plan-only smoke run.

## Common pitfalls
- **Mixed Graph module versions** (e.g. a stray older `Microsoft.Graph.Authentication` in a OneDrive-redirected user module path) surface as baffling auth errors. One pinned version, pre-imported. See the PowerShell pack.
- WAM: `DisableLoginByWAM` does nothing with the default app. The prompt can open behind VS Code's terminal. Device code may be blocked by Conditional Access.
- Assuming the first page is everything; forgetting `ConsistencyLevel` (400 `Request_UnsupportedQuery`); using beta in production by accident (`Get-MgBeta*`, `/beta/` URLs).
- Licence assignment fails without `usageLocation`. Group-inherited licences can't be removed directly from the user; change group membership or use direct assignment consistently.
- Entra-granted `Mail.*` plus an RBAC-for-Apps scope: the scope silently has no effect until the Entra grant is removed.
- Treating 404 after create as a failure; fixed `Start-Sleep` waits instead of backoff and idempotent re-run.
- Delta tokens left unused for more than 7 days; change-notification subscriptions left to expire with no renewal job.
- Delegated `sendMail` from an admin account with no mailbox fails even "as" a shared mailbox. Use an app-only mailer scoped with RBAC for Applications (`Application Mail.Send` on one mailbox).

## References
Last verified 2026-10-06. Versions and dates move, so re-check before relying on them.
- Graph PowerShell auth: https://learn.microsoft.com/powershell/microsoftgraph/authentication-commands · Connect-MgGraph: https://learn.microsoft.com/powershell/module/microsoft.graph.authentication/connect-mggraph · Set-MgGraphOption (WAM): https://learn.microsoft.com/powershell/module/microsoft.graph.authentication/set-mggraphoption
- Graph PowerShell install: https://learn.microsoft.com/powershell/microsoftgraph/installation · Gallery: https://www.powershellgallery.com/packages/Microsoft.Graph · Find-MgGraphCommand: https://learn.microsoft.com/powershell/microsoftgraph/find-mg-graph-command
- Entra PowerShell: https://learn.microsoft.com/powershell/entra-powershell/overview · MSOnline/AzureAD retirement: https://techcommunity.microsoft.com/blog/identity/action-required-msonline-and-azuread-powershell-retirement---2025-info-and-resou/4364991
- EXO V3 module + release notes: https://learn.microsoft.com/powershell/exchange/exchange-online-powershell-v2 · App-only EXO: https://learn.microsoft.com/powershell/exchange/app-only-auth-powershell-v2 · RBAC for Applications: https://learn.microsoft.com/exchange/permissions-exo/application-rbac
- Permissions overview: https://learn.microsoft.com/graph/permissions-overview · Groups (read-only DL/MESG): https://learn.microsoft.com/graph/api/resources/groups-overview
- Throttling: https://learn.microsoft.com/graph/throttling · Batching: https://learn.microsoft.com/graph/json-batching · Advanced queries: https://learn.microsoft.com/graph/aad-advanced-queries · Delta: https://learn.microsoft.com/graph/delta-query-overview
- Change notifications: https://learn.microsoft.com/graph/change-notifications-overview · Webhooks: https://learn.microsoft.com/graph/change-notifications-delivery-webhooks · Lifecycle: https://learn.microsoft.com/graph/change-notifications-lifecycle-events · Rich: https://learn.microsoft.com/graph/change-notifications-with-resource-data
- Eventual consistency: https://devblogs.microsoft.com/identity/designing-for-eventual-consistency-for-microsoft-entra/
- SDK overview (preview guidance): https://learn.microsoft.com/graph/sdks/sdks-overview · Python credential guidance: https://learn.microsoft.com/azure/developer/python/sdk/authentication/credential-chains · Package versions: PyPI `msgraph-sdk`, `azure-identity`; npm `@microsoft/msgraph-sdk`, `@microsoft/microsoft-graph-client`, `@azure/identity`
- App registration security: https://learn.microsoft.com/entra/identity-platform/security-best-practices-for-app-registration · Workload identity federation: https://learn.microsoft.com/entra/workload-id/workload-identity-federation · CA for workload identities: https://learn.microsoft.com/entra/identity/conditional-access/workload-identity · Device code risk: https://learn.microsoft.com/entra/identity/conditional-access/concept-authentication-flows
