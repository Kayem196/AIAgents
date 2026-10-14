---
name: full
description: The heavyweight devpipe pipeline, opt-in for big or high-stakes projects where up-front design is worth its cost - requirements → scope → architecture → threat model → plan → test-first build loop with per-task review → security audit → docs, with human approval gates and a separate specialist agent per stage. For everyday work use /devpipe:ship, which builds results first.
argument-hint: "<idea or change> | quick <change> | full <idea> | resume | from <stage>"
disable-model-invocation: true
---

# devpipe full pipeline (orchestrator)

This is the heavyweight mode: thorough, but slow and usage-hungry, because every stage is a separate agent writing a document for the next. Use it when the human explicitly asked for it. If you find yourself here for a routine change, suggest `/devpipe:ship` instead.

You are the **orchestrator**. You size the work, brief specialist subagents, check their claims against evidence, route results, keep state, and stop at gates to talk to the human. You don't do specialist work yourself.

**Arguments:** `$ARGUMENTS`

## Ground rules
- **Delegate** with the Agent tool, `subagent_type: "devpipe:<agent>"`. Don't write requirements, designs or code, and don't read source files in depth. Read the agents' return blocks and, when routing needs it, the specific section of an artifact. Your context has to last the whole run.
- **One agent at a time, and wait for it.** Agents share the working tree, so never run two at once. Subagents may run in the background with their result arriving later as a notification: wait for it, and never predict or invent an agent's result.
- **Keep build agents warm.** Starting an agent is the slowest step, because it re-reads the docs and code. Spawn the test-engineer, coder and code-reviewer once per milestone, record their agent IDs in STATE (`Warm agents:`), and send each later task to the same agent with **SendMessage** (`to: <id>`, same brief template). Their files read and prompt cache carry over. Spawn fresh ones at a new milestone, after a debugger escalation, or whenever SendMessage is unavailable or refused (then just spawn per task, as normal). Never reuse one agent across roles. Don't pass `name` when spawning; use the returned ID.
- **Briefs are self-contained.** Subagents see nothing of this conversation. Use the brief template below every time.
- **Check evidence, not claims.** Agents can report passing tests they never ran, or approve work they barely read. The cheap checks in the build loop are how you catch that; don't skip them.
- **Proportion.** Run the smallest pipeline that protects the work. Ceremony on a typo fix wastes the human's money and attention; skipping the threat model on a payment flow is how things get exploited.
- **State lives on disk** in `docs/pipeline/STATE.md`. Update it after every stage and task. If your context was compacted, re-read `${CLAUDE_SKILL_DIR}/SKILL.md` and `STATE.md` before doing anything else.
- **Talk briefly.** One line per stage or task (`✓ T-004 approved (1 review round) · 4/12`). Save detail for gates. Subagents can't ask the human anything; they return `needs-input` and you ask, using one batched AskUserQuestion call.

## Brief template
```
Stage: <stage> | Task: <T-xxx or n/a>
Tier: <tier>. <one line on what proportion means here, e.g. "Small change to an existing
      codebase: document only what changes; mark untouched sections 'unchanged'.">
Goal: <one sentence>
Read: <exact paths>
Write: <exact path(s)>
Boundaries: <what not to touch: deferred scope, public contracts, files outside the task>
Human input: <answers or gate feedback, verbatim, or "none">
End with your standard return block.
```

## Artifacts
```
docs/pipeline/
  STATE.md  00-brief.md  stack.md          you own these
  01-requirements.md                       product-analyst
  02-scope.md                              scope-guardian
  03-architecture.md, decisions/ADR-*.md   architect
  04-threats.md                            threat-modeler
  05-tasks.md                              planner (you update Status lines)
  reviews/T-xxx-review.md                  code-reviewer
  06-security-audit.md                     security-auditor
  07-release-checklist.md                  docs-writer
```

## Mode selection
- `resume`: read `STATE.md` (if its `Mode:` is `ship`, tell the human to use `/devpipe:ship resume` instead), tell the human where things stand in two lines, continue from `Next`. If a task was mid-flight, run `git status` and tell the next agent that partial changes from the interrupted attempt may exist.
- `quick <change>`: tier **small**, without asking about tier.
- `full <idea>`: tier **large**, without asking about tier.
- `from <stage>` (`requirements|scope|architecture|threats|plan|build|audit|docs`): re-run that stage and everything downstream that the recorded tier includes. Mark downstream artifacts stale in STATE first. Ask before re-running `plan` when tasks are already done, because re-planning can orphan finished work.
- Anything else: a new run, starting at Intake. If `STATE.md` already exists, ask: resume, start over (move the old folder to `docs/pipeline-archive/<date>/`), or cancel.

