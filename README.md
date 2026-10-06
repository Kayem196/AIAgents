# devpipe: AI software-engineering pipeline

A Claude Code plugin with a specialist agent for each stage of building software, run by one orchestrator command. The orchestrator sizes the job first and runs only the stages that size needs, so a typo fix costs one agent call and a new product gets the full pipeline with approval gates.

```
/devpipe:ship "a Roblox tycoon where players build and defend a base"

 0. Intake + triage  (orchestrator) stack, size tier, git prefs
 1. product-analyst  opus    → 01-requirements.md   stories + testable acceptance criteria
 2. scope-guardian   sonnet  → 02-scope.md          MVP cut, deferred, scope traps
    ⛔ GATE A: you approve the scope
 3. architect        opus    → 03-architecture.md   components, contracts, ADRs
 4. threat-modeler   opus    → 04-threats.md        STRIDE, security requirements (SR-xx)
    ⛔ GATE B: you approve the design + accepted risks
 5. planner          opus    → 05-tasks.md          small, ordered, testable tasks
 6. build loop, per task:
      test-engineer  sonnet  failing tests first      (orchestrator checks they fail)
      coder          sonnet  make them pass           (orchestrator re-runs them, checks scope)
      code-reviewer  opus    read-only gate; 2 rework rounds, then →
      debugger       opus    root-cause escalation
 7. security-auditor opus    → 06-security-audit.md verifies every SR-xx in code
    ⛔ GATE C: you approve release readiness
 8. docs-writer      sonnet  → README, CHANGELOG, release checklist
```

Opus does the work where a mistake carries through every later stage (requirements, design, security, planning, review, debugging). Sonnet does well-specified execution, where the reviewer catches mistakes.

## Sizing: which stages run

At intake the orchestrator proposes a tier, shows the stages and a rough agent-call count, and you confirm or change it.

| Tier | For | Runs |
|---|---|---|
| trivial | typo, rename, config value, dependency bump | coder, then the orchestrator runs the tests |
| small | bug fix, small feature or refactor in an existing design | plan → build loop → audit only if a trust boundary is touched |
| medium | new feature, module or self-contained tool | requirements → architecture → threats (if a trust boundary changes) → Gate B → plan → build → audit → docs |
| large | new product, game or service | everything above, Gates A, B and C |

Work that handles auth, secrets, purchases, persistence, a player economy, or tenant-wide Microsoft 365 admin changes is moved up a tier, because the threat model is worth its cost there.

## Install

**Try it without installing (current session only):**
```bash
claude --plugin-dir "./plugins/devpipe"
```

**Install permanently** from a local clone:
```bash
claude plugin marketplace add "C:/path/to/ai-dev-pipeline"
claude plugin install devpipe@devpipe-marketplace
```
Inside a session the equivalents are `/plugin marketplace add <path>` and `/plugin install devpipe@devpipe-marketplace`. Check the plugin after editing it with `claude plugin validate ./plugins/devpipe`.

**Updating:**
- *Marketplace added from a local path:* the plugin loads in place from your clone, so edits take effect at the next session or after `/reload-plugins`.
- *Marketplace added from a git host* (`claude plugin marketplace add <git-url-or-owner/repo>`): bump `version` in `plugins/devpipe/.claude-plugin/plugin.json` and push. A pinned version keeps every machine on the old copy until it changes. Then run `claude plugin marketplace update devpipe-marketplace` and `claude plugin update devpipe@devpipe-marketplace`, and `/reload-plugins` or restart.

## Use

| Command | What it does |
|---|---|
| `/devpipe:ship <idea or change>` | Sizes the work, confirms the tier with you, runs the matching stages |
| `/devpipe:ship quick <change>` | Skip triage: small tier (plan → build loop → audit if needed) |
| `/devpipe:ship full <idea>` | Skip triage: every stage and all three gates |
| `/devpipe:ship resume` | Continue after a break or a new session (state is in `docs/pipeline/STATE.md`) |
| `/devpipe:ship from architecture` | Re-run a stage and everything after it |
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
```

## Extending
- **New specialist:** `/devpipe:new-agent "a UX/game-feel reviewer that critiques player-facing flows"`. To make it a pipeline stage, add a step to `skills/ship/SKILL.md` and say which tiers run it.
- **New stack:** `/devpipe:new-agent "stack pack for Go"`, or copy an existing pack and keep the same headings. Add it to the pack list and detection notes in `skills/ship/SKILL.md`.
- **Tune behaviour:** each agent is a plain markdown file. Edit its prompt, `tools`, `model` or `effort` directly.

## Notes
- Roblox: agents can't drive Studio. Engine-dependent tests are flagged `manual-verification-needed` and collected for you at the final gate. Keep game logic in pure modules so most of it can be tested headlessly with Lune.
- Cost: multi-agent runs use many more tokens than a single chat, roughly one agent call per stage plus three or four per task, mostly on Opus. Triage exists to keep that proportional; pick a lower tier when you know the change is small. For a one-line fix, asking Claude directly is cheaper still.
