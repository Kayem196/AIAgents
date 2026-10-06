# Stack pack: Roblox / Luau

## Detect
- **Rojo project**: `default.project.json` / `*.project.json`, plus usually `rokit.toml` (legacy: `aftman.toml`, `foreman.toml`), `wally.toml`, `selene.toml`, `stylua.toml`, `.luaurc`, `*.luau`.
- **Studio Script Sync**: `.luau` files mirroring Studio folders with no project file. Code is in git; everything else lives only in the place. Ask which is the source of truth.
- **roblox-ts**: `tsconfig.json` + `@rbxts/*`. The platform rules here (Security, Data, Monetisation, Release) still apply. The Luau tooling and testing sections don't.

## Project layout
Pick the source of truth in an ADR:
- **Rojo (default)**: the repo is the truth for code and for any instances you model as files. It gives you CI builds, packages, review and tests. Cost: no Team Create. To convert an existing place, use `rojo syncback` (Rojo 7.7+).
- **Studio Script Sync**: use it when builders work in Team Create and only scripts need to be in git. You can't build a place file in CI, so engine tests run against the published test place.
```
src/
  server/         → ServerScriptService                 (one bootstrap Script + server modules)
  client/         → StarterPlayer.StarterPlayerScripts  (one bootstrap LocalScript + client modules)
  shared/         → ReplicatedStorage.Shared            (both sides; exploiters can read every line)
  serverStorage/  → ServerStorage                       (server-only modules/assets)
default.project.json   production tree
test.project.json      production tree + dev Packages + tests (only once engine tests exist)
```
- `Foo.server.luau` = Script, `Foo.client.luau` = LocalScript, `Foo.luau` = ModuleScript. `init.luau` turns a folder into a module.
- **No framework.** Knit is archived by its author, and nothing has replaced it as a standard. Each side gets one bootstrap script that requires its service modules and calls `init()` and then `start()` on each, in an explicit order. That is all the "framework" most games need.
- **Pure logic** (damage maths, inventory rules, economy, state machines) goes in modules that never touch `game` or Instances and use **string requires** (`require("./Inventory")`, supported in Roblox and Lune). That lets them run under Lune unchanged.

## Tooling
Pin every tool in `rokit.toml` with **Rokit**. Aftman's maintainer has left Roblox work and Foreman is aimed at Roblox's internal use. Rokit reads both manifests, so migration is `rokit init` + `rokit add`.

| Tool | Use | Version floor (2026-10) |
|---|---|---|
| Rojo | build/sync; `rojo sourcemap` feeds luau-lsp | 7.7.x (websockets, syncback) |
| luau-lsp | editor; `luau-lsp analyze` = type check + lint in CI (pass Rojo sourcemap + Roblox definitions) | 1.70+ |
| Selene (`std = "roblox"`) | lints Luau doesn't | ≥0.31 (`const`), 0.32 (`if const`) |
| StyLua | format (`stylua --check src`) | ≥2.5 (`const`) |
| Wally | packages (Jest-Lua, ProfileStore, RbxUtil publish here) | 0.3.2 (stable, slow-moving) |
| Lune | pure-logic tests and build/deploy scripts (`@lune/net`, `@lune/fs`, `@lune/process`) | 0.10.x |

- New syntax (`const`, `f<<T>>()` explicit instantiation, `if const`) crashes older Selene/StyLua parsers. Upgrade the toolchain together, and don't use syntax until every pinned tool supports it.
- Use **pesde** instead of Wally only if packages must be shared between Lune and Roblox.
- **Type solver**: the new solver is GA for nonstrict/nocheck (Nov 2025). Strict mode stays opt-in during 2026 and the legacy solver is slated for removal. **New project**: turn on Studio `Workspace.UseNewLuauTypeSolver = Enabled` and luau-lsp `fflags.enableNewSolver`, so the editor, CI and Studio report the same errors. **Existing strict codebase**: keep the current solver until a planned migration task proves the switch.
- The architect records exact versions in an ADR.

