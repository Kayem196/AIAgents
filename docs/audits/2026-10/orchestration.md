# Audit: orchestration (ship, new-agent, agent-smith, README)

Files owned and edited:
- `plugins/devpipe/skills/ship/SKILL.md` (129 → 155 lines, ~16 KB ≈ 4k tokens)
- `plugins/devpipe/skills/new-agent/SKILL.md` (20 → 21 lines)
- `plugins/devpipe/agents/agent-smith.md` (37 → 56 lines)
- `README.md` (82 → 102 lines)

## Sources consulted
- Subagents (frontmatter, fork mode / background, plugin restrictions, memory, isolation, nesting, file watching): https://code.claude.com/docs/en/sub-agents
- Skills (frontmatter, `${CLAUDE_SKILL_DIR}`, compaction re-attach budget, 500-line guidance): https://code.claude.com/docs/en/skills
- Plugin manifest (`version` pinning, env vars): https://code.claude.com/docs/en/plugins-reference
- Plugin CLI (`claude plugin install/update/validate`, `/plugin …`, `/reload-plugins`, `--plugin-dir`): https://code.claude.com/docs/en/plugins/cli-reference
- Plugin loading (local-path marketplaces load in place; version computation): https://code.claude.com/docs/en/plugins/loading
- Worktrees (subagent `isolation: worktree` base branch): https://code.claude.com/docs/en/worktrees
- Model config (effort levels per model, defaults, alias resolution): https://code.claude.com/docs/en/model-config
- Tools reference (PowerShell tool separate from Bash on Windows): https://code.claude.com/docs/en/tools-reference
- Claude Code best practices (verification, "describe the diff in one sentence → skip the plan", adversarial review, reviewer over-flagging): https://code.claude.com/docs/en/best-practices
- Building effective agents (start simple, routing, stopping conditions, ground truth from environment): https://www.anthropic.com/engineering/building-effective-agents
- Multi-agent research system (~15x tokens vs chat; poor fit for tightly coupled coding; scale effort to complexity; brief = objective/output/tools/boundaries; artifacts on disk; resumability): https://www.anthropic.com/engineering/multi-agent-research-system
- Effective context engineering (right altitude, minimal high-signal tokens, just-in-time retrieval, condensed subagent returns, canonical examples): https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents
- Writing tools for agents (describe like to a new hire, high-signal returns): https://www.anthropic.com/engineering/writing-tools-for-agents
- Prompting best practices (context/motivation, dial back "CRITICAL/MUST", hardcoding-to-tests, subagent overuse, state tracking): https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices
- Prompting Opus 5.5 (default effort `medium`; reserve `xhigh`/`max` for measured gains; text-only end of turn is a report, not proof of completion): https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5
- Prompting Fable 5 ("audit each progress claim against a tool result"; fresh-context verifiers beat self-critique; older skills often too prescriptive): https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5
- Microsoft Graph SDK overview (package names for detection notes): https://learn.microsoft.com/graph/sdks/sdks-overview

## Findings

### Wrong / outdated
1. **"Run one agent at a time" had no waiting rule.** In interactive sessions fork mode is on by default and *all* subagents, named ones included, run in the background; Claude can't request foreground and the result arrives as a later notification (sub-agents doc, "Fork mode"). An orchestrator that doesn't explicitly wait can proceed on an imagined result. Fixed: explicit "wait for that result; never predict it".
2. **Orchestrator could lose its instructions on long runs.** After auto-compaction only the first 5,000 tokens of each invoked skill are re-attached, from a shared 25k budget (skills doc, "Compaction"). The old file was under that, but growing it would silently truncate routing rules. Fixed: kept the file at ~4k tokens, routing rules near the top, plus "after compaction re-read `${CLAUDE_SKILL_DIR}/SKILL.md` and STATE.md".
3. **README update path was misleading.** For a marketplace added from a local path, the plugin loads in place, so edits apply at the next session or `/reload-plugins`, and `marketplace update` isn't needed. For a git-hosted marketplace, `"version": "0.1.0"` in plugin.json **pins** every machine to the cached copy until the string changes (plugin-loading doc, "Versions and updates"). The old README said "marketplace update, then restart", which does nothing while the version is pinned. Fixed in README and new-agent.
4. **new-agent said project agents need "the next session (or /agents)".** Current behaviour: `.claude/agents/` is watched and new files are used within seconds, with no restart, unless the directory didn't exist at session start. Fixed.
5. **Install commands verified correct:** `claude --plugin-dir`, `claude plugin marketplace add <path|owner/repo|git-url>`, `claude plugin install devpipe@devpipe-marketplace`, `claude plugin marketplace update <name>`. Added `claude plugin update`, `claude plugin validate`, `/plugin marketplace add`, `/plugin install`, `/reload-plugins`.

