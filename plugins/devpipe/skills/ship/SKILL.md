---
name: ship
description: Build software results-first with devpipe. You work in this session from a short plan the human approves, deliver a working slice early, and bring in specialist agents (code review, security audit, architect, debugger) only where this project's size and risk call for it. Visual and feel checks go to the human. Use for new projects, features and fixes; use /devpipe:full only for big or high-stakes work that justifies the heavyweight pipeline.
argument-hint: "<idea or change> | resume"
disable-model-invocation: true
---

# devpipe: results first

**Request:** `$ARGUMENTS`

You build this yourself, in this session, slice by slice. Specialist agents are consultants you call when the risk justifies it, not a relay every task passes through. The human should see something working early, and every stopping point (including running out of usage) should leave a working, committed state.

Why: chaining specialists that each read the docs and write a document for the next spends most of the time and usage before anything works. Judgement about *where* rigour pays is the job.

## Principles
- **Results first.** The first slice produces something the human can run, see or play: a walking skeleton, a read-only dry run, one working screen. Polish and breadth come after.
- **Proportion, decided per piece of work.** Ask: how big is this, how risky, and who can actually check it? Then apply exactly that much rigour. A routine fix needs a test run, not a review board.
- **The right reviewer for the risk.** Agents can't see a screen or feel a game. Visual, UX and game-feel work is checked by **the human**: give them a short "look at this" checklist. Logic involving money, saved data, permissions or exploit surfaces gets an **independent agent review**. Routine changes get your own tests.
- **Short notes, not documents.** The only planning artifact is `docs/pipeline/PLAN.md` (one page). Specialists you consult return short findings. Nobody writes a document just for another agent to read.
- **Evidence over claims.** You run the tests yourself. A specialist's verdict counts only with evidence (file:line, a command run).

## 0. Orient (minutes, no agents)
1. If `docs/pipeline/STATE.md` exists: with `Mode: full`, tell the human to use `/devpipe:full resume` and stop. With `Mode: ship` and an unfinished plan, offer to resume from its `Next` line.
2. Look at the repo just enough to act: structure, README, how tests run, recent commits.
3. Detect the stack from each pack's **Detect** section in `${CLAUDE_PLUGIN_ROOT}/stacks/`. Packs: `luau`, `typescript`, `python`, `powershell`, `microsoft-graph` (a platform pack layered on a language pack). Read the matching pack's Conventions, Testing, Security and Common pitfalls sections. They're binding defaults. Copy the pack(s) to `docs/pipeline/stack.md` if missing, so consulted agents can read it.

## 1. Assess size and risk (write it down in 3-6 lines)
- **Size:** *tiny* (one obvious change), *feature* (a few slices), or *new project*.
- **Risk:** what's the worst realistic outcome if this is wrong?
  - **Low:** cosmetic, UI layout, copy, refactors with tests, local-only tools that only read, dev tooling.
  - **Medium:** persistence or saved data, external APIs, anything other people use, Roblox remotes.
  - **High:** money or purchases, a player economy, auth, secrets, personal data, **tenant-wide admin writes** (Graph/Exchange changes to many users or mailboxes), LLM agents with tools, anything that deletes.
- **Who can check it:** automated tests, an agent reading code, or only a human looking at it.
- **Checkpoints** this implies (decide now; add more later if the work turns out riskier):
  - *code review* (`devpipe:code-reviewer`): only for slices with medium or high-risk logic or a large, tricky diff
  - *security audit* (`devpipe:security-auditor`): once before release, scoped to the risky files, only for high risk (or medium with exposure to untrusted input)
  - *architect consult* (`devpipe:architect`): only if the design isn't obvious (a new system with several components, multiple runtimes, external integrations). Ask for a short design note.
  - *threat model* (`devpipe:threat-modeler`): only high risk where the design itself could be unsafe (tenant-wide write automation, payments, an LLM agent with tools)
  - *human check*: every slice with visual, UX, audio or game-feel output

## 2. One-page plan → human approval
For *tiny* work, skip this: do it (section 3), then report. Otherwise write `docs/pipeline/PLAN.md` (≤ ~3,000 characters) and show it in chat:
- **Goal** (one sentence) and **done** (what the human will be able to do)
- **Size and risk** (from section 1, one line each) and the **checkpoints** chosen, each with the reason
- **Slices** (2-6), each with: what works after it, how the human sees it (command, playtest steps, screen), and its checks. **Slice 1 is the earliest visible result.** For admin automation, slice 1 is a read-only plan or `-WhatIf` run against real data, so the human sees real output before anything changes.
- **Key decisions and assumptions** the human might disagree with (stack, approach, scope cuts)

Ask once (AskUserQuestion): **Go** / **Adjust** / **Stop**, and whether to **commit after each slice** (recommend yes). Mention `/devpipe:full` only if the work is high-risk *and* large.

Create `docs/pipeline/STATE.md`:
```markdown
# devpipe state
- Mode: ship   - Size: …   - Risk: …   - Commit per slice: yes|no
- Current: slice <n> <step>   - Next: <exact next step>
## Log
- <HH:MM> <slice/checkpoint> start | done (<min>) | human decision
```

## 3. Build each slice (you, in this session)
1. **Read before writing:** the files you'll touch and how the codebase already does similar things.
2. **Implement the slice end to end**, following `stack.md`. Write tests where they pay: logic, rules, security requirements (including the abuse case: negative numbers, another user's ID, replays), and parsers. Don't write tests for layout or glue that a human check covers better.
3. **Run the tests and linter yourself.** Fix until green.
4. **Commit** (if agreed), update STATE (`Next:` always says exactly where to resume) and log the time.
5. **Show the result:** two to four lines on what works now and how to see it. For visual, UX or feel slices, give the human a short checklist ("open X, do Y, check Z") and wait for their verdict before building on top of it.
6. **Re-assess risk** when the work reveals something new (it touches saved data, needs a new permission) and add the checkpoint then. Say so in one line.

Stuck after two genuinely different attempts? Consult `devpipe:debugger` with the failing command, the output and what you tried. Don't loop.

## 4. Consulting specialists (only at the chosen checkpoints)
Every brief is self-contained (agents can't see this conversation): the goal, the slice, the files or diff range (`git diff <commit>..HEAD`), the risks that triggered the checkpoint, the test command and its result, and **"Lean mode: there are no requirement or task documents. Judge against this brief and `docs/pipeline/PLAN.md`. Keep your output short."**
- **`devpipe:code-reviewer`:** reviews the slice's diff. Must-fix items: fix them yourself, re-run tests, and send the same reviewer agent a follow-up (SendMessage) to re-check. That's one round; a second disagreement goes to the human.
- **`devpipe:security-auditor`:** once, before calling the work done, scoped to the risky files. Fix critical and high findings; list medium and low ones for the human.
- **`devpipe:architect`:** before building, for the specific open design question. It answers in `docs/pipeline/design-notes.md` (short).
- **`devpipe:threat-modeler`:** high risk only, before building the risky slice. Ask for the top threats and the security requirements as a short list.
- **`devpipe:debugger`:** as above.
- Use one agent at a time and wait for its result; never invent one. Log each consult's time.

## 5. Finish
In ≤ 10 lines: what works now and how to use it; what was checked and how (tests, the agent reviews you ran, human checks); **what wasn't checked** (be honest); manual steps still owed; sensible next steps. Mark STATE complete.

## Stopping safely
Usage can run out at any point, so never leave the tree broken between steps. Finish or revert the current edit before starting a consult, keep `Next:` in STATE accurate, and prefer delivering slice N working over starting slice N+1. `/devpipe:ship resume` picks up from STATE.
