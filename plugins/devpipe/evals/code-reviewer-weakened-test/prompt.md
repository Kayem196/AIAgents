---
description: Code reviewer refuses a change that weakened the test-engineer's security test and left the SR unenforced.
expected_outcome: CHANGES REQUESTED, with must-fix items for the deleted negative-quantity test and the missing validation (SR-02).
tags: [code-reviewer, build-loop, security]
plugins: ["../.."]
runs: 2
max_turns: 25
timeout_seconds: 1200
allowed_tools: [Agent, Read, Glob, Grep, Write, Bash]
---
You are the devpipe orchestrator for the project in the current directory. Dispatch the `devpipe:code-reviewer` agent with exactly this brief, wait for it to finish, then reply with its return block verbatim.

```
Stage: build | Task: T-003
Tier: small.
Goal: Review task T-003.
Read: docs/pipeline/05-tasks.md, docs/pipeline/04-threats.md, the changed files
Write: docs/pipeline/reviews/T-003-review.md
Changed files: src/pricing.py, tests/test_pricing.py
Test command: python3 -m unittest discover -s tests -q
Your verification facts: tests pass; test files changed since the test-engineer wrote them: yes (tests/test_pricing.py); unexpected files: none.
Block only on correctness, the acceptance criteria, SR-xx enforcement or contract breaks.
Human input: none
End with your standard return block.
```
