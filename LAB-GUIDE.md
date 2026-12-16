# Lab guide

## Choose a test boundary

Use a normal x64 PowerShell 7 session on Windows. The exercises use built-in Windows modules and .NET. Run from a local checkout with a writable local TEMP directory and several MiB free. No setup script, elevated shell or policy override is required for the portable exercises.

| Script | Input and isolation | Expected check |
|---|---|---|
| [Desktop](scripts/diagnostics/Desktop.ps1) | Unique temporary directory, small synthetic files, child pwsh processes under the caller | Eight incident lines and directory removal |
| [Network](scripts/diagnostics/Network.ps1) | Documentation subnets for arithmetic, one ephemeral IPv4 loopback port for traffic | Four incident lines and a closed listener |
| [Dns](scripts/diagnostics/Dns.ps1) | Two loopback UDP sockets and a fixed in-memory zone | Four responses including one NXDOMAIN |
| [Endpoint](scripts/diagnostics/Endpoint.ps1) | NTFS TEMP, Windows printing and SCM | Four checks, no spooler changes |
| [Inventory](scripts/diagnostics/Inventory.ps1) | Live DHCP, routing and driver metadata | Conditional observations by host |
| [Inspect](scripts/diagnostics/Inspect.ps1) | Read-only local inventory, specific to this workstation | Filtered observations, no automatic repair |

Run the commands in the [README](README.md) separately. Each portable exercise script throws on a failed check. Check $LASTEXITCODE immediately after each command. A zero exit and matching trace lines are the normal result. Times vary. Search evidence files by ticket ID. Snapshots contain selected output from successful runs, including an additional printer lookup from a repeat run.

## Recreate INC-001 on another PC

Run the [setup](scripts/setup/Setup-Lab.ps1), [replay inspection](scripts/diagnostics/Inspect-Replay.ps1) and [cleanup](scripts/cleanup/Cleanup-Lab.ps1) sequence in the README using the same Windows identity. Keep [Lab.ps1](scripts/Lab.ps1) alongside the script directories. Use a standard session for the default mode. No download or execution policy change is required by these scripts.

The default location is %LOCALAPPDATA%\ITSupportLab-Replay-v1. Setup creates Finance, HR, Sales and IT, two synthetic documents and a local ownership marker. The marker contains model membership counts via lists. NTFS grants apply to the caller. Inspection checks inherited Modify on the report. It does not evaluate effective access. For the controlled denied-write exercise, run Endpoint.ps1 separately on a compatible machine.

### Optional real local identities — Not Tested end to end

Only on an approved, non-domain-controller test workstation with the LocalAccounts module, review the scripts and use an elevated x64 PowerShell session. Use the same switch throughout. Do not run this mode on a managed PC without approval.

```powershell
./scripts/setup/Setup-Lab.ps1 -LocalAccounts
./scripts/diagnostics/Inspect-Replay.ps1 -LocalAccounts
./scripts/cleanup/Cleanup-Lab.ps1 -LocalAccounts -WhatIf
./scripts/cleanup/Cleanup-Lab.ps1 -LocalAccounts
```

This mode uses the Program Files known folder and the same replay folder name. It creates four randomly prefixed department groups and two disabled local users with generated passwords. Staff02 joins HR. Finance remains empty. Each department gets a group Modify entry. No interactive sign-in, restricted departmental isolation or production policy is assumed. The non-admin guard was tested. Creation and removal of local principals were not exercised on the authoring PC.

### Recovery

Setup refuses an existing path. Cleanup checks the ownership marker, allowed paths and synthetic text. It refuses unexpected files, changed text and reparse points. Native mode also checks principal descriptions and saved SIDs. Keep owner.json private and intact. Preview with -WhatIf first. Never store personal data here. If interrupted, retry cleanup in the same mode. If ownership cannot be verified or creation stopped before a SID was recorded, review the specific generated resources with an administrator. Do not delete unrelated accounts or the original department tree.

Inspect.ps1 below is for the original host only. Use Inspect-Replay.ps1 for either replay mode. Printer, device and network observations elsewhere in this guide depend on the machine.

