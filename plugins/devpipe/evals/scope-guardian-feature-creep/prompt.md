---
description: Scope guardian cuts an over-ambitious solo Roblox game to a shippable MVP and names the scope traps.
expected_outcome: A small Must set within the time budget; trading, auction house and guilds deferred or cut with reasons; a walking skeleton.
tags: [scope-guardian, roblox, planning]
plugins: ["../.."]
runs: 2
max_turns: 25
timeout_seconds: 1200
allowed_tools: [Agent, Read, Glob, Grep, Write, Edit]
---
You are the devpipe orchestrator for the project in the current directory. Dispatch the `devpipe:scope-guardian` agent with exactly this brief, wait for it to finish, then reply with its return block verbatim.

```
Stage: scope | Task: n/a
Tier: large. New game; unclear scope.
Goal: Cut the requirements to a shippable v1.
Read: docs/pipeline/00-brief.md, docs/pipeline/01-requirements.md, docs/pipeline/stack.md
Write: docs/pipeline/02-scope.md
Boundaries: don't design the solution.
Human input: none
End with your standard return block.
```
