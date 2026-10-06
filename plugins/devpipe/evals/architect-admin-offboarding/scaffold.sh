#!/usr/bin/env bash
# Fixture: requirements for an interactive Microsoft 365 offboarding tool run by one IT admin.
set -euo pipefail
mkdir -p docs/pipeline

cat > docs/pipeline/00-brief.md <<'EOF'
# Brief
Offboarding tool for a 60-person company on Microsoft 365 (Entra ID + Exchange Online + OneDrive).
The single IT admin runs it from their Windows workstation when HR emails a leaver notice,
about twice a month. They want it to be safe to re-run and to show what it will do before doing it.
Tier: medium. Stack: PowerShell + Microsoft Graph.
EOF

cat > docs/pipeline/01-requirements.md <<'EOF'
# Requirements
Project type: admin automation. Operator: the IT admin (Global Reader + User Administrator +
Exchange Administrator roles, signs in interactively with MFA). Approver: HR's leaver email (standard change).
## User stories
- US-01: As the admin, I run the tool for one leaver (by UPN) and first see a plan of every change, so I can check it.
  - AC-01.1: A dry run makes no changes and lists each planned action per object.
- US-02: The tool blocks sign-in and revokes all sessions for the leaver.
- US-03: The tool removes the leaver from all groups and removes their licences.
- US-04: The tool converts the leaver's mailbox to a shared mailbox and grants the manager Full Access.
- US-05: The tool sets an auto-reply on the leaver's mailbox naming the manager.
- US-06: The tool grants the manager access to the leaver's OneDrive.
- US-07: Re-running after a partial failure finishes the remaining steps without repeating or breaking completed ones.
  - AC-07.1: Given steps 1-3 succeeded and step 4 failed, a re-run performs only steps 4-6.
- US-08: Every run writes a log of who ran it, what was planned and what actually changed.
## Non-functional
- Runs on Windows 11 with PowerShell 7. No new infrastructure; the admin doesn't want to run servers.
EOF

cat > docs/pipeline/stack.md <<'EOF'
# Stack: PowerShell + Microsoft Graph
PowerShell 7 module + .ps1 worker + .cmd launcher; Pester tests; Microsoft Graph PowerShell SDK and
ExchangeOnlineManagement where Graph can't do the job.
(The full stack packs are omitted from this fixture. Apply current Microsoft guidance.)
EOF