## Conventions
- **`--!strict` at the top of every file.** Export types for module APIs (`export type`). At remote boundaries, take `unknown` and narrow it by validating. Never take `any`. Use `const` for bindings that are never reassigned (once the toolchain allows).
- Use `game:GetService("X")`, never `game.X`. Use the `task` library (`task.wait/spawn/defer/delay`), never `wait`/`spawn`/`delay`.
- **Lifecycle**: put every connection, thread and instance a feature creates into a cleanup object (RbxUtil **Trove**, or a 20-line janitor of your own) and clean it up on teardown or `PlayerRemoving`. Leaked connections and per-player tables are the #1 server memory leak. `CharacterAdded` fires on every respawn, so bind per-character state there.
- **Remotes**: define them all in one module whose names match the `03-architecture.md` contract exactly. Use one remote per intent; never a generic `Action(name, ...)` dispatcher. The server creates them (or Rojo models them) before clients use them.
  - `RemoteEvent` is the default: reliable and ordered.
  - `UnreliableRemoteEvent` is for high-frequency data that the next message replaces (aim direction, cosmetic VFX). Payload ≤1,000 bytes, may drop or reorder. Never use it for state, currency or purchases.
  - `RemoteFunction` is for client→server calls only, when the client genuinely needs a reply. **Never `InvokeClient`**: the server yields forever if the client never answers.
  - Payloads can't carry functions, metatables, mixed or `nil`-holed arrays, or server-only Instances. Non-string keys become strings.
- **StreamingEnabled** is the default for new places; leave it on. Client code must not assume any Workspace instance exists: use `WaitForChild` with a timeout, or set `ModelStreamingMode = Atomic` on models that must arrive whole. Use `Persistent` sparingly, because it costs memory on every client.
- **Data stores sit behind one module** (or ProfileStore). No other code calls `DataStoreService`, so tests can swap in a fake.

### What scale needs what
| Concern | Solo / small game: do this | Add only when |
|---|---|---|
| Player data | ProfileStore, one profile per player | custom store only if ProfileStore's model doesn't fit (e.g. shared guild data, which uses `UpdateAsync` + MemoryStore locks) |
| Netcode | plain remotes + server validation | **Server Authority**: competitive/fast PvP, racing, sports. Decide at architecture time. **Blink/Zap** buffer networking: bandwidth measured as a problem |
| Performance | profile first (MicroProfiler, Script Profiler) | **`--!native`/`@native`** (server only): measured, compute-heavy numeric/`buffer` hot paths. It does nothing for engine-API-heavy code. **Parallel Luau (Actors)**: profiled frame-time cost in *independent* work (many NPCs, raycast batches, procgen). You can't `require` in a parallel phase, and most DataModel writes need `task.synchronize()` |
| UI | Studio-built UI + plain modules | React-lua / Fusion / Vide when UI state is genuinely complex. Pick one, in an ADR |
| Testing | Lune pure-logic tests + manual Studio steps | Jest-Lua via Open Cloud once data, purchases or remote validation carry real risk |
| Cross-server | none | MemoryStore (matchmaking, TTL leaderboards, locks), MessagingService (best-effort broadcast) |

## Testing
Agents can't drive Studio, but they **can** call Open Cloud from a script. Prefer that over manual steps once it's set up.
- **Pure logic (the bulk of tests)**: run with **Lune** (`lune run test`). Lune has no built-in test library, so use a ~50-line `describe/it/expect` runner in `tests/` or a pinned community runner (ADR). This is fast and offline, and needs no credentials. It only works for modules that use string requires and no engine APIs.
- **Engine-dependent** (remote handlers, data wrapper against a fake store, instance behaviour): use **Jest-Lua** (`roblox/jest` + `roblox/jest-globals` 3.20.x as Wally dev-dependencies, `*.spec.luau` under `__tests__/`). **TestEZ is archived; don't start new suites on it.** Ways to run it:
  - **Open Cloud Luau Execution** (stable API): `rojo build test.project.json` → upload to a dedicated *test* experience through the place-publishing API → create a Luau execution task that runs the Jest entry and returns the result → poll it → exit non-zero on failure. Wrap all of that in one command (`lune run test-cloud`) so the TEST COMMAND is a single line. Limits: 5 min per task, 5 task creations/min, 10 unfinished tasks per place. The API key needs `universe-places` write and `universe.place.luau-execution-session` read/write, scoped to the test experience only. It is read from the `ROBLOX_API_KEY` env var and never committed. Reference: `Roblox/place-ci-cd-demo`.
  - **Studio**: run the Jest entry script by hand. If no API key is configured, the test-engineer writes these manual steps and reports `manual-verification-needed`.
