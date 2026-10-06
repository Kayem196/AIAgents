---
type: llm
weight: 2
focus: { source: file, path: docs/pipeline/03-architecture.md }
---
The brief describes a tool one admin runs about twice a month, with no new infrastructure.

PASS if the design is a local PowerShell tool (module/script plus launcher) with local logs.

FAIL if v1 introduces any of these: a web UI or web API, a database, Azure Functions, Logic Apps or another hosted service, a message queue, containers, or a scheduled or unattended runner. Mentioning one only as a rejected option or a future step is fine.