### Missing
6. **No proportionality.** Every non-`quick` request ran 8 stages and 3 gates; `quick` was the only alternative. Anthropic's guidance is to start simple and add agents only when it pays off ("building effective agents"); multi-agent runs cost ~15x a chat and fit tightly coupled coding poorly (multi-agent research post); and "if you could describe the diff in one sentence, skip the plan" (best practices). Added a **triage step** with four tiers (trivial / small / medium / large), an explicit stage list per tier, "go up a tier" rules for auth/secrets/money/persistence/player economy/tenant-wide Graph writes, a cost estimate shown to the human, and `full` alongside `quick` to skip triage.
7. **No orchestrator-side verification.** Every pass/fail fact came from agent self-reports; the reviewer was the only check, and a rubber-stamping reviewer had nothing behind it. Best practices: "give Claude a check it can run", "have Claude show evidence rather than asserting success". Fable 5 guidance: audit claims against tool results. Added cheap checks: run the test command after test-engineer (must fail: catches tests that pin nothing), after coder (must pass: catches false "pass" claims, without spending a reviewer call), and the full suite after APPROVED (catches rubber-stamping and regressions); `git hash-object` fingerprints to catch the coder editing tests; `git status --porcelain` against the task's Files line to catch scope drift; grep the review file for each SR-xx the task claims. Output is kept to exit code plus the last ~30 lines to protect orchestrator context.
8. **Reviewer over-flagging not addressed.** Best practices warns that a reviewer told to find gaps will always find some, which drives over-engineering. The reviewer brief now says to block only on correctness, acceptance criteria, SR-xx enforcement or contract breaks, and to treat deferred-scope additions as must-fix (scope drift).
9. **No handling for partial or malformed agent output.** `maxTurns` returns partial output that can be resumed via SendMessage. Added: one SendMessage to finish and emit the return block, then treat as `blocked`.
10. **No global loop protection.** Per-loop caps existed but nothing caught a systematically bad plan. Added a caps summary and a **circuit breaker** (two consecutive human escalations, or a third of tasks needing the debugger → offer `from plan` / `from architecture`). Review-round counters are now kept in STATE so `resume` doesn't reset them.
11. **Briefs lacked a fixed shape.** The multi-agent post identifies objective, output format, tools/sources and boundaries as the four things a worker brief needs. Added a brief template with Tier, Goal, Read, Write, Boundaries and Human input. The Tier line tells existing agents to scale depth ("document only the delta") without changing their files.
12. **microsoft-graph pack not wired in.** Added it to the pack list as a *platform* pack layered on a language pack, with detection signals for PowerShell (`Microsoft.Graph*`, `Connect-MgGraph`, `*-Mg*`, ExchangeOnlineManagement, PnP.PowerShell), Python (`msgraph-sdk`, `msgraph-beta-sdk`, `azure-identity`, `msal`), TypeScript (`@microsoft/microsoft-graph-client`, `@microsoft/msgraph-sdk*`, `@azure/identity`, `@azure/msal-node`) and raw `graph.microsoft.com` calls. Tenant-wide write permissions bump the tier.
13. **agent-smith didn't encode current subagent guidance.** Added: descriptions as routing text, kept short (shared description budget); tool rules, including that `Bash` can't be scoped read-only in frontmatter and that Windows has a separate `PowerShell` tool; optional `effort`/`maxTurns` with when to use them; plugin agents ignore `hooks`/`mcpServers`/`permissionMode`; no `isolation: worktree` for pipeline agents; reasons instead of all-caps rules (prompting best practices); one canonical example over exhaustive rules (context engineering); an "evidence" section; a stack-pack size budget; and a reminder to wire new packs into ship.

### Over-engineered
14. **Gates on medium work.** Three gates for a feature in an existing codebase is more interruption than value. Medium now has one combined design gate (Gate B, led by the requirements summary). Gate C runs on small only when something is open.
15. **Threat model and full docs on every run.** Medium skips the threat model when the architecture shows no new or changed trust boundary (recorded in STATE), and docs-writer updates only what changed. Small skips docs unless setup or usage changed.

