# devpipe: project context and handover

What this project is for, how it was designed and why, the decisions made, what we learned, and what's next. Written 2026-10-06, at v0.3.1, so development can continue in a new session or on another machine. Keep it current: update the decision log and roadmap when something material changes.

## 1. The goal (in the owner's words, summarised)
- Build an **AI agent pipeline for software engineering**: Roblox games, personal software and tools, and more agents.
- **A dedicated specialist agent for each stage** the owner normally does by hand: planning, scope, architecture, security, coding, and so on.
- Each agent should be **specialist-grade**, the way a senior practitioner at a large global company works, using **current vendor and standards guidance** (Microsoft on Graph, python.org/PyPA, Roblox, OWASP…). But it must **reason practically for the use case**: decide what's necessary versus not, rather than listing everything a senior engineer might mention. For example, an architect must reason about how a backend handles API calls and what belongs in the front end versus the back end.
- **Structure instead of one model session doing everything**: introduce stages, specialists and checkpoints.
- **Practical and cost-conscious.** The owner pushed back hard when it looked expensive or slow (see §6). Daily use must stay proportionate.

Stacks in use: **Roblox/Luau, TypeScript/web, Python, PowerShell**, plus **Microsoft Graph/M365** automation (the owner is an IT admin by day). Conventions from the owner's own work: PowerShell tools ship as a `.ps1` worker plus a double-clickable `.cmd` launcher; state-changing admin automation uses a **Plan/Execute** split.

## 2. Architecture
```
/devpipe:ship "<idea or change>"      orchestrator skill, runs in the MAIN session
  0. Intake + triage → tier: trivial | small | medium | large (+ stack packs, git prefs)
  1. product-analyst  (sonnet) → 01-requirements.md   stories, testable AC, NFRs, game loop / ops needs
  2. scope-guardian   (sonnet) → 02-scope.md          MVP to a time budget, Must/Should, walking skeleton
     GATE A (large only)
  3. architect        (opus)   → 03-architecture.md   responsibility allocation, contracts, failure modes, ADRs
  4. threat-modeler   (opus)   → 04-threats.md        risk tier, STRIDE per interaction, SR-xx, ASVS level
     GATE B
  5. planner          (opus)   → 05-tasks.md          vertical slices, risk-first, coverage table
  6. build loop per task (agents kept WARM across tasks via SendMessage):
     test-engineer (sonnet) → [orchestrator verifies RED] → coder (sonnet)
     → [orchestrator verifies GREEN + scope] → code-reviewer (opus, read-only)
     → 2 rework rounds max → debugger (opus) → human
  7. security-auditor (opus, read-only) → 06-security-audit.md
     GATE C
  8. docs-writer      (sonnet) → README, CHANGELOG, runbook, 07-release-checklist.md
Plus: agent-smith (opus) + /devpipe:new-agent to create new specialists or stack packs.
```
Tiers decide which stages run: **trivial** = coder plus verification; **small** = plan → build → audit only if a trust boundary is touched; **medium** = requirements → architecture → threats → Gate B → plan → build → audit → docs; **large** = everything, Gates A/B/C. Auth, secrets, money, persistence, a player economy or tenant-wide admin changes move work up a tier.

### Why it's built this way
- **The orchestrator is a skill in the main session, not a subagent**, because only the main session can stop and ask the human at gates. Subagents can spawn subagents (up to 3 deep), but they can't talk to the user.
- **Agents hand off through files in `docs/pipeline/`, not chat.** Each agent starts with a clean, small context; artifacts are human-readable and editable between stages; runs survive across sessions (`/devpipe:ship resume` via `STATE.md`).
- **Fixed return blocks plus traceability IDs** (US→AC→SR→T→review) let the orchestrator route deterministically and let the planner and auditor prove coverage.
- **Evidence over claims.** LLM agents claim tests pass that never ran, and reviewers rubber-stamp. So the orchestrator re-runs the test command itself (red before code, green after, full suite on approval), fingerprints test files to catch tampering, and checks the diff against the task's file list.
- **Read-only reviewer and auditor**: independence between author and reviewer.
- **Bounded loops plus a circuit breaker**: caps on every retry, and escalation to the human instead of grinding.
- **Stack packs are copied into the project** (`stack.md`), so each project can override defaults without touching the plugin. `microsoft-graph` is a platform pack layered on a language pack.
- **One agent at a time** in the build loop, because agents share the working tree. `isolation: worktree` was rejected because a worktree starts from the default branch and wouldn't see the test-engineer's uncommitted tests.

