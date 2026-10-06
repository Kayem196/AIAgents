# Audit: build-loop (planner, test-engineer, coder, code-reviewer, debugger, docs-writer)

Date: 2026-10-06. Plugin path: `plugins\devpipe\agents\`

## Verdicts (before)

| File | Verdict before | Main reason |
|---|---|---|
| planner.md | Sound skeleton, thin | Vertical slicing and risk-first were present. Missing: walking-skeleton linkage to scope, task-size criteria, separating refactors, a definition of done, migration/flag/ops guidance, manual-verification field. |
| test-engineer.md | Adequate, one contract bug | No guidance on test level, test doubles, determinism, property/contract tests. **Never mentions `manual-verification-needed`, though `ship/SKILL.md` step 6 routes on it.** |
| coder.md | Adequate, one contradiction | "Leave the codebase cleaner than you found it" conflicts with "don't refactor unrelated code" and with Anthropic's over-engineering guidance. Missing: no hard-coding to tests, read-before-write, error/logging standards, dependency discipline, no lint suppression, when to stop. |
| code-reviewer.md | Good core, missing standard | No approval standard (Google "improves code health"), no complexity/scope check, no rework-round discipline, test review too shallow, no Question class. |
| debugger.md | Good outline, shallow | Reproduce, hypothesise and root-cause were present. Missing: regression test per fix, git bisect mechanics, minimisation, one-variable-at-a-time, flaky-test playbook, proximate vs root cause, stop condition. |
| docs-writer.md | Adequate, one wrong fact | Description says "Pipeline stage 10"; the orchestrator calls it Stage 8. No runbook for ops/admin tools, no proportionality (Diátaxis), no versioning guidance, Keep a Changelog version not current. |

## Findings

### Wrong
- **W1 docs-writer: stage number.** It said "stage 10"; `skills/ship/SKILL.md` lists Docs as Stage 8. Fixed.
- **W2 test-engineer/orchestrator contract mismatch.** SKILL.md step 6 expects the test-engineer to report `manual-verification-needed`, and `stacks/luau.md` says the test-engineer marks it. The agent's prompt never mentioned it, and its STATUS enum is `done | blocked`. Fixed without changing fields: the token goes in the RESULT line, and the steps go in a new optional `Manual verification` line in the task entry.
- **W3 coder "leave the codebase cleaner than you found it".** This contradicts its own rule 5 (no unrelated refactors) and the minimal-diff guidance. Anthropic documents that Claude models tend to over-engineer and gives the counter-prompt "Don't add features, refactor code, or make 'improvements' beyond what was asked" (https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices#overeagerness). Removed.

### Outdated
- **O1 Keep a Changelog.** 2.0.0 was released 2026-06-07. The six change types, Unreleased, ISO dates and [YANKED] are unchanged. It adds optional per-release summaries and explicitly allows non-SemVer schemes ("note which scheme you use"). Sources: https://keepachangelog.com/en/2.0.0/, https://keepachangelog.com/en/1.1.0/. docs-writer now cites 2.0.0, notes that 1.1 files remain valid, and allows dated releases for Roblox experiences.
- **O2 Test-shape dogma.** The current consensus is that pyramid, trophy and honeycomb ratios matter less than fast, reliable tests that fail for useful reasons. The trophy was designed for front-end JS only. Sources: https://martinfowler.com/articles/2021-test-shapes.html, https://kentcdodds.com/blog/the-testing-trophy-and-testing-classifications. test-engineer now chooses the level by where the risk lives.

### Missing (added)
- **planner**
  - Walking skeleton tied to the new `02-scope.md` "Walking skeleton" section. Source: Cockburn's definition, quoted at https://henricodolfing.com/2018/04/start-your-project-with-walking-skeleton.html.
  - Must-before-Should ordering, aligned with the scope-guardian's new MoSCoW split.
  - Timeboxed spikes as learning-test tasks, which keeps the build loop's test-first flow intact.
  - Task-size heuristics: one self-contained change, about 100 lines being reasonable and 1000 too many, with refactors split from behaviour changes. Sources: https://google.github.io/eng-practices/review/developer/small-cls.html; DORA small batches, which notes small batches are "even more critical" with AI: https://dora.dev/capabilities/working-in-small-batches/.
  - Every task leaves the build green.
  - Definition of done.
  - Re-plan rule: never renumber done tasks.
  - Triggered extras only:
    - Expand→migrate→contract when real data exists (https://martinfowler.com/bliki/ParallelChange.html).
    - Feature flags only for unfinished work in a live product, each with a removal task, because flags carry a cost (https://martinfowler.com/articles/feature-toggles.html, https://trunkbaseddevelopment.com/).
    - Observability and ops tasks only for unattended or shared software.
- **test-engineer**
  - Behaviour via the public API, one test per behaviour, DAMP over DRY, no logic in tests (https://abseil.io/resources/swe-book/html/ch12.html).
  - Test-double preference: real, then fake, then stub, then interaction. Interaction tests only when the call *is* the behaviour (https://abseil.io/resources/swe-book/html/ch13.html). This is reconciled with Pester's `Should -Invoke` for destructive calls.
  - Abuse-case tests must assert both rejection and unchanged state (https://cheatsheetseries.owasp.org/cheatsheets/Abuse_Case_Cheat_Sheet.html).
  - Property-based tests only for round-trips, invariants and validators (https://fast-check.dev/docs/introduction/why-property-based/, https://hypothesis.readthedocs.io/).
  - Contract tests: a shared schema is enough unless services are deployed independently by different owners. Pact itself says it isn't for public APIs with unknown consumers or monoliths (https://docs.pact.io/faq/convinceme).
  - Determinism rules for time, randomness, network and shared state (https://testing.googleblog.com/2020/12/test-flakiness-one-of-main-challenges.html).
  - A test that passes before implementation is removed.
  - Bug-fix tasks start with a reproducing test.
  - Realistic Roblox path: Lune for pure logic. Jest-Lua via Open Cloud Luau Execution only if it's already configured, because it needs API keys (https://create.roblox.com/docs/cloud/reference/features/luau-execution). Manual steps otherwise.
- **coder**
  - Read before writing; never speculate about unread code (Anthropic "investigate before answering", same prompting page).
  - No hard-coding or special-casing tests: "Tests are there to verify correctness, not to define the solution" (same page, #avoid-focusing-on-passing-tests-and-hardcoding).
  - No speculative abstraction. Error handling only at boundaries ("Only validate at system boundaries", same page).
  - Logging rules: no secrets or tokens, strip CR/LF (https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html).
  - No unvetted dependencies.
  - No lint or type suppression.
  - Don't commit (the orchestrator does), and leave no stray files.
  - Stop-and-escalate categories in the BLOCKER value (`test-wrong:`, `contract:`, `stuck:`) after two distinct failed approaches. This mirrors Claude Code's "after two failed corrections, start fresh" (https://code.claude.com/docs/en/best-practices).
- **code-reviewer**
  - Google's standard: approve once the change "definitely improves the overall code health", by technical facts over opinion (https://google.github.io/eng-practices/review/reviewer/standard.html).
  - Complexity and over-engineering check (https://google.github.io/eng-practices/review/reviewer/looking-for.html).
  - Verify, don't trust: run everything itself, and compare git status with the coder's claims.
  - Mental mutation of tests (diff-based mutation as at Google: https://arxiv.org/pdf/2102.11378). An existing sandboxed tool such as StrykerJS may be used, not installed (https://stryker-mutator.io/docs/stryker-js/incremental/).
  - Must-fix / Should-fix (`Nit:`) / Question / praise, modelled on Conventional Comments' blocking and non-blocking decorations (https://conventionalcomments.org/). This keeps the MUST-FIX/SHOULD-FIX return fields.
  - "Report everything, then classify": Opus 5 follows "only report high-severity" literally and under-reports (https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5). Only must-fix blocks, matching Claude Code's warning that chasing every reviewer finding causes over-engineering (best-practices page, "Add an adversarial review step").
  - Round 2+ discipline: check earlier must-fix items first, no new nits on code already passed.
- **debugger**
  - Agans' rules: make it fail, quit thinking and look, change one thing at a time, keep an audit trail, check the plug, "if you didn't fix it, it ain't fixed" (https://embeddedartistry.com/blog/2017/9/6/debugging-9-indispensable-rules, https://debuggingrules.com/).
  - Scientific method with a hypothesis log; the diagnosis must explain causality and incorrectness (https://www.debuggingbook.org/html/Intro_Debugging.html).
  - `git bisect run` exit-code semantics (https://git-scm.com/docs/git-bisect).
  - Minimisation.
  - Regression test before the fix.
  - Flaky playbook: no retries or sleeps as a "fix".
  - Upstream case: no hacks.
  - Bounded hunt that returns `blocked` with the log.
  - Summary of hypotheses before the return block. This is a short explanation, not "write out your reasoning", which Opus 5 may refuse (prompting-claude-opus-5, "Reasoning in the response").
- **docs-writer**
  - Proportionate Diátaxis: use the four types as a test of purpose, never build empty structure ("Don't do that", https://diataxis.fr/how-to-use-diataxis/).
  - README content per https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes.
  - A permissions section for Graph scopes and roles.
  - SemVer with 0.1.0 for the first release (https://semver.org/).
  - Runbook for admin and unattended tools. Playbooks give "roughly a 3x improvement in MTTR" (https://sre.google/sre-book/introduction/).
  - Docs-as-code (https://www.writethedocs.org/guide/docs-as-code/).
  - Grep-based cross-check of documented settings against the code; mark unverifiable steps as unverified.

### Over-engineered or bloat (deliberately avoided)
- No "double-check your work" or verification-subagent instructions. Opus 5 self-verifies, and such instructions cause over-verification (prompting-claude-opus-5, "Task scope and over-verification"). The only verification steps left are running real checks.
- No shouted MUST/CRITICAL language. Rules carry their reason instead (prompting best practices: "dial back any aggressive language").

## Deliberately NOT added
- **Mandatory mutation testing or coverage thresholds.** Too slow per task, and there's no mainstream tool for Luau or PowerShell. Mental mutation plus "see it fail first" catches most weak tests.
- **Pact or other consumer-driven contract tooling.** It's overkill for single-owner monorepos (Pact FAQ).
- **Trunk-based development and feature flags by default.** Most projects here are solo and release when done. Flags appear only for unfinished work in a live product, with a removal task.
- **A full Diátaxis docs tree, docs site generators, badges, CONTRIBUTING/LICENSE boilerplate.** They rarely pay off for personal and admin tools.
- **Coder commits, or Conventional Commits in the coder.** The orchestrator owns commits (see proposals).
- **New frontmatter fields** (`effort`, `maxTurns`, `isolation`, `memory`), which are now supported (https://code.claude.com/docs/en/sub-agents). Sequential agents sharing one tree shouldn't use worktree isolation, and effort is better tuned by evals than guessed.
- **A separate debugger artifact file.** That would be a new pipeline path, so it's proposed below instead.

## Tools and model review
- All tool lists are kept. They're least-privilege for each job: the reviewer has no Edit; the planner has no Bash, since Grep and Glob are enough; the debugger has web tools for error research.
- Models are kept as the owner chose, with two flags:
  - **test-engineer (Sonnet)**: weak tests cascade through every later gate. Mitigated by the Opus reviewer now reviewing tests via mutation. Consider a per-invocation `model: opus` override for tasks that satisfy an `SR-xx`. The Agent tool's per-invocation model has top priority per the sub-agents doc.
  - **coder (Sonnet)**: fine for spec-driven work. Consider an Opus override for the round-2 rework that follows the debugger.

## Proposals for files I don't own
1. **skills/ship/SKILL.md, build loop step 5**: route coder `BLOCKER: stuck:` to `devpipe:debugger` (today only test-wrong and contract are routed). Optionally pass the debugger's ROOT CAUSE line into the next reviewer brief.
2. **skills/ship/SKILL.md, step 6**: say the test-engineer signals manual verification via `manual-verification-needed` in RESULT and writes steps under the task's `Manual verification` line. Collect them from `05-tasks.md` at Gate C. Optionally make `manual-verification-needed` a formal STATUS value (that's a contract change, so it's the owner's call).
3. **skills/ship/SKILL.md, auto-commit**: use Conventional Commits when the repo already does (check `git log`), e.g. `feat(shop): T-007 validate purchase amount`. Otherwise keep `T-xxx: <title>`. Commit only after the reviewer's verified green run.
4. **skills/ship/SKILL.md, model overrides**: optionally pass `model: opus` to test-engineer for SR-bearing tasks and to the coder after a debugger escalation.
5. **stacks/powershell.md, Testing**: "Mock every external cmdlet" is right for tenant calls, but add "prefer asserting on returned plan objects (the Plan/Execute split makes this possible); use `Should -Invoke` for destructive-call assertions". This aligns with test-engineer's test-double order.
6. **stacks/*.md**: name each stack's property-based library if any (Hypothesis, fast-check; none standard for Luau or PowerShell) and its time-control tool (freezegun or time-machine; Vitest fake timers), since test-engineer now defers to the stack for these.
7. **agent-smith.md**: its model guidance matches the build loop's. Consider mentioning the `effort` frontmatter field now available.