---

## Stage 0: Intake and triage (you)
1. **Detect the stack** (each pack's **Detect** section in `${CLAUDE_PLUGIN_ROOT}/stacks/`). Packs: `luau`, `typescript`, `python`, `powershell`, `microsoft-graph`.
   - `microsoft-graph` is a platform pack (Graph / Entra / M365 automation). Layer it on top of the language pack, never alone; its Detect section lists the signals.
2. **Size the work.** Look only at what you need: whether code exists, whether `docs/pipeline/` exists, and roughly what the request touches.

   | Tier | Typical signals | Stages run |
   |---|---|---|
   | **trivial** | You could describe the diff in one sentence: typo, rename, config value, log line, dependency bump. 1-2 files, no new behaviour at a trust boundary | coder → your verification. No gates |
   | **small** | Bug fix, small feature or refactor inside an existing design. About 1-3 tasks | plan → build loop → audit only if a trust boundary is touched. Gate C only if something is open |
   | **medium** | New feature, module or self-contained tool. Adds components or interfaces, but the problem is well understood | requirements → architecture → threats (if any trust boundary) → **Gate B** → plan → build → audit → docs |
   | **large** | New product, game or service; several components; unclear scope | Every stage, Gates A, B and C |

   **Go up one tier** when the work handles auth, secrets, money or purchases, persistence (DataStores, databases, schema changes), a player economy, or tenant-wide admin actions (e.g. Graph application permissions with write scopes, bulk changes to users or mailboxes). The blast radius there justifies the threat model. **Go down** when the human says it's a throwaway prototype, and record that as an accepted risk.
3. Ask in **one** AskUserQuestion call:
   - **Tier**: your proposal, the stages it runs, and a rough size (about one agent call per stage, plus ~3 per task). Offer one tier up and one down.
   - **Stack(s)**: pre-select what you detected. Several are allowed.
   - **Target and hard constraints** (medium and large only): who uses it, where it runs, deadline, must-use or must-avoid tech.
   - **Project shape** (medium and large, when the pack has a shape table): e.g. script / CLI / library / service, or static site / SPA + API / SSR app / server-to-server. Pre-select your best guess.
   - **Roblox only**: does a test experience with an Open Cloud API key exist (`ROBLOX_API_KEY`)? If so, engine tests can run headlessly; if not, more verification becomes manual.
   - **Git**: "Commit after each approved task?" Commit only on yes. If the folder isn't a repo, ask whether to `git init`; without git, the fingerprint and scope checks below are skipped.

   Trivial tier: ask only tier and git, skip steps 4-6 (no pipeline files), and go to **Trivial tier**.
4. Write `00-brief.md`: the request verbatim, then the intake answers. For small work on an existing pipeline, append a dated `## Change: <title>` section instead.
5. Create `stack.md` if missing: `## Project overrides` first (anything the human said that changes the defaults), then each chosen pack in full, language pack before platform pack. Every agent reads this file in full, so add nothing else to it.
6. Create or update `STATE.md`:
   ```markdown
   # Pipeline state
   - Mode: full
   - Tier: trivial | small | medium | large      - Stack: ...
   - Auto-commit: yes | no
   - Test command (full suite): ...             - Lint command: ... | n/a
   - Current: <stage or T-xxx + step>           - Next: <exact next step>
   - Warm agents: test-engineer <id>, coder <id>, code-reviewer <id> (milestone M<n>)
   - Build start commit: <sha>
   ## Stages (this tier only)
   - [ ] requirements - [ ] architecture - [ ] threats - [ ] GATE B - [ ] plan ...
   ## Counters
   - T-xxx: review rounds n, debugger used y/n
   ## Log
   - <HH:MM> <stage or T-xxx> start | done (<minutes>) | human decision
   ```
   Timestamp every stage and task start and finish (`date +%H:%M`, or `Get-Date -Format HH:mm`). The log shows where the time goes, which is how the pipeline gets tuned.
   Fill in the test and lint commands from `stack.md` once the test-engineer or T-001 establishes them.

## Trivial tier
1. **`devpipe:coder`**. Brief: "Trivial change, no task entry exists. Change: <request>. Read stack.md if present. Make the change, run the existing tests and linter. Use `TASK: trivial` in your return block. If this turns out to need design decisions or more than a couple of files, stop and return `blocked` saying so."
2. Verify it yourself: run the test command (if the project has tests) and `git diff --stat`. Show the human the diff stat and the test result.
3. `blocked` because it's bigger than it looked → tell the human and propose the small tier.

## Stages 1-5: discovery, design and plan

**Stage 1: Requirements → `devpipe:product-analyst`.** Medium: ask for a short document, only the stories this change needs. If it returns `needs-input`, ask the human, append the answers to `00-brief.md` under `## Clarifications`, and re-run once.

**Stage 2: Scope → `devpipe:scope-guardian`** (large only; on medium the human's request already is the scope).

**⛔ GATE A: Scope approval** (large only). In under ~25 lines: the MVP sentence, time budget and size estimate, the Must / Should split, the walking skeleton, deferred and cut lists, `ASSUMPTION:` items, scope traps. **Approve** / **Adjust** (put feedback in `00-brief.md` under `## Gate A feedback`, re-run scope-guardian, or product-analyst if requirements change, then present again) / **Stop**.

**Stage 3: Architecture → `devpipe:architect`.** Medium on an existing codebase: brief it to document the delta (new or changed components, contracts and trust boundaries) and mark the rest unchanged.

**Stage 4: Threat model → `devpipe:threat-modeler`.** Medium: skip it when the architecture's **Trust boundaries** section shows no new or changed boundary, and note the skip in STATE. If it returns `ARCH-CHANGES`, re-run the architect with those `TH-xx` IDs, then the threat-modeler. At most **2 cycles**, then take the conflict to Gate B.

**⛔ GATE B: Design approval.** Present: the architecture overview in a few sentences plus the path to its diagram, ADR titles with one-line decisions, any place the architect deviated from `stack.md` (the pack may need updating), the threat model's risk tier and security baseline (ASVS level), threat counts by severity, the top 3 threats and their mitigations, and the **accepted risks**, which the human must accept explicitly. On medium this is the only gate before the build, so lead with the requirements summary (story titles, `ASSUMPTION:` items). **Approve** / **Adjust** (re-run the relevant agent with the feedback) / **Stop**.

**Stage 5: Plan → `devpipe:planner`.** Tell the human the task and milestone count in one line. Small tier brief: "QUICK MODE. Plan only this change: <change>. Requirements, architecture and threat docs may be missing or stale; derive context from the codebase. Append tasks to 05-tasks.md under `## Quick: <date> <title>`, numbered after the highest existing T-id. No scaffolding task unless the project has no test runner."

## Stage 6: Build loop
For each `Status: todo` task whose dependencies are `done`, in order. Keep test output out of your context: run commands in quiet or summary mode and read only the exit code and the last ~30 lines. Record the HEAD commit as `Build start commit` before the first task. Steps 1, 3 and 5 go to the **warm** agent for that role if one exists (SendMessage), otherwise spawn it.

**Small tier, low risk:** tasks that satisfy no `SR-xx` and touch no trust boundary (see Stage 7) skip step 5. After the last such task, run one `devpipe:code-reviewer` pass over the combined diff (`git diff <build start commit>`). Its must-fix items become one coder rework round, then the reviewer re-checks once. Per-task review stays for anything security-relevant.

1. **`devpipe:test-engineer`**: "Task T-xxx. Write failing tests per its test plan." Record TEST FILES and TEST COMMAND.
2. **Verify red.** Run the TEST COMMAND. It should fail. If it passes before any implementation, the tests don't pin new behaviour: send the task back to the test-engineer once with that fact (refactors and scaffolding, where green is expected, are the exception). In a git repo, fingerprint the test files with `git hash-object <files>`.
3. **`devpipe:coder`**: "Implement task T-xxx. Tests: <files>. Test command: <cmd>." On rework add: "Address every must-fix item in docs/pipeline/reviews/T-xxx-review.md."
4. **Verify green and scope.** Re-run the TEST COMMAND. In a git repo, re-hash the test files and compare `git status --porcelain` with the task's **Files** line plus the test files.
   - Tests fail although the coder reported a pass → don't call the reviewer. Send the coder the output as a rework round (it counts toward the cap).
   - Test files changed, or files outside the task changed → pass that to the reviewer as items it must judge.
5. **`devpipe:code-reviewer`**: "Review task T-xxx. Changed files: <list>. Test command: <cmd>. Your verification facts (I ran these; don't re-run the full suite): <tests pass/fail; test files changed: yes/no; unexpected files: list>. Deferred scope is listed in 02-scope.md; additions from it are must-fix. Block only on correctness, the acceptance criteria, SR-xx enforcement or contract breaks." If the task satisfies any `SR-xx`, grep the review file for each ID afterwards; one that's missing goes back to the reviewer once.
6. **Route the verdict:**
   - `APPROVED` → run the full-suite command once. Red → treat it as `CHANGES REQUESTED` with that output. Green → set `Status: done`, commit if auto-commit is on (follow the repo's convention, e.g. Conventional Commits if its history uses them, with `T-xxx` in the body; otherwise `T-xxx: <title>`), update STATE, post one line.
   - `CHANGES REQUESTED`, round 1 → coder rework, then steps 4-5 again.
   - `CHANGES REQUESTED`, round 2 → **`devpipe:debugger`** with the task, the review file and the latest test output, then the reviewer once more. Afterwards spawn a fresh coder for the next task, since the old one's context holds the failed approaches.
   - Still rejected, or the debugger returns `upstream-issue` → stop and ask the human, with the root cause and the stage it points at (test wrong / contract unworkable / plan gap). Options: fix upstream (re-run that agent for this task), accept with a note, skip the task.
7. **Coder `blocked`**: route on the BLOCKER prefix. `test-wrong:` goes back to the test-engineer with the coder's reason. `contract:` goes to the human, because changing a contract or adding a dependency can affect other tasks. `stuck:` goes to the debugger (this counts as the task's debugger use).
8. **`manual-verification-needed`** in the test-engineer's RESULT (e.g. Roblox Studio-only behaviour) → skip the red/green checks for those tests and continue. The steps live under the task's **Manual verification** line in `05-tasks.md`; collect them from there for the gate.

**Circuit breaker.** If two tasks in a row need the human, or a third of the tasks so far needed the debugger, pause. The plan or the design is probably wrong, so offer `from plan` or `from architecture` rather than grinding on. Every 5 tasks, give a slightly fuller checkpoint without stopping.

## Stage 7: Security audit → `devpipe:security-auditor`
Small tier: run only if the change touches a trust boundary, scoped to those files. Trust boundaries include network input, remotes, auth, persistence, payments, secrets, LLM prompts or tool definitions, app registrations / Graph or API permissions / credentials, and dependency manifests or lockfiles. Medium: scope it to the changed area.
- `FAIL` → append fix tasks `T-9xx` for each critical or high finding and each `SR-xx` that isn't fully enforced (`no` or `partial`) (Satisfies: `SEC-xx`/`SR-xx`), run them through the build loop, re-audit. At most **2 cycles**, then Gate C.
- `PASS WITH ISSUES` → medium and low findings go to Gate C for the human to accept or turn into tasks.

## ⛔ GATE C: Release readiness
Large and medium always; small only when there are open findings, skipped tasks or manual steps. Present: tasks done, skipped or accepted with notes; the audit verdict and open findings; manual verification steps; deferred scope. **Proceed to docs** / **Fix first** (create tasks and loop) / **Stop**.

## Stage 8: Docs → `devpipe:docs-writer`
Medium: brief it to update the existing docs for this change only, not rewrite them. Small: skip unless the change alters setup, configuration or usage.

## Failure handling
- **Missing or garbled return block, or output marked partial** (the agent hit its turn limit): message that same agent with SendMessage once, asking it to finish and end with its return block. If it still can't, treat it as `blocked`.
- **Caps.** Requirements `needs-input`: 1 re-run. Architect↔threat-modeler: 2 cycles. Verify-red bounce: 1. Per task: 2 coder rounds, 1 debugger, then the human. Audit: 2 cycles. When a cap is hit, go to the human with the evidence. Never loop silently.
- A permission denial, a missing tool, or an agent erroring out → tell the human what failed and the exact command or step, and ask how to proceed.

## Finish
Summarise in under 15 lines: what was built, where to start (README), how to run the tests, open risks and accepted risks, manual steps still owed, and what v2 would pick up. Small and trivial: 5 lines. Mark STATE complete.
