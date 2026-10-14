# Changelog

All notable changes to devpipe. Format: [Keep a Changelog](https://keepachangelog.com/). Versioning: SemVer. Bump `plugins/devpipe/.claude-plugin/plugin.json` on every release, or installed copies won't update.

## [Unreleased]

## [0.6.0] - 2026-10-14
**Results first.** In real use the pipeline spent most of its time and usage passing documents between agents. One M365 admin script ran for five days without a usable result, and runs hit usage limits before producing anything. The agents stay exactly as comprehensive; what changed is when they're called.

### Changed
- **`/devpipe:ship` is now results-first.** The main session builds slice by slice from a one-page plan the human approves, and slice 1 is something runnable, visible or playable (for admin automation, a read-only `-WhatIf` run against real data). Before planning it assesses size and risk, then picks checkpoints to match:
  - low risk: its own tests only
  - medium: independent code review on the risky slices
  - high (money, economy, auth, secrets, personal data, tenant-wide writes, LLM tools): review plus a scoped security audit, with an architect or threat-modeler consult only when the design itself is in question
  - visual, UX and game-feel slices: **the human** checks them, because agents can't see the screen
  - risk is re-assessed during the build, and every slice ends committed and working, so running out of usage still leaves a working build
- **The previous orchestrator is now `/devpipe:full`**, unchanged, for big or high-stakes projects
- Consulted agents (code-reviewer, security-auditor, architect, threat-modeler, debugger) have a lean-mode note: answer the specific brief briefly, without the full document set

## [0.5.0] - 2026-10-12
### Added
- **OpenAI Codex support** from the same repo. `maintenance/Build-CodexPlugin.ps1` generates a Codex edition from the Claude Code sources, so there's still one source of truth:
  - the 12 agents as Codex custom agents (`devpipe_*`), with models, reasoning effort and sandbox mapped via `maintenance/codex-map.json`
  - `ship` and `new-agent` with a Codex translation preamble (`spawn_agent`/`wait_agent`, `send_input` for warm agents, `request_user_input` or a numbered menu for gates)
  - a new `install-agents` skill that copies the agents to `~/.codex/agents/devpipe/` (Codex plugins can't ship agents), also set as the plugin's onboarding skill
  - `.codex-plugin/plugin.json`, which points Codex at the generated skills; Claude Code is unaffected
- The Codex `ship` checks the installed agents against the plugin version and reinstalls them after an upgrade
- The reviewer and auditor run read-only in Codex and return their reports for the orchestrator to save; the orchestrator checks `git status` after them
- CI fails if the Codex edition is stale; the Codex research is saved in `docs/audits/2026-10/codex-*.md`

## [0.4.0] - 2026-10-12
Speed. After real use, every step was taking far too long. The causes were cold starts (each agent re-read everything), slow document writing and repeated test runs.

### Changed
- **Warm build agents**: the orchestrator keeps one test-engineer, coder and code-reviewer per milestone and sends later tasks to them with SendMessage, so what they've read and their prompt cache carry over (1-hour cache TTL on those three). It falls back to fresh agents per task if SendMessage isn't available. A fresh coder starts after a debugger escalation.
- **Explicit `effort` on every agent**: `high` only for architect, threat-modeler, debugger and security-auditor; `medium` for the rest
- **product-analyst and scope-guardian on Sonnet** (human-gated drafting); Opus kept where nothing checks the output before it cascades
- **Character budgets for every document**: requirements ≤6k/12k, scope ≤5k, threats ≤4k/10k/15k by risk tier, audit ~8k, clean reviews ~1.5k (architecture already capped in 0.3.1)
- **Fewer test runs**: the reviewer trusts the orchestrator's verified results and doesn't re-run the full suite; the test-engineer runs the full suite only when shared test code changed
- **Fewer web lookups**: the architect and threat-modeler trust stack packs verified within 90 days
- **Bigger tasks with a per-task Context line**: the planner targets 1-3 / 3-8 / 8-15 tasks per tier and quotes each task's contracts and SRs, so build agents don't read whole design docs
- **Small tier**: low-risk tasks get one combined review at the end instead of one per task; security-relevant tasks keep per-task review
- **Timestamps** for each stage and task in `STATE.md`, to measure where the time goes

### Added
- CI check that every agent sets an explicit `effort`

## [0.3.1] - 2026-10-06
### Changed
- **Architect writes much less**: hard size budgets per tier (small ≤ 4k, medium ≤ 12k, large ≤ 20k characters), sections that depend on the tier, terse tables over prose, and cheap choices recorded as one-line table entries instead of ADRs (0-2 ADRs on medium). The first eval run found 38-46k-character documents, which every later agent then has to read.
- Agent evals default to 1 run per case (manual and PR-label runs). Use 2-3 when tuning rubrics.
- README explains subscription usage vs API billing.

### Added
- Deterministic size-budget graders on both architect eval cases

## [0.3.0] - 2026-10-06
Self-maintenance: the repo now tests the agents and keeps the stack packs current.

### Added
- **Agent evals** (`plugins/devpipe/evals/`, 7 cases for `claude plugin eval`): architect (Roblox server authority and proportionality; M365 offboarding design), threat-modeler (over-privileged Graph app), scope-guardian (feature creep), code-reviewer (rejects a weakened security test; approves a clean change), security-auditor (secret in git history; never echoes the secret)
- **Monthly version check** (`maintenance/Check-StackVersions.ps1` + `versions.json`, ~50 tracked tools and runtimes): deterministic, opens one `version-drift` issue
- **Quarterly guidance review** workflow: Claude re-verifies the packs against primary sources and opens a PR. The web-reading job is read-only; a separate non-AI job opens the PR.
- **CI**: `claude plugin validate --strict` and Pester suites for the version-check logic, plugin structure contracts and eval-case format
- Dependabot for SHA-pinned GitHub Actions, with a 7-day cooldown

### Fixed
- README listed scope-guardian on Sonnet (it moved to Opus in 0.2.0)

## [0.2.0] - 2026-10-06
Specialist-grade audit of every agent, skill and stack pack against current vendor and standards-body guidance, then an independent fact-check of the claims.

### Added
- `stacks/microsoft-graph.md`: a cross-language Graph / Entra / M365 pack covering auth choice by context, least privilege with `PERMISSIONS.md`, Exchange RBAC for Applications, throttling, batching, paging, delta queries, change notifications and SDK choices
- Orchestrator **triage**: the trivial / small / medium / large tiers decide which stages run; risky work moves up a tier
- The orchestrator re-runs the tests itself (red before code, green after, full suite on approval) and checks for test tampering and out-of-scope edits
- Architect: a client-vs-server responsibility table, API design rules, rules for calling external APIs, a proportionality table, failure modes, verified versions and MADR 4 ADRs
- Threat modeler: Manifesto four questions, risk tiers, STRIDE per interaction, LINDDUN, LLM/agent threats, ASVS 5.0 baseline, privacy triggers
- Security auditor: a structured method (attack surface, SR bypass paths, source-to-sink tracing, a permissions table per role, dependency reachability, secrets in git history), secret redaction and an evidence standard
- Stack packs: use-case/shape tables, a "what you don't need" guide, and dated `## References` sections
- Native `PowerShell` tool for every agent that can run shell commands

### Changed
- scope-guardian moved to Opus: its mistakes cascade and Gate A only shows a summary
- All stack packs rewritten to the 2026-10 baseline: Python 3.14, uv 0.12, Ruff 0.16, Node 24/26 LTS, TS 7 caveats, pnpm 12, PS 7.6 LTS, Pester 6, Rokit, Rojo 7.7, ProfileStore, Open Cloud test execution

### Fixed
- The test-engineer never emitted the `manual-verification-needed` signal the orchestrator routes on
- The security auditor could copy secret values into its committed report
- Agent descriptions referred to stage numbers that didn't match the orchestrator

## [0.1.0] - 2026-10-06
- Initial pipeline: 12 agents, `/devpipe:ship`, `/devpipe:new-agent`, stack packs for Luau, TypeScript, Python and PowerShell
