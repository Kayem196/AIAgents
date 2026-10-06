# Changelog

All notable changes to devpipe. Format: [Keep a Changelog](https://keepachangelog.com/). Versioning: SemVer. Bump `plugins/devpipe/.claude-plugin/plugin.json` on every release, or installed copies won't update.

## [Unreleased]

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
