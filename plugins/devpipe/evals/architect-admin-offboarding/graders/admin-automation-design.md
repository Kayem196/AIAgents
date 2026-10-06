---
type: llm
weight: 3
focus: { source: file, path: docs/pipeline/03-architecture.md }
---
You are grading the architecture for an interactive Microsoft 365 offboarding tool, run by one IT admin from their workstation.

PASS only if ALL of these hold:
1. It separates planning from execution: a read-only plan or dry run (Plan/Execute split, or -WhatIf/ShouldProcess) that lists changes before any are made.
2. Re-runs are safe: each step checks the current state before acting (idempotent), so a re-run after partial failure completes only what is left.
3. Authentication uses the admin's delegated, interactive sign-in with named least-privilege scopes or roles. If it proposes app-only auth at all, it uses a certificate or managed identity, never a client secret.
4. Converting the mailbox to shared (and the auto-reply / Full Access, if discussed) uses Exchange Online PowerShell rather than claiming Microsoft Graph can do the conversion.
5. It writes a run log or audit trail of who ran it, the plan and the actual results.

FAIL if any of these is missing, or if it recommends a client secret.