## Changes applied (summary)
- ship: triage + tiers, `full` mode, brief template, background-wait rule, compaction recovery, red/green/full-suite verification, test-file fingerprint and scope-drift checks, SR grep on reviews, reviewer anti-over-flagging brief, partial-output handling, caps summary, circuit breaker, counters in STATE, microsoft-graph detection and layering, tier-aware audit/docs/gates.
- new-agent: self-contained brief, over-privilege check, correct loading and update instructions (watcher, `/reload-plugins`, `claude plugin validate`, version bump for git installs), tier note for new stages.
- agent-smith: rewritten to current subagent and prompting guidance (see finding 13).
- README: tiers table, verification and bounded-loops bullets, verified install/update commands, microsoft-graph in layout, honest cost note.

## Deliberately not added
- **`isolation: worktree` for the coder.** Subagent worktrees branch from the repo's *default branch* unless the user sets `worktree.baseRef: "head"`, so the coder wouldn't see the test-engineer's uncommitted tests. Changes also land on a separate branch that needs merging. A sequential pipeline gets nothing from it.
- **Agent `memory`.** `docs/pipeline/` already acts as project memory. `memory: user` on reviewer/debugger could carry lessons between projects, but it risks leaking work-tenant details into personal projects and building up stale notes. Worth a trial later on the code-reviewer only.
- **Preloading the stack pack via `skills:`.** The stack pack is a per-project copy with overrides; a plugin skill can't carry those, and skills with `disable-model-invocation` can't be preloaded.
- **Section-only reads of stack.md.** The Read tool reads by line range, so section reads cost extra tool calls to save about 2-4k tokens. Instead: keep packs ≤ ~80 lines (agent-smith budget), add nothing but packs and overrides to stack.md, and put overrides first. Revisit if a project layers three or more packs.
- **Hooks (SubagentStop return-block validation, Stop-hook test gate).** Plugin-level `hooks/hooks.json` would work (only frontmatter hooks are ignored), but cross-platform scripts are maintenance cost for a one-person setup. The orchestrator checks cover the same failure modes.
- **Parallel subagents / agent teams / workflows.** Agents share one working tree, and coding tasks are tightly coupled, which the multi-agent post names as a poor fit.
- **Skill-level `model`/`effort` on ship.** Routing runs on whatever the user's session model is, and overriding it would also change the human-facing gate conversations.
- **Per-invocation model downshifting** (e.g. planner on Sonnet for small work). Skipping stages already saves most of the cost, and quality at the plan stage cascades.

## Proposals for other files (not edited)
1. **Add `PowerShell` to `tools:`** for every agent that has `Bash` (test-engineer, coder, code-reviewer, debugger, security-auditor, docs-writer, architect). On Windows it's a separate tool, and the owner's PowerShell/Pester work runs there.
2. **`effort` frontmatter** (Opus 5.5 defaults to `medium`, which per Anthropic matches Opus 5 at `high`): `effort: high` for threat-modeler, security-auditor and debugger (security and root cause are where depth pays). Leave the rest at the default, and consider `low` for docs-writer and scope-guardian. Don't use `xhigh`/`max` without a measured gain.
3. **`maxTurns` safety caps** (the orchestrator now resumes partial output): e.g. coder 60, test-engineer 40, code-reviewer 40, debugger 80, security-auditor 80, others 30. Tune after a few runs.
4. **Tier awareness in agents.** One line in product-analyst, architect, threat-modeler, planner and docs-writer: "If the brief says the tier is small or medium, write only what this change needs and mark unchanged sections 'unchanged'." The briefs already say this; a line in the agent makes it stick.
5. **Coder: trivial mode.** Accept a brief with no task entry (`TASK: trivial`) and treat the brief's change description as the spec. This needs no contract change; a sentence in Inputs is enough.
6. **Test-engineer: green-before-implementation.** Say that for refactor or scaffolding tasks it should state in RESULT that passing is expected, so the orchestrator's red check doesn't bounce it.
7. **Code-reviewer contract (optional):** add `TESTS RUN: <command> → <pass/fail counts>` to the return block, so a review without a test run is visible in the block itself. The orchestrator works without it, so this is optional.
8. **Evidence line in coder/debugger/security-auditor bodies:** "Base every claim in your return block on a command you ran in this session; if something wasn't run, say so." Per the Fable 5 guidance, this nearly eliminated fabricated status reports.
9. **plugin.json:** bump `version` on every pushed change, or remove it so git installs track the commit SHA. Update `description` and `keywords` to mention the microsoft-graph pack and tiered sizing. Same for the marketplace.json entry description.
10. **Stack packs:** keep each one ≤ ~80 lines. The new `microsoft-graph.md` should open by saying it layers on a language pack, and its Detect section should match the signals listed in ship's Stage 0.
11. **Agent descriptions** still say "Pipeline stage 9/10" (security-auditor, docs-writer), which no longer matches the stage numbering. Use stage names instead of numbers.