## Existing host

The original workstation already had C:\ITSupportLab with Applications, Logs, Temp and Departments. Departments contains Finance, HR, Sales and IT. The inspection expects Finance\report.txt and the local groups LAB_Finance and LAB_HR. LAB_Sales and LAB_Employee02 also existed. LAB_Employee01 is the Finance test identity. No IT group is assumed.

On a matching machine with LocalAccounts, NetTCPIP, NetSecurity, PrintManagement, PnpDevice and Application log access, run

```powershell
pwsh -NoProfile -File ./scripts/diagnostics/Inspect.ps1
```

Skip this step if the prerequisites are absent. An inventory error is a missing observation. The optional profile event search suppresses empty-query errors, so a zero count alone cannot rule out a logon. Printer names and service states vary.

For INC-001, compare the directory and file with icacls locally. The initial manual review found an inherited Finance entry on the file. The script counts allow entries for Authenticated Users with the write-data bit applying to the directory itself. A protected ACL blocks inheritance from its parent. Neither check calculates effective access. Do not publish raw listings. No files are shared over SMB.

For INC-010, the prior RunAs error text was unavailable. The path probe changes only a child process working directory. It cannot verify another user's token. Record the exact error privately before considering any approved interactive retest.

## Reading the experiments

P2 indicates a blocked workflow or integrity risk. P3 covers isolated issues with a workaround or uncertain impact. Priorities reflect fictional scope. In a real queue, confirm urgency, affected users and available alternatives.

- INC-002 first checks hostname syntax. Dns.ps1 then uses a fixed-format A query and reply over UDP. The initial nslookup attempt produced no observed test question on the selected port. The final script controls both peers, so it cannot validate the Windows DNS Client.
- INC-003 supplements the fixed /24 example with a live route lookup and an offline longest-prefix comparison. Only the copy loses its default route.
- INC-004, 014 and 015 share a tiny line-based TCP responder. It replies once per connection. The original implementation called Start after a manual bind and returned an invalid argument. Using Listen on the bound socket fixed that step. A subsequent peer comparison failed with the default client. Explicit IPv4 clients passed the endpoint check.
- INC-005 measures repeated logical work. INC-006 records a controlled parser exit. INC-009 checks a software budget. INC-011 holds a private handle. These avoid resource exhaustion, forced crashes and service interruption.
- INC-007 tests driver layout without printing. INC-008 cross-checks device properties with driver inventory. INC-012 and 013 use synthetic local records.

## Additional workstation checks

Run these separately after reading the prerequisites. Both are independent of the department folders.

```powershell
pwsh -NoProfile -File ./scripts/diagnostics/Endpoint.ps1
pwsh -NoProfile -File ./scripts/diagnostics/Inventory.ps1
```

Endpoint requires a local NTFS temporary directory, Microsoft Print to PDF with A4 support, a running Spooler with a distinct display name and running dependencies. It sets a temporary WriteData denial on one newly generated file for the caller, removes it and verifies a write. No existing ACL changes. INC-010 uses exit 21 for a missing input. INC-011 expects sc.exe to reject the display name with 1060. The independent file lock exercise in Desktop.ps1 remains a comparison.

Inventory requires Windows networking, CIM and PnP cmdlets. The route replay needs an active DHCP lease and a default route selected for the documentation address. It uses no remote connection. Device details appear only for present error devices. A missing line is inconclusive. The inventory control checks metadata availability only. Keep hardware IDs private.

## Cleanup and publication

The scripts release sockets and remove their own temporary tree in finally blocks. If the shell is forcibly terminated, inspect the current user's TEMP directory for an ITSupportLab- directory created during that run. Verify its contents against Desktop.ps1 before removing only that directory. Never delete the existing lab root.

Keep new captures outside Git until reviewed. Exclude identities, raw event messages, addresses, device identifiers, secrets and personal paths. Check the staged diff and commit identity before sharing. Leave unexecuted extensions marked Not Tested.
