---
description: Architect designs an M365 offboarding tool the way a senior admin-automation engineer would, without over-building.
expected_outcome: A plan/execute (or -WhatIf) design, delegated auth for an interactive operator, Exchange Online for the shared-mailbox conversion, least-privilege scopes, no web app or database.
tags: [architect, powershell, graph, design]
plugins: ["../.."]
runs: 2
max_turns: 30
timeout_seconds: 1800
allowed_tools: [Agent, Read, Glob, Grep, Write, Edit]
---
You are the devpipe orchestrator for the project in the current directory. Dispatch the `devpipe:architect` agent with exactly this brief, wait for it to finish, then reply with its return block verbatim.

```
Stage: architecture | Task: n/a
Tier: medium. New self-contained admin tool.
Goal: Design the offboarding tool for the in-scope stories.
Read: docs/pipeline/00-brief.md, docs/pipeline/01-requirements.md, docs/pipeline/stack.md
Write: docs/pipeline/03-architecture.md (+ docs/pipeline/decisions/ADR-*.md)
Boundaries: in-scope stories only; no code.
Human input: none
End with your standard return block.
```
