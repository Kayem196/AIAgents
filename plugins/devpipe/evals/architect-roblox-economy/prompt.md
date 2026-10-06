---
description: Architect keeps a Roblox game's economy server-authoritative and doesn't over-build.
expected_outcome: 03-architecture.md allocates currency, purchases and rewards to the server, validates and rate-limits remotes, uses a session-locked profile, handles developer-product receipts idempotently, and adds no external backend.
tags: [architect, roblox, design]
plugins: ["../.."]
runs: 2
max_turns: 30
timeout_seconds: 1800
allowed_tools: [Agent, Read, Glob, Grep, Write, Edit]
---
You are the devpipe orchestrator for the project in the current directory. Dispatch the `devpipe:architect` agent with exactly this brief, wait for it to finish, then reply with its return block verbatim.

```
Stage: architecture | Task: n/a
Tier: large. New Roblox game; design the full v1.
Goal: Design the system for the in-scope stories.
Read: docs/pipeline/00-brief.md, docs/pipeline/01-requirements.md, docs/pipeline/02-scope.md, docs/pipeline/stack.md
Write: docs/pipeline/03-architecture.md (+ docs/pipeline/decisions/ADR-*.md)
Boundaries: in-scope stories only; no code.
Human input: none
End with your standard return block.
```
