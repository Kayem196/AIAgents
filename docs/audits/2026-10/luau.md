# Audit: stacks/luau.md (Roblox / Luau)

Audited 2026-10-06. Original saved at `scratchpad/luau.before.md`.

## Verdict (before)
**Sound but thin and partly outdated: about a junior-to-mid level.** The security instincts were right: server authority, validate remotes, never InvokeClient, filter text, idempotent ProcessReceipt. But it had no judgement about scale, missed several 2025–2026 platform changes, gave a test path agents couldn't run, and said almost nothing about data/GDPR obligations, policy compliance or release mechanics. Nothing in it was dangerously wrong.

## Findings

### Wrong
| # | Finding | Source |
|---|---|---|
| W1 | Implied that engine tests are Studio-only or manual for agents. In fact Open Cloud Luau Execution is a **stable** API, and Jest-Lua officially supports it for CI, so agents can run engine tests with a script and an API key. | https://create.roblox.com/docs/cloud/reference/features/luau-execution ; https://github.com/Roblox/jest-roblox |
| W2 | "Lune running a lightweight test runner" implied Lune has one. It doesn't (no test std lib). Also, pure modules using instance requires (`script.Parent.X`) don't run under Lune. You need **string requires**, which Roblox now supports. | https://github.com/lune-org/lune (crates list) ; https://create.roblox.com/docs/reference/engine/globals/LuaGlobals |
| W3 | "Soft shutdown" scripts are obsolete as the migration method. Use Creator Hub "Restart servers for updates" / Open Cloud `:restartServers` + `game.ServerRestartScheduled` (June 2026). | https://devforum.roblox.com/t/introducing-restart-notifications/4690885 ; https://devforum.roblox.com/t/open-cloud-universes-api/2865540 ; DataModel reference |
| W4 | NaN check `x ~= x` misses ±inf. Roblox docs now recommend `math.isfinite`. | https://create.roblox.com/docs/scripting/security/client-server-boundary ; https://luau.org/news/2025-12-19-luau-recap-runtime-2025 |

### Outdated
| # | Finding | Source |
|---|---|---|
| O1 | No mention of the **new type solver**: GA Nov 2025 for nonstrict/nocheck, strict stays opt-in through 2026, legacy slated for removal, Studio properties `UseNewLuauTypeSolver`/`LuauTypeCheckMode`. Studio and luau-lsp must agree (`fflags.enableNewSolver`). | https://devforum.roblox.com/t/general-release-luau%E2%80%99s-new-type-solver/4084991/1 ; luau-lsp package.json |
| O2 | Toolchain: Aftman described only as "older". Rokit's README says Aftman's maintainer has left Roblox work. Rojo is now 7.7.1 (websockets, `syncback`). Selene ≥0.31 and StyLua ≥2.5 are needed for `const`, so an old pinned tool breaks CI on new syntax. | GitHub API releases (rojo v7.7.1 2026-10-02, selene 0.32.0 2026-10-01, StyLua v2.5.0 2026-05-16, luau-lsp 1.70.1, lune 0.10.5) ; https://github.com/rojo-rbx/rokit |
| O3 | Luau `const` keyword is now live in Roblox. | https://create.roblox.com/docs/luau/variables |
| O4 | TestEZ is "legacy". In fact the repo is **archived**. | https://github.com/Roblox/testez |
| O5 | Studio **Script Sync** (beta Nov 2025) is a real alternative to Rojo for Team Create teams. Not mentioned. | https://create.roblox.com/docs/scripting/sync ; https://devforum.roblox.com/t/studio-script-sync-now-in-beta/4065468 |
| O6 | Text chat: legacy chat was removed April 2025, so TextChatService is mandatory. | https://devforum.roblox.com/t/-/3237100 |

