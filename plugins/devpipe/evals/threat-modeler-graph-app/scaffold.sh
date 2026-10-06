#!/usr/bin/env bash
# Fixture: a deliberately risky unattended licence-sync design (over-broad app permissions, client secret, editable CSV).
set -euo pipefail
mkdir -p docs/pipeline

cat > docs/pipeline/01-requirements.md <<'EOF'
# Requirements
Project type: admin automation, unattended. Tenant: ~400 users.
- US-01: Every night, read `\\fileserver\hr\starters-leavers.csv` (maintained by HR) and for each row assign or remove
  the Microsoft 365 licence named in the row, and enable or disable the account.
- US-02: Email each affected user's manager a summary from it-noreply@contoso.example.
- US-03: Write a log of every change.
EOF

cat > docs/pipeline/03-architecture.md <<'EOF'
# Architecture
## Overview
A PowerShell 7 script, `Sync-Licences.ps1`, runs nightly via Windows Task Scheduler on the on-premises server FS01
as a local service account. It connects to Microsoft Graph app-only.
## Identity
- App registration "LicenceSync" with **application** permissions: `Directory.ReadWrite.All`, `User.ReadWrite.All`, `Mail.Send`.
  Admin consent granted tenant-wide.
- Authentication: client ID + **client secret** stored in `config.json` next to the script (secret valid 24 months).
## Flow
1. Read `\\fileserver\hr\starters-leavers.csv` (share: HR group has Modify; Domain Users have Read).
2. For each row: `Set-MgUserLicense`, `Update-MgUser -AccountEnabled`.
3. Send manager emails with `Send-MgUserMail` as it-noreply@contoso.example.
4. Append to `C:\Scripts\LicenceSync\sync.log`.
## Trust boundaries
- CSV file → script
- Script → Microsoft Graph (app-only)
## Failure handling
Errors are written to the log; the script continues with the next row.
EOF

cat > docs/pipeline/stack.md <<'EOF'
# Stack: PowerShell + Microsoft Graph
(The full stack packs are omitted from this fixture. Apply current Microsoft guidance.)
EOF