## 3. Decision log
| Date | Decision | Why |
|---|---|---|
| 2026-10-06 | Portable plugin + own marketplace in a git repo | Install on any machine with `claude plugin marketplace add https://Kayem196@github.com/Kayem196/AIAgents.git` (after one manual `git clone` so git has cached the sign-in; Claude Code clones non-interactively) |
| 2026-10-06 | Approval gates at scope, design and release | Human control where mistakes are expensive; the build loop runs alone |
| 2026-10-06 | Mixed models: Opus where mistakes cascade, Sonnet for specified execution | Quality where it matters, cost and speed elsewhere (owner's choice) |
| 2026-10-06 | Stack packs: Luau, TypeScript, Python, PowerShell (+ Microsoft Graph added in the audit) | The owner's actual stacks |
| 2026-10-06 | **v0.2.0 audit**: 8 parallel specialist reviewers rewrote every agent and pack against current vendor/standards guidance, then 2 independent fact-checkers verified 40 claims (0 invented, 6 partly wrong, all fixed) | The owner's bar is specialist-grade and current. Reports in `docs/audits/2026-10/` |
| 2026-10-06 | Triage tiers in the orchestrator | A typo fix mustn't trigger threat modelling |
| 2026-10-06 | scope-guardian moved Sonnet → Opus | Its mistakes cascade and Gate A only shows a summary |
| 2026-10-06 | **v0.3.0 maintenance**: monthly deterministic version check, quarterly AI review via PR, on-demand evals, CI | Best practice moves; prompt edits can regress silently |
| 2026-10-06 | Quarterly review as two jobs (read-only AI job → patch; non-AI job opens the PR) | A prompt injection from web content can't use a write token ("lethal trifecta" rule) |
| 2026-10-06 | GitHub Actions pinned to commit SHAs + Dependabot with a 7-day cooldown | Supply-chain hygiene, matching what the agents enforce |
| 2026-10-06 | **v0.3.1**: architect size budgets per tier (≤4k / 12k / 20k chars); cheap choices go in a one-line decisions table instead of ADRs | The first eval showed 38-46k-character docs, re-read by every later agent on every task |
| 2026-10-06 | Evals default to 1 run per case, 4 concurrent | The first full run took 43 min sequentially; evals are QA for agents, not part of development |
| 2026-10-12 | **v0.4.0 speed**: warm build agents (SendMessage per milestone, 1h cache TTL), explicit `effort` per agent, character budgets on every doc, no duplicate full-suite runs, web verification only when a pack is >90 days old, bigger tasks with a per-task Context line, one combined review for low-risk small-tier work, timestamps in STATE.md | After real use the owner found every step "stupidly long" next to the Roblox Studio MCP. The cause was cold starts (each agent re-reading everything), slow document writing and repeated test runs. |
| 2026-10-12 | **v0.5.0 Codex support**: a generated Codex edition from the Claude sources (single source of truth): `codex/agents/*.toml`, Codex-worded skills, `.codex-plugin/plugin.json` pointing Codex at `codex/skills/`, an `install-agents` skill (plugins can't ship agents to Codex), and a version check in the Codex `ship`. Reviewer and auditor use a read-only sandbox and return reports for the orchestrator to save. | The owner moved to Codex on their personal PC. Keeping one source means updating an agent once updates both tools. Research and caveats: `docs/audits/2026-10/codex-*.md` |
| 2026-10-14 | **v0.6.0 results first**: `/devpipe:ship` rewritten. The main session builds from a one-page plan, slice 1 is a visible result, rigour is decided per piece of work (size × risk × who can check it), specialists are consulted only at the checkpoints the risk justifies, and visual or feel checks go to the human. The old orchestrator is kept as `/devpipe:full`. | The owner: the agents must stay comprehensive, but simple work took far too long; usage ran out mid-run with nothing to show; an M365 script took 5 days with no result; documents passed between agents took longer than the implementation; GUI work needs a human reviewer, not an agent. |
| 2026-10-12 | product-analyst and scope-guardian moved to Sonnet | They're drafting work that a human gate checks; Sonnet is faster. Opus is kept where no human checks the output before it cascades. |

## 4. Maintenance system
- **CI** (every push, free): strict plugin validation; Pester for version-check logic, structural contracts (frontmatter, return blocks, orchestrator references, pack sections and freshness, eval-case format), and release hygiene.
- **Monthly version check** (free, no AI): `maintenance/Check-StackVersions.ps1` compares ~50 tools and runtimes (GitHub releases, npm, PyPI, PSGallery, endoflife.date) with `versions.json` baselines, and opens a `version-drift` issue.
- **Quarterly guidance review** (AI): follows `maintenance/REVIEW.md` and opens a PR with sources for every change. The human reviews and merges.
- **Agent evals** (AI, on demand or via the `run-evals` PR label): 7 cases: architect ×2 (Roblox economy; M365 offboarding), threat-modeler (over-privileged Graph app), scope-guardian (feature creep), code-reviewer ×2 (rejects a weakened test; approves a clean change), security-auditor (secret in git history, never echoed). Graders are deterministic (regex, file_exists, tool_used, size budgets) plus LLM-judge rubrics with explicit PASS/FAIL conditions.
- **GitHub setup already done:** the `CLAUDE_CODE_OAUTH_TOKEN` secret (from `claude setup-token`, subscription); "Allow GitHub Actions to create and approve pull requests"; the `run-evals` label.

## 5. Gotchas learned the hard way
- **Eval sandbox on CI:** cases that grant Bash need Claude Code's sandbox, which on Ubuntu needs `bubblewrap` + `socat` and the AppArmor userns restriction lifted. Without them every run is refused at startup ($0, ~12 s, all cases fail). The workflow handles it.
- The `claude-code` npm package needs its postinstall (it links the native binary), so `--ignore-scripts` can't be used for it.
- `claude plugin eval` options: put the target first, before list flags (`--allow-tools`, `--tag`). `file_exists` counts only files created during the run. `llm` judges get noisy on long files (another reason for the size budgets).
- Scaffold scripts are Bash; on Windows they need Git Bash, and `python3` may be the Microsoft Store alias rather than real Python.
- `plugin.json` `version`: installed copies only update when it changes.
- endoflife.date shows **PowerShell 7.4 and 7.5 reaching end of support on 2026-11-10**; the PowerShell pack targets 7.6 LTS.

## 6. Cost and speed: how to think about it
- On a Pro/Max subscription (including the OAuth token in CI) **nothing is billed per token**; usage counts against plan limits. Dollar figures in Claude Code and eval reports are API-price estimates. Real money is spent only with an `ANTHROPIC_API_KEY`, or if paid extra usage is enabled on claude.ai.
- The first full eval run reported ~$8 (API-equivalent) and 43 minutes. That was **QA for the agents**, not development work. Run evals only after changing an agent, and only that agent's cases.
- Multi-agent work uses several times the tokens of one chat, so the practical constraint is usage allowance and wall-clock time. Use the **trivial/small** tiers for daily changes and the full pipeline for new projects and risky features.
- If the pipeline feels slow in real use, the next lever is moving the planner and code-reviewer to Sonnet (faster). Decide after a real project.

## 7. Status and roadmap
- **Status (v0.4.0):** all 7 evals passed at v0.3.0. The owner used devpipe on a real Roblox project and found it thorough but far too slow (the Roblox Studio MCP alone was much faster). v0.4.0 is the speed release. Not yet measured: compare `STATE.md` timestamps on the next real run, and re-run the scope-guardian eval (it moved to Sonnet).
- **Next, in priority order:**
  1. **Measure v0.4.0 on a real run** using the `STATE.md` timestamps, and confirm SendMessage warm agents work in the VS Code extension (the docs don't confirm it; there's a fallback to fresh agents).
  2. **Connect the Roblox Studio MCP** to the coder, test-engineer and debugger, so they can inspect and run code in the live place instead of relying on manual verification. Agents have explicit `tools:` lists, so the MCP's tool names must be added.
  3. Keep using it for real projects and note friction.
  2. Evals for the untested agents: the `/devpipe:ship` triage step, planner, test-engineer, coder, debugger, product-analyst, docs-writer. Add cases from real failures.
  3. An **AI-agent stack pack** (the owner builds agents): prompt-injection-aware design, least-agency tools, eval practice.
  4. Consider Sonnet for planner/code-reviewer if speed or usage bites.
  5. Optional `NFR-xx` IDs so testable quality attributes get their own coverage rows.
- **Deliberately not done:** `effort`/`maxTurns` per agent (no evidence it's needed yet), `isolation: worktree` for the coder (breaks the test handoff), parallel task execution (shared working tree).