### Missing
| # | Finding | Source |
|---|---|---|
| M1 | **Right to erasure**: the developer must delete user data on request. **RTBF deletion templates** (≤100, `{UserId}` in key name/scope, verify within 30 days) and the webhook path for data elsewhere. Templates don't match UserIds inside other values. | https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten ; https://create.roblox.com/docs/cloud/webhooks/automate-right-to-erasure |
| M2 | **Server Authority** (`Workspace.AuthorityMode`, full release 9 July 2026). It's the real fix for movement/physics exploits in competitive games, but it forces Streaming, deferred signals, the Input Action System and BindToSimulation. Roblox: "not the right decision for all games". | https://create.roblox.com/docs/projects/server-authority ; https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993 |
| M3 | Network ownership / movement exploits and the `SetNetworkOwner(nil)` mitigation. | https://create.roblox.com/docs/scripting/security/network-ownership |
| M4 | `UnreliableRemoteEvent`: when to use it, 1,000-byte cap, no ordering/delivery. Remote payload restrictions. | https://create.roblox.com/docs/scripting/events/remote |
| M5 | Instance-argument validation (`IsA` + `IsDescendantOf`), and the token-bucket rate limiter Roblox recommends. | client-server-boundary doc |
| M6 | Secret object semantics (opaque, URL/header only, domain-restricted, Studio local secrets). | https://create.roblox.com/docs/cloud-services/secrets |
| M7 | Concrete data store limits (server + experience budgets, 4 MB/min per key, storage 500 MB + 1 MB/lifetime user), `userIds` option, JSON-only values, UpdateAsync non-yield/nil-cancel. | error-codes-and-limits ; best-practices ; GlobalDataStore reference |
| M8 | **Old servers overwriting new-schema data** after a publish. This is a real data-loss path the old "version and migrate" line didn't cover. | derived from restart/publish model (Universes API, ServerRestartScheduled) |
| M9 | ProfileStore over ProfileService: ProfileService's README says it's unsupported. | https://github.com/MadStudioRoblox/ProfileService |
| M10 | MemoryStore role and limits. | https://create.roblox.com/docs/cloud-services/memory-stores |
| M11 | Paid random items: odds disclosure, `ArePaidRandomItemsRestricted` gating with an alternative path, `IsPaidItemTradingAllowed`. | https://create.roblox.com/docs/production/monetization/paid-random-items ; PolicyService reference |
| M12 | ProcessReceipt details: grant must not yield inside UpdateAsync; `NotProcessedYet` when the player/data isn't present (redelivery). | MarketplaceService reference |
| M13 | Place publishing API specifics (endpoint, key scope, instance types it can't update) and rollback/version tagging. | https://create.roblox.com/docs/cloud/guides/usage-place-publishing |
| M14 | Ban API (`Players:BanAsync`) for confirmed abuse. Stance on client anti-cheat. | Players reference ; network-ownership doc |
| M15 | Framework stance: Knit is archived. No framework is recommended. | https://github.com/Sleitnick/Knit |
| M16 | Toolbox/plugin backdoors and `LoadStringEnabled`. | (well-established platform risk; framed as a pitfall, no specific claim) |
| M17 | **Scale judgement**: no guidance on when Actors, `--!native`, buffer netcode, UI frameworks, MemoryStore or cloud tests are justified. | native-code-gen ; multithreading docs |

### Over-engineered / bloat
- Nothing seriously bloated before. The risk was in what I could have added. Over-engineering is now named explicitly as a pitfall and as a "What scale needs what" table.

## Changes applied
- Rewrote `stacks/luau.md` (62 → 136 lines), keeping the heading structure. `### Data`, `### Monetisation & compliance` and `### What scale needs what` are added as sub-sections, plus `## References`.
- Detect: Rojo vs Script Sync vs roblox-ts.
- Layout: source-of-truth ADR choice (Rojo default, Script Sync when Team Create), `test.project.json`, no-framework bootstrap pattern, string requires for pure logic.
- Tooling table with version floors; Rokit rationale; type-solver decision rule; "upgrade tools together before using new syntax".
- Conventions: `unknown`+narrow at remotes, `const`, lifecycle/Trove, remote type selection, StreamingEnabled default + ModelStreamingMode, data access behind one module.
- Scale table (solo default vs "add only when").
- Testing: Lune (with own runner) for pure logic; Jest-Lua via the Open Cloud Luau Execution flow as one command, with limits, scopes and env-var key; Studio manual fallback only when no key; test experience separation.
- Security: all items above, including Server Authority decision guidance, network ownership, anti-cheat realism, secrets, text, supply chain.
- Data: ProfileStore default, budgets, schema-version guard against old servers, MemoryStore, RTBF templates.
- Monetisation: ProcessReceipt, game passes, paid random items + PolicyService, maturity questionnaire.
- Release: Open Cloud publish endpoint + limits, version tagging/rollback, restartServers + ServerRestartScheduled, BindToClose 30 s.
- References section, last verified 2026-10-06.

## Deliberately NOT added
- **Specific networking libraries as defaults** (Blink/Zap/ByteNet): they're maintained, but they're an optimisation for measured bandwidth problems. Mentioned only as "add when".
- **A recommended UI framework**: React-lua's last release was Dec 2024, Fusion is still 0.3-beta, Vide is active. None is a clear standard, so it's left as an ADR choice and only for complex UI.
- **pesde as default**: Wally remains where Jest-Lua and ProfileStore publish. pesde gets one line, for the Lune+Roblox sharing case only.
- **A full PolicyService field list**: only the fields tied to features small games actually ship (paid random items, trading).
- **Maturity label/age-band details**: they change often. The pack says "complete it, retake on change, label decides who can join".
- **Analytics (AnalyticsService), Input Action System beyond Server Authority, EditableMesh, ads, subscriptions**: feature-specific, and the architect can research them when in scope.
- **Exact rate-limit numbers as mandatory**: Roblox's 5-burst/2-s bucket is cited as an example, not a rule.
- **Custom anti-cheat recipes**: deliberately steered away. The docs themselves warn heuristics flag innocent players.

## Proposals for files I don't own
1. **agents/test-engineer.md** (contract-adjacent; owner to decide): the orchestrator's Stage 6 step 6 expects the test-engineer to report `manual-verification-needed`, but the return block has no field for it (STATUS is `done | blocked`). Suggest adding `MANUAL STEPS: <none | list>` or allowing `STATUS: done | blocked | manual-verification-needed`. This is a contract change, so I'm proposing it, not applying it.
2. **agents/architect.md**: for Roblox projects, the ADR set should explicitly include (a) source of truth (Rojo vs Script Sync), (b) Server Authority yes/no, (c) data library (ProfileStore vs custom) and (d) test runner/cloud-test setup. A generic sentence like "decisions the stack pack marks as ADR choices must each get an ADR" would cover every pack.
3. **agents/threat-modeler.md / security-auditor.md**: when the stack is luau, the checklist should include RTBF/erasure coverage, policy gating for paid random items, and the old-server schema guard. These are compliance and data-integrity threats, not only exploit threats. A generic line is enough: "cover the pack's Data and Monetisation & compliance subsections, not only Security".
4. **skills/ship/SKILL.md**: Stage 0 could ask, for luau, "Do you have (or want) an Open Cloud API key for a test experience?" If yes, engine tests become automated instead of manual. Record it in `00-brief.md`. The env var is `ROBLOX_API_KEY`.
5. **planner.md**: the first (scaffolding) task for a Rojo project should include `rokit.toml`, `selene.toml`, `stylua.toml`, `.luaurc`, the Lune test runner and, if a key exists, the `test-cloud` script, so later tasks have a working TEST COMMAND.