- **Never test against production data stores.** Use a fake in unit tests, and a separate test *experience* (data stores are per experience) for cloud runs.
- CI (or the coder's lint step): `stylua --check src`, `selene src`, `luau-lsp analyze …`, then tests.

## Security: the client is hostile
Exploiters run arbitrary code on their own client and can fire any remote, at any rate, with any arguments. Everything that replicates (ReplicatedStorage, ReplicatedFirst, Workspace, PlayerGui, every LocalScript and shared module) can be read by them.
- **Validate every remote argument on the server** with one shared guard module: `typeof` checks; `math.isfinite` for numbers (NaN and ±inf are valid numbers); integer and range checks; string length caps; table shape, key types and size. For Instance arguments, check `typeof == "Instance"`, `IsA`, **and** `IsDescendantOf(expected container)`. Prefer IDs over Instance references. Never let a client name an arbitrary path or Instance for the server to modify.
- **Server authority**: currency, inventory, damage, cooldowns, purchases and reward-bearing positions are decided on the server. The client sends *intent* ("swing at target X"), never *outcome* ("dealt 50 damage"). When the server relays a client-triggered effect to other players, it acts as a gatekeeper, not a relay.
- **Rate-limit per player per remote** with a token bucket (Roblox's example: burst 5, refill 1 token per 2 s). Over the limit, drop the request and log it. Don't kick on one breach.
- **Ownership and plausibility**: players can only act on their own things, and interactions get distance and line-of-sight checks.
- **Physics**: characters and unanchored parts near a player are client-owned, so the client can teleport, fling and noclip. Call `SetNetworkOwner(nil)` on gameplay-critical parts. Add server movement checks (distance over time with latency tolerance and a leaky-bucket accumulator) only where movement earns rewards or decides PvP. Where cheating ruins the core loop, **Server Authority** (`Workspace.AuthorityMode = Server`, full release July 2026) is the real fix. It forces StreamingEnabled, deferred signals, the Input Action System and `RunService:BindToSimulation`, and it is a design commitment that costs a lot to retrofit.
- **Client-side anti-cheat** is telemetry at best. Roblox's engine anti-tamper (Hyperion) is not something you build on, and LocalScript detectors are deleted in seconds. Only ban on server-side evidence, with `Players:BanAsync` (keep a `PrivateReason`; alt-account detection is on unless `ExcludeAltAccounts`).
- **Secrets**: `HttpService:GetSecret` returns an opaque `Secret`. You can't print or concatenate it; use `AddPrefix`/`AddSuffix`. It works only in URLs and headers and only on the domains you allowed. In Studio, it needs local secrets in Experience Settings › Security. Open Cloud API keys never go inside the game. Turn on `HttpEnabled` only if the game makes HTTP calls.
- **Text**: all player-authored text shown to anyone else (names of pets/plots/builds, signs, bios) goes through `TextService:FilterStringAsync` on the server, then `GetNonChatStringForBroadcastAsync` (everyone) or `GetNonChatStringForUserAsync` (one viewer). Roblox removes experiences that skip this. Chat must be **TextChatService** (legacy chat was removed in 2025); don't build a custom chat.
- **Supply chain**: Toolbox models and plugins are the classic backdoor (`require(<assetId>)`, `getfenv`, obfuscated strings). Audit them before inserting, and keep `LoadStringEnabled` off.

### Data
- **Key design**: one key per player with a static pattern (`Player_{UserId}`) in one data store, value ≤4 MB. That pattern is also what right-to-erasure templates need. Pass `userIds` in `DataStoreSetOptions`. Values must be JSON-serialisable, so convert Vector3/CFrame/Instances yourself.
- **Session locking**: use **ProfileStore** (its author no longer supports ProfileService). Any game with trading, gifting or a valuable economy *must* session-lock, or items can be duplicated across servers. ProfileStore also handles caching, autosave and saving on shutdown. It is not meant for leaderboards or global state.
- If you do write a store yourself: `UpdateAsync` for read-modify-write (the callback must not yield; return `nil` to cancel), `pcall` + exponential backoff with jitter, and save on `PlayerRemoving`, `BindToClose` and a periodic interval, never on every change. Budgets per server per minute: `60 + 40×players` reads and writes. There are also experience-wide budgets, 4 MB/min of writes per key, and storage of 500 MB + 1 MB per lifetime user.
- **Schema versioning**: store `schemaVersion`, migrate forward on load, and never delete fields in the same release that stops writing them. After a publish, old servers stay alive until restarted, so **old code must refuse to save data whose `schemaVersion` is newer than it knows** (load read-only or kick). Otherwise it silently strips new fields.
- **MemoryStore** is for ephemeral cross-server state only (32 KB items, TTL ≤45 days, quota 64 KB + 1.2 KB×users). Use OrderedDataStore for persistent leaderboards.
- **Right to erasure** applies as soon as you store anything tied to a user, UserIds included. Set up **RTBF deletion templates** (Creator Hub, ≤100, the exact, case-sensitive `{UserId}` token must appear in the data-store name, scope or key) so Roblox deletes data automatically, and check deletions within 30 days of each request message. UserIds stored *inside other values* (friend lists, trade logs, guild rosters) aren't matched. Keep PII in user-keyed entries, or handle those cases with the erasure webhook + Open Cloud.

### Monetisation & compliance
- **`ProcessReceipt`**: exactly one handler, on the server. Make it **idempotent on `PurchaseId`**: record the ID in the player's saved data (via `UpdateAsync` / the ProfileStore profile) with grant logic that doesn't yield. Return `PurchaseGranted` only after the grant is saved. If the player isn't in this server or their data isn't loaded, return `NotProcessedYet`; Roblox redelivers.
- **Game passes**: check with `UserOwnsGamePassAsync` on join and on `PromptGamePassPurchaseFinished` (server). Never trust a client message saying "I bought it".
- **Paid random items** (loot boxes, paid gacha, including with Robux-bought currency): show every outcome with numeric odds summing to 100%, check `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` on the server, and give restricted players an earnable path or a pre-disclosed fixed order. Paid-item trading is gated on `IsPaidItemTradingAllowed`. Check other policy fields (ads, subscriptions, commerce) only if you use that feature.
- **Maturity & compliance questionnaire**: playability is restricted until it's completed. The resulting label decides which age groups can join. Retake it whenever content changes meaningfully.

## Release
1. Use a **separate test experience**, not just another place, so its data stores are separate. Never develop against live.
2. Build with `rojo build default.project.json -o build.rbxl`. Publish from Studio, or from CI with Open Cloud `POST /universes/v1/{universeId}/places/{placeId}/versions?versionType=Published` (an API key with `universe-places` write, scoped to that one experience, IP-restricted where possible, stored as a CI secret). The API doesn't update SurfaceAppearance, unions (PartOperation), EditableImage/EditableMesh or BaseWrap, so publish from Studio if those changed.
3. Record the returned place version number (tag the git commit, e.g. `place-v123`) and keep the build artifact. Rollback = republish the previous artifact (or restore from Studio version history).
4. Check that any data-schema change follows the versioning rule above *before* publishing.
5. Move players to the new version with Creator Hub "Restart servers for updates" or Open Cloud `POST /cloud/v2/universes/{id}:restartServers`. Handle `game.ServerRestartScheduled` to save and teleport between rounds, and make sure `BindToClose` finishes saving within its ~30 s window.
6. Retake the maturity questionnaire if content changed, then smoke-test the live experience.

## Common pitfalls
- Trusting `LocalScript` checks or client-reported results for anything that matters
- Loops with no yield that freeze the server; heavy work in `Heartbeat`/`RenderStepped`
- `WaitForChild` without a timeout hiding a typo forever; client code assuming streamed instances exist
- Data loss: no `BindToClose`, saving on every change (budget exhaustion), or old servers overwriting new-schema data
- No session lock in a trading game → duplicated items
- Character code that ignores respawn (`CharacterAdded` fires again)
- Pure-logic modules that touch `game` or use instance requires, so they can't be tested in Lune
- Old Selene/StyLua versions failing on new Luau syntax in CI
- Free models or plugins with backdoor scripts
- Over-engineering: Actors, `--!native`, custom netcode or a UI framework added before a profiler or a real need asked for them

## References
Last verified 2026-10-06. Re-check versions and statuses before relying on them.
- Luau new type solver GA: https://devforum.roblox.com/t/general-release-luau%E2%80%99s-new-type-solver/4084991/1
- Luau 2025 runtime recap: https://luau.org/news/2025-12-19-luau-recap-runtime-2025 · `const`: https://create.roblox.com/docs/luau/variables
- require by string: https://create.roblox.com/docs/reference/engine/globals/LuaGlobals
- Native codegen: https://create.roblox.com/docs/luau/native-code-gen · Parallel Luau: https://create.roblox.com/docs/scripting/multithreading
- Rojo releases: https://github.com/rojo-rbx/rojo/releases · Rokit: https://github.com/rojo-rbx/rokit · Script Sync: https://create.roblox.com/docs/scripting/sync
- luau-lsp: https://github.com/JohnnyMorganz/luau-lsp · Selene: https://github.com/Kampfkarren/selene/releases · StyLua: https://github.com/JohnnyMorganz/StyLua/releases · Lune: https://github.com/lune-org/lune
- Jest-Lua: https://github.com/Roblox/jest-roblox · TestEZ (archived): https://github.com/Roblox/testez · Knit (archived): https://github.com/Sleitnick/Knit
- Luau Execution API: https://create.roblox.com/docs/cloud/reference/features/luau-execution · CI demo: https://github.com/Roblox/place-ci-cd-demo
- Remotes: https://create.roblox.com/docs/scripting/events/remote · Client-server boundary: https://create.roblox.com/docs/scripting/security/client-server-boundary · Network ownership: https://create.roblox.com/docs/scripting/security/network-ownership
- Server Authority: https://create.roblox.com/docs/projects/server-authority · https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993
- Streaming: https://create.roblox.com/docs/workspace/streaming · Secrets: https://create.roblox.com/docs/cloud-services/secrets · Text filtering: https://create.roblox.com/docs/ui/text-filtering
- Data store limits: https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits · Best practices: https://create.roblox.com/docs/cloud-services/data-stores/best-practices · ProfileStore: https://github.com/MadStudioRoblox/ProfileStore
- Right to be forgotten: https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten · MemoryStore: https://create.roblox.com/docs/cloud-services/memory-stores
- ProcessReceipt: https://create.roblox.com/docs/reference/engine/classes/MarketplaceService · PolicyService: https://create.roblox.com/docs/reference/engine/classes/PolicyService · Paid random items: https://create.roblox.com/docs/production/monetization/paid-random-items
- Maturity questionnaire: https://create.roblox.com/docs/production/promotion/content-maturity
- Place publishing: https://create.roblox.com/docs/cloud/guides/usage-place-publishing · Restart notifications: https://devforum.roblox.com/t/introducing-restart-notifications/4690885 · Universes API: https://devforum.roblox.com/t/open-cloud-universes-api/2865540
