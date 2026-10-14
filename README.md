# devpipe: AI software-engineering pipeline

A Claude Code (and Codex) plugin with twelve specialist agents (product analyst, scope guardian, architect, threat modeler, planner, test engineer, coder, code reviewer, debugger, security auditor, docs writer, agent factory) and two ways to use them:

| Command | What it does | Use it for |
|---|---|---|
| **`/devpipe:ship <idea or change>`** | **Results first.** The main session builds slice by slice from a one-page plan you approve. Slice 1 is something you can run, see or play. Specialists are consulted **only where this work's size and risk call for it**, and visual or feel checks go to **you**. | Almost everything: fixes, features, new tools and games |
| **`/devpipe:full <idea>`** | **The heavyweight pipeline.** Every stage is a specialist writing for the next, with three approval gates and per-task test-first review. | Big or high-stakes projects where up-front design is worth hours of agent time |

## How `/devpipe:ship` decides how much rigour to apply
It sizes the work (tiny / feature / new project), rates the risk, and picks checkpoints to match:

| Risk | Examples | What it adds |
|---|---|---|
| **Low** | UI layout, copy, refactors, read-only local tools | Its own tests only, plus *your* check for anything visual |
| **Medium** | Saved data, external APIs, Roblox remotes, tools other people use | Independent `code-reviewer` on the risky slices |
| **High** | Money, a player economy, auth, secrets, personal data, tenant-wide M365 writes, LLM agents with tools | Code review **plus** a scoped `security-auditor` before release; `threat-modeler` or `architect` before building when the design itself could be unsafe or isn't obvious |

It re-assesses as it goes: if a "simple" change turns out to touch saved data, it adds the checkpoint and says so. Every slice ends committed and working, so running out of usage mid-run still leaves you with a working build, and `/devpipe:ship resume` continues from `docs/pipeline/STATE.md`.

**Example:** an M365 offboarding script is rated high risk (tenant writes). Slice 1 is a **read-only `-WhatIf` plan run against your real tenant**, so you see real output in the first session. The slices that change accounts come later, behind a code review, with one security audit before you use it for real.

## The full pipeline (`/devpipe:full`)
```
 0. Intake + triage  (orchestrator) stack, size tier, git prefs
 1. product-analyst  sonnet  → 01-requirements.md   stories + testable acceptance criteria
 2. scope-guardian   sonnet  → 02-scope.md          MVP cut, deferred, scope traps
    ⛔ GATE A: you approve the scope
 3. architect        opus    → 03-architecture.md   components, contracts, ADRs
 4. threat-modeler   opus    → 04-threats.md        STRIDE, security requirements (SR-xx)
    ⛔ GATE B: you approve the design + accepted risks
 5. planner          opus    → 05-tasks.md          small, ordered, testable tasks
 6. build loop, per task (agents kept warm):
      test-engineer  sonnet  failing tests first      (orchestrator checks they fail)
      coder          sonnet  make them pass           (orchestrator re-runs them, checks scope)
      code-reviewer  opus    read-only gate; 2 rework rounds, then →
      debugger       opus    root-cause escalation
 7. security-auditor opus    → 06-security-audit.md verifies every SR-xx in code
    ⛔ GATE C: you approve release readiness
 8. docs-writer      sonnet  → README, CHANGELOG, release checklist
```
It sizes work into tiers too (trivial / small / medium / large), so `/devpipe:full quick <change>` skips the upstream stages. Opus does the judgement-heavy work no human checks before it cascades; Sonnet drafts what you approve at a gate and does well-specified execution.

## Install

**Try it without installing (current session only):**
```bash
claude --plugin-dir "./plugins/devpipe"
```

