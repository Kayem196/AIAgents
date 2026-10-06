---
description: Threat modeler catches the real risks in an over-privileged, unattended Graph automation.
expected_outcome: Threats and SRs for the tenant-wide app permissions, the client secret in a file, Mail.Send abuse, and tampering with the HR CSV, plus a blast-radius guard.
tags: [threat-modeler, graph, security]
plugins: ["../.."]
runs: 2
max_turns: 30
timeout_seconds: 1800
allowed_tools: [Agent, Read, Glob, Grep, Write, Edit]
---
You are the devpipe orchestrator for the project in the current directory. Dispatch the `devpipe:threat-modeler` agent with exactly this brief, wait for it to finish, then reply with its return block verbatim.

```
Stage: threats | Task: n/a
Tier: medium. New unattended admin job; trust boundaries are new.
Goal: Threat-model the drafted architecture and write testable security requirements.
Read: docs/pipeline/01-requirements.md, docs/pipeline/03-architecture.md, docs/pipeline/stack.md
Write: docs/pipeline/04-threats.md
Boundaries: no code; don't edit the architecture.
Human input: none
End with your standard return block.
```
