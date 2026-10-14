# devpipe: working on this repo

This repo is **devpipe**, a Claude Code plugin (plus its own marketplace) that gives the owner a structured, multi-agent way to build apps, software and games in Roblox/Luau, TypeScript, Python and PowerShell (+ Microsoft Graph), instead of one model session doing everything. **Read `docs/CONTEXT.md` before any non-trivial change**: it holds the goals, the design rationale, the decision log and the open roadmap.

## Layout
- `plugins/devpipe/agents/*.md`: 12 specialist subagents (frontmatter: name, description, tools, model, color)
- `plugins/devpipe/skills/ship/SKILL.md`: **the default, results-first orchestrator** (`/devpipe:ship`). The main session builds slice by slice from a one-page plan; it assesses size and risk and consults specialists only at the checkpoints the risk justifies; humans check visuals and feel.
- `plugins/devpipe/skills/full/SKILL.md`: the heavyweight pipeline (`/devpipe:full`). Every stage is a specialist, with tiers, gates and per-task review. Opt-in for big or high-stakes work.
- `plugins/devpipe/skills/new-agent/SKILL.md`: agent factory, using `agents/agent-smith.md`
- `plugins/devpipe/stacks/*.md`: stack packs (luau, typescript, python, powershell, microsoft-graph). Copied into each project as `docs/pipeline/stack.md`.
- `plugins/devpipe/evals/`: behavioural eval cases (`claude plugin eval`)
- `maintenance/`: version/EOL checker + `versions.json`, the quarterly-review prompt (`REVIEW.md`), Pester tests
- `docs/audits/`: dated audit and fact-check reports (sources behind the pack claims)
- `.github/workflows/`: CI, monthly version check, agent evals, quarterly review

## Codex edition (generated, never hand-edit)
- `plugins/devpipe/codex/` and `plugins/devpipe/.codex-plugin/plugin.json` are **generated** by `pwsh ./maintenance/Build-CodexPlugin.ps1` from the Claude sources (`agents/*.md`, `skills/*/SKILL.md`, `.claude-plugin/plugin.json`) and `maintenance/codex-map.json` (model, effort and sandbox mapping).
- After changing any agent, skill or the version, **re-run the generator and commit its output**. CI runs it with `-Check` and fails if it's stale.
- Codex can't load agents from plugins, so the `install-agents` skill copies them to `~/.codex/agents/devpipe/`. The Codex `ship` checks the installed `.version` against the plugin version and reinstalls them when they're out of date.
- Codex specifics (tool names, sandbox modes, known bugs) are in `docs/audits/2026-10/codex-*.md`. Re-verify them when Codex changes, since its multi-agent features are young and moving fast.

## Contracts: don't break these without updating every consumer
- **Agent return blocks** (the fenced block at the end of each agent, first line `STATUS:` or `VERDICT:`): the orchestrator routes on these exact fields. The coder's `BLOCKER:` prefixes are `test-wrong:`, `contract:` and `stuck:`.
- **Artifact paths** under a project's `docs/pipeline/` (00-brief … 07-release-checklist, `reviews/`, `decisions/`) and the **ID schemes** `US-`, `AC-`, `TH-`, `SR-`, `T-`, `SEC-`, `ADR-`.
- Stack packs keep their `##` headings (Detect, Project layout, Tooling, Conventions, Testing, Security…, Release, Common pitfalls, References) and a `Last verified YYYY-MM-DD` line.
- The orchestrator lists every pack on its `Packs:` line, and every `devpipe:<agent>` it names must exist (CI checks both).

## Constraints
- **Size budgets.** `ship/SKILL.md` < ~19k characters (only ~5k tokens of a skill survive context compaction). Stack packs ≤ 230 lines (CI fails at 260), because every agent reads them in full. Agent files ≈ ≤ 170 lines. The architect's own output is budgeted per tier.
- **Proportionality is the design principle.** Guidance is "default + when to deviate", sized for a solo developer. Don't add checklists, ceremony or enterprise patterns without a concrete trigger. Over-engineering counts as a failure.
- **Least privilege.** The reviewer and auditor never get `Edit`. Plugin agents can't use the `hooks`, `mcpServers` or `permissionMode` frontmatter (ignored for plugins; CI rejects them).
- **Models and effort.** Opus where judgement matters and mistakes cascade without a human checkpoint (architect, threat-modeler, planner, code-reviewer, debugger, security-auditor, agent-smith). Sonnet for drafting that a human gate checks (product-analyst, scope-guardian) and for specified execution (test-engineer, coder, docs-writer). Every agent sets an explicit `effort` (`high` only for architect, threat-modeler, debugger and security-auditor; `medium` elsewhere), because unset effort may inherit a slow session default. CI enforces that `effort` is set.
- **Results first is the product.** The user's experience with the document-relay pipeline: 5 days on an M365 script with no result, and usage gone before anything worked. `/devpipe:ship` must deliver a working slice early, decide rigour per piece of work (risk × size × who can check it), and never route simple work through every agent. Keep the agents themselves comprehensive; change *when* they're used, not what they know.
- **Speed is a design constraint.** The user found v0.3 far too slow. Don't add stages, agent hops, full-suite test runs, web lookups or document length without a concrete reason. The build loop keeps test-engineer, coder and code-reviewer **warm** (SendMessage to the same agent per milestone, 1h `experimental.cacheTtl`). Every document has a character budget.
- **Facts must be current and sourced.** Verify versions, deprecations and vendor guidance against primary sources (vendor docs, release notes, standards bodies) before writing them into a pack; never from memory. Update the pack's References and "Last verified" date.
- **Prompt style.** Explain *why* behind rules instead of shouting; keep prompts focused; rewrite rather than append.

## Test and release
- Free checks: `claude plugin validate . --strict && claude plugin validate plugins/devpipe --strict`, plus `pwsh -c "Invoke-Pester maintenance/tests"` (needs Pester 5+). Run them before every commit.
- Versions: `pwsh ./maintenance/Check-StackVersions.ps1`. After updating a pack, re-baseline with `-UpdateBaseline`.
- Behaviour: after changing an agent, run only that agent's eval cases. Locally: `claude plugin eval plugins/devpipe --scaffold --ablation none --runs 1 --allow-tools Write Edit Bash --case "<agent>-*"`. Or use GitHub Actions → Agent evals with `case`. Evals use real model calls (subscription usage); don't run the full suite casually.
- **Every release:** bump `version` in `plugins/devpipe/.claude-plugin/plugin.json` (otherwise installed copies never update), re-run `maintenance/Build-CodexPlugin.ps1` (it copies the version into the Codex edition), add a `CHANGELOG.md` entry, push. Codex users then run `codex plugin marketplace upgrade devpipe-marketplace`. Then on each machine: `claude plugin marketplace update devpipe-marketplace`.
- Commit as the owner's personal GitHub identity (Kayem196). End commit messages with the Co-Authored-By line when Claude authored the change.