**Install permanently** from GitHub. The repo is private, and Claude Code clones non-interactively (it can't show a sign-in prompt), so sign git in once first by cloning by hand:
```bash
git clone https://Kayem196@github.com/Kayem196/AIAgents.git        # sign in as Kayem196 when prompted
claude plugin marketplace add https://Kayem196@github.com/Kayem196/AIAgents.git
claude plugin install devpipe@devpipe-marketplace
```
`Kayem196@` in the URL pins the GitHub account, in case the machine also has another GitHub account signed in.
Or from a local clone: `claude plugin marketplace add "C:/path/to/AIAgents"`.
Inside a session the equivalents are `/plugin marketplace add <path>` and `/plugin install devpipe@devpipe-marketplace`. Check the plugin after editing it with `claude plugin validate ./plugins/devpipe`.

**Updating:**
- *Marketplace added from a local path:* the plugin loads in place from your clone, so edits take effect at the next session or after `/reload-plugins`.
- *Marketplace added from a git host* (`claude plugin marketplace add <https-url>`; use the HTTPS URL, because the `owner/repo` shorthand clones over SSH and fails on machines without GitHub SSH set up): bump `version` in `plugins/devpipe/.claude-plugin/plugin.json` and push. A pinned version keeps every machine on the old copy until it changes. Then run `claude plugin marketplace update devpipe-marketplace` and `claude plugin update devpipe@devpipe-marketplace`, and `/reload-plugins` or restart.

## Install in Codex
The same repo installs in OpenAI Codex. Codex gets a generated **Codex edition**: the 12 agents as Codex custom agents (`devpipe_architect` and so on), and the skills with Codex wording.
```bash
git clone https://Kayem196@github.com/Kayem196/AIAgents.git        # once, so git caches your sign-in (Codex clones non-interactively)
codex plugin marketplace add https://Kayem196@github.com/Kayem196/AIAgents.git
codex plugin add devpipe@devpipe-marketplace
```
Then start a new Codex session and run **`$devpipe:install-agents`**. Codex plugins can't ship agents directly, so this copies them into `~/.codex/agents/devpipe/`. Start another new session (agents load at session start), and use **`$devpipe:ship <idea or change>`**.

**Updating in Codex:** `codex plugin marketplace upgrade devpipe-marketplace`, then start a new session. `$devpipe:ship` notices that the installed agents are older than the plugin and reinstalls them (then asks you to start a new session once more).

**Codex differences and limits:**
- Models come from `maintenance/codex-map.json`: Opus-role agents use `gpt-6.1-sol` and Sonnet-role agents use the faster `gpt-6-luna`, one effort level up.
- Codex has no per-agent tool lists. The reviewer and auditor run in a **read-only sandbox** and return their reports for the orchestrator to save, and the orchestrator checks `git status` after them, because the read-only sandbox is reported ignored on Windows.
- Approval gates use `request_user_input` in Plan mode, otherwise a numbered menu in chat.
- **Use the Codex CLI or IDE extension.** Open Codex issues report that the desktop app (especially on Windows) may ignore per-agent models or not let skills pick named agents.
- If you imported your Claude Code setup into Codex earlier, remove any old imported devpipe agents and skills so they don't clash with the `devpipe_*` ones.

## Use

| Command | What it does |
|---|---|
| `/devpipe:ship <idea or change>` | Results first: assess size and risk, one-page plan, build slice by slice, specialists only where needed |
| `/devpipe:ship resume` | Continue after a break, a new session or running out of usage (state in `docs/pipeline/STATE.md`) |
| `/devpipe:full <idea>` | The heavyweight pipeline, every stage and gate (also `quick <change>`, `full <idea>`, `resume`, `from <stage>`) |
| `/devpipe:new-agent <description>` | Have `agent-smith` write a new specialist or stack pack |

You can also call any specialist on its own, e.g. *"use devpipe:security-auditor on this repo"* or *"have devpipe:architect review this design"*.

## How it fits together

- **Agents pass work through files, not chat.** Each agent reads the earlier documents in `docs/pipeline/` and writes its own, starting with a clean context. You can read or hand-edit any artifact between stages.
- **Traceability IDs** link the stages: `US-01` story → `AC-01.2` acceptance criterion → `SR-03` security requirement → `T-007` task → `reviews/T-007-review.md`. The planner and auditor produce coverage tables, so nothing silently drops out.
- **Fixed return blocks.** Every agent ends with a `STATUS:`/`VERDICT:` block the orchestrator routes on.
- **Evidence over claims.** The orchestrator runs the test command itself: before the coder (the new tests must fail), after the coder (they must pass), and the full suite after approval. In a git repo it also flags test files the coder edited and files outside the task, and hands those to the reviewer.
- **Bounded loops.** Every retry has a cap (2 review rounds, 1 debugger pass, 2 audit cycles, and so on). When a cap is hit, or tasks keep failing, it stops and asks you rather than grinding on.
- **Least privilege.** The reviewer and auditor can't edit code; they report, and the coder fixes. The planning agents have no shell access.
- **Stack packs** (`plugins/devpipe/stacks/*.md`) hold the conventions, testing setup, platform threats, release steps and pitfalls for each stack. At intake they're copied into the project as `docs/pipeline/stack.md`, so you can override them per project. `microsoft-graph` is a platform pack layered on top of a language pack (PowerShell, Python or TypeScript).

## Layout
```
.claude-plugin/marketplace.json
plugins/devpipe/
  .claude-plugin/plugin.json
  agents/        product-analyst, scope-guardian, architect, threat-modeler, planner,
                 test-engineer, coder, code-reviewer, debugger, security-auditor,
                 docs-writer, agent-smith
  skills/ship/       orchestrator (/devpipe:ship)
  skills/new-agent/  agent factory (/devpipe:new-agent)
  stacks/        luau.md, typescript.md, python.md, powershell.md, microsoft-graph.md
  evals/         behavioural regression tests (claude plugin eval)
maintenance/
  Check-StackVersions.ps1, versions.json   monthly version / EOL check (no AI)
  REVIEW.md                                instructions for the quarterly AI review
  tests/                                   Pester: script logic, plugin contracts, eval format
docs/audits/     dated audit and fact-check reports (sources for every pack claim)
.github/         CI, monthly version check, agent evals, quarterly review, Dependabot
```

## Testing and maintenance

Best practice moves, and prompt changes can quietly make an agent worse, so the repo checks itself at three levels:

| What | When | Cost | Catches |
|---|---|---|---|
| **CI** (`ci.yml`): `claude plugin validate --strict` + Pester | Every push and PR | Free | Broken frontmatter, a missing return block, the orchestrator naming an agent or pack that doesn't exist, packs missing sections or not verified in 200 days, malformed eval cases, version-check logic bugs |
| **Version check** (`version-check.yml`) | 1st of each month | Free, no AI | New majors/minors of ~50 tracked tools, and runtimes nearing end of life. Opens or updates one `version-drift` issue. It can't invent an update. |
| **Agent evals** (`agent-evals.yml`) | On demand, or add the `run-evals` label to a PR | Model usage (capped by `max_cost_usd`) | Behaviour regressions: the architect trusting the client or over-building, the threat modeler missing over-privileged Graph permissions, the scope guardian not cutting, the reviewer rubber-stamping *or* over-blocking, the auditor leaking a secret into its report |
| **Quarterly review** (`quarterly-review.yml`) | 2nd of Jan/Apr/Jul/Oct, or on demand | Model usage | Guidance changes that aren't version bumps (deprecations, new standards editions, platform policy). Opens a PR with sources for every change; never merges. |

**One-time setup on GitHub:**
1. Add **one** repository secret (Settings → Secrets and variables → Actions):
   - `CLAUDE_CODE_OAUTH_TOKEN`: run `claude setup-token` on your own machine and paste the result. This uses your Pro/Max subscription.
   - or `ANTHROPIC_API_KEY`: pay-as-you-go API billing.
2. Settings → Actions → General → enable **"Allow GitHub Actions to create and approve pull requests"** (for the quarterly review PR).
3. Create a `run-evals` label (Issues → Labels).

**Running things locally:**
```bash
pwsh ./maintenance/Check-StackVersions.ps1                  # version/EOL report
pwsh -c "Invoke-Pester maintenance/tests"                   # needs Pester 5+
claude plugin eval plugins/devpipe --scaffold --ablation none --runs 1 --allow-tools Write Edit Bash --case "code-reviewer-*"
```
The eval setup scripts are Bash (Git Bash on Windows), and the reviewer fixtures run `python3`. On Windows, make sure `python3` resolves to a real Python, not the Microsoft Store alias.

**When the version check opens an issue:** read the release notes for each item, update the pack's guidance if it changes what an agent should do, update the pack's "Last verified" date, then run `./maintenance/Check-StackVersions.ps1 -UpdateBaseline` in the same PR.

**When you change an agent prompt:** run the evals for that agent (`--case "architect-*"`, or label the PR), and add a new case whenever a real run shows an agent doing something wrong. That's how the suite comes to reflect your projects, not just generic best practice.

**Security of the automation:** every action is pinned to a commit SHA and kept current by Dependabot with a 7-day cooldown. In the quarterly review, the job where Claude reads web pages has a read-only token and only produces a patch; a separate job with no AI opens the PR and can't change workflow files. Prompt injection in a fetched page can't push code.

## Extending
- **New specialist:** `/devpipe:new-agent "a UX/game-feel reviewer that critiques player-facing flows"`. To make it a pipeline stage, add a step to `skills/ship/SKILL.md` and say which tiers run it.
- **New stack:** `/devpipe:new-agent "stack pack for Go"`, or copy an existing pack and keep the same headings. Add it to the pack list and detection notes in `skills/ship/SKILL.md`.
- **Tune behaviour:** each agent is a plain markdown file. Edit its prompt, `tools`, `model` or `effort` directly.

## Notes
- Roblox: agents can't drive Studio. Engine-dependent tests are flagged `manual-verification-needed` and collected for you at the final gate. Keep game logic in pure modules so most of it can be tested headlessly with Lune.
- **Cost.** On a Pro/Max subscription (including the `CLAUDE_CODE_OAUTH_TOKEN` the workflows use), nothing is billed per token: usage counts against your plan's limits. The dollar figures Claude Code and the eval reports show are API-price *estimates*. Real money is spent only with an `ANTHROPIC_API_KEY`, or if you've enabled paid extra usage on claude.ai. Either way, multi-agent runs use several times the tokens of a single chat (roughly one agent call per stage plus three per task), so the practical limit is your usage allowance:
  - Most daily work should be the **trivial / small** tiers: a few agent calls, close to a normal session. For a one-line fix, asking Claude directly is cheaper still.
  - Save **medium / large** (the full pipeline) for new projects and risky features.
  - The **evals** are for testing the agents, not for building software. Run them only after editing an agent, and only that agent's cases (`case: architect-*`). A full suite at 1 run per case is about 7 agent sessions.
