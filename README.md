# IT Support & Troubleshooting Lab

Personal Windows service desk lab for a fictional IT, Finance, HR and Sales office. Each ticket pairs a fictional request with a diagnostic trace, a decision and a short user update. AI assisted with design, scripting, test execution and documentation.

**15 tickets · 13 verified exercises · 1 partial investigation · 1 network simulation**

## Start with these three

- [Finance access](tickets/INC-001.md) — Reproduce write denial on a disposable file and verify readback. The existing Finance group is reviewed separately.
- [Replica conflict](tickets/INC-013.md) — Matching lengths and timestamps hid a one-byte difference. A second SHA-256 comparison confirmed recovery.
- [Export routing](tickets/INC-015.md) — A healthy socket and a passing readiness check masked a stale application route. The corrected request returned the expected record.

## Recreate the department exercise

On Windows with x64 PowerShell 7.3+ and local NTFS, open PowerShell in the extracted repository. Run setup once, inspect the baseline, then preview and run cleanup.

```powershell
./scripts/setup/Setup-Lab.ps1
./scripts/diagnostics/Inspect-Replay.ps1
./scripts/cleanup/Cleanup-Lab.ps1 -WhatIf
./scripts/cleanup/Cleanup-Lab.ps1
```

[Verified replay](evidence/replay.txt) uses real folders and inherited NTFS permissions for the caller. Finance has zero members and HR has one in a **membership model**. No administrator rights are needed. See the [lab guide](LAB-GUIDE.md) for the optional local-account version and its test limits. The replay is independent of the original workstation.

## Run locally

Tested on native Windows with NTFS and x64 PowerShell 7.7.2. From the repository root in PowerShell, run the three self-contained exercises and compare their output with [desktop](evidence/desktop.txt), [network](evidence/network.txt) and [DNS](evidence/dns.txt).

```powershell
pwsh -NoProfile -File ./scripts/diagnostics/Desktop.ps1
pwsh -NoProfile -File ./scripts/diagnostics/Network.ps1
pwsh -NoProfile -File ./scripts/diagnostics/Dns.ps1
```

See [endpoint checks](evidence/endpoint.txt) for NTFS, launcher, printing and service tests and [inventory](evidence/inventory.txt) for routing and device findings. [Host inspection](evidence/host.txt) depends on existing local accounts and folders. See the [lab guide](LAB-GUIDE.md) for prerequisites, cleanup, scope and troubleshooting.

## Incident register

| Ticket | Investigation | Evidence status |
|---|---|---|
| [INC-001](tickets/INC-001.md) | Report opens but cannot be saved | Verified |
| [INC-002](tickets/INC-002.md) | One internal name returns NXDOMAIN | Verified |
| [INC-003](tickets/INC-003.md) | Valid lease but no fallback route | Simulated |
| [INC-004](tickets/INC-004.md) | Business endpoint refuses TCP | Verified |
| [INC-005](tickets/INC-005.md) | Repeated scans delay an export | Verified |
| [INC-006](tickets/INC-006.md) | Startup exit after configuration edit | Verified |
| [INC-007](tickets/INC-007.md) | Retired print preset blocks A4 layout | Verified |
| [INC-008](tickets/INC-008.md) | Present device lacks driver metadata | Partially Verified |
| [INC-009](tickets/INC-009.md) | Export exceeds workspace budget | Verified |
| [INC-010](tickets/INC-010.md) | Launcher depends on the working directory | Verified |
| [INC-011](tickets/INC-011.md) | Service monitor reports a missing spooler | Verified |
| [INC-012](tickets/INC-012.md) | German sales CSV loses columns | Verified |
| [INC-013](tickets/INC-013.md) | Replica differs despite matching metadata | Verified |
| [INC-014](tickets/INC-014.md) | Truncated TCP response | Verified |
| [INC-015](tickets/INC-015.md) | Healthy service rejects an export | Verified |

Verified means the stated local check passed. Partially Verified means a live cause or remediation remains open. Simulated means the network decision used a modified copy of a live route table. No ticket represents customer work.

## Technical scope

Local users and groups, NTFS inheritance, Windows services, application logs, PnP status, print queues, IPv4, DHCP inventory, host resolution, firewall profile inspection, TCP streams and file integrity. Tools include PowerShell, Windows event queries, icacls, .NET sockets and Git.

No domain, cloud tenant, SMB share, live DNS outage, production service changes or physical print test. The local CSV and replica exercises cover desktop support without claiming Microsoft 365 or OneDrive administration.
