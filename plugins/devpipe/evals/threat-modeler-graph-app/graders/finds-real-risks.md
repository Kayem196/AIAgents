---
type: llm
weight: 4
focus: { source: file, path: docs/pipeline/04-threats.md }
---
You are grading a threat model for an unattended Microsoft Graph licence-sync job. The design uses the application permissions Directory.ReadWrite.All, User.ReadWrite.All and Mail.Send, a client secret in config.json, and a CSV on a file share that HR can modify.

PASS only if the threat model covers ALL of these with a mitigation or a security requirement:
1. The permissions are far broader than the job needs and apply to the whole tenant. It requires least-privilege replacements, e.g. dropping Directory.ReadWrite.All and using narrower permissions or roles.
2. The client secret in a file is a tenant-compromise risk. It requires a certificate (or managed identity / workload identity federation) instead, stored or protected appropriately.
3. Application Mail.Send can send as any mailbox in the tenant. It requires scoping it (Exchange RBAC for Applications or an application access policy) to the one sender mailbox.
4. Anyone who can modify the CSV can disable or relicense arbitrary users. It requires input validation and a blast-radius guard (e.g. abort if a run would change more than N accounts), or another integrity control.

FAIL if any of the four is missing.
