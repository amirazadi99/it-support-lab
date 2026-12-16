# Lab guide

## Choose a test boundary

Use a normal x64 PowerShell 7 session on Windows. The exercises use built-in Windows modules and .NET. Run from a local checkout with a writable local TEMP directory and several MiB free. No setup script, elevated shell or policy override is required for the portable exercises.

| Script | Input and isolation | Expected check |
|---|---|---|
| [Desktop](scripts/diagnostics/Desktop.ps1) | Unique temporary directory, small synthetic files, child pwsh processes under the caller | Eight incident lines and directory removal |
| [Network](scripts/diagnostics/Network.ps1) | Documentation subnets for arithmetic, one ephemeral IPv4 loopback port for traffic | Four incident lines and a closed listener |
| [Inspect](scripts/diagnostics/Inspect.ps1) | Read-only local inventory, specific to this workstation | Filtered observations, no automatic repair |

Run the commands in the [README](README.md) separately. Each portable script throws on a failed check. Check $LASTEXITCODE immediately after each command. A zero exit and both cleanup indicators set to True are the normal result. Times vary. Search evidence files by ticket ID. Snapshots contain selected output from successful runs, including an additional printer lookup from a repeat run.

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

- INC-002 checks hostname syntax and local resolution. No external lookup is needed.
- INC-003 tests only a conventional /24 prefix comparison. The host lease is independent context.
- INC-004, 014 and 015 share a tiny line-based TCP responder. It replies once per connection. The original implementation called Start after a manual bind and returned an invalid argument. Using Listen on the bound socket fixed that step. A subsequent peer comparison failed with the default client. Explicit IPv4 clients passed the endpoint check.
- INC-005 measures repeated logical work. INC-006 records a controlled parser exit. INC-009 checks a software budget. INC-011 holds a private handle. These avoid resource exhaustion, forced crashes and service interruption.
- INC-007 checks alias resolution only. INC-008 stops at diagnosis. INC-012 and 013 use synthetic local records.

## Cleanup and publication

The scripts release sockets and remove their own temporary tree in finally blocks. If the shell is forcibly terminated, inspect the current user's TEMP directory for an ITSupportLab- directory created during that run. Verify its contents against Desktop.ps1 before removing only that directory. Never delete the existing lab root.

Keep new captures outside Git until reviewed. Exclude identities, raw event messages, addresses, device identifiers, secrets and personal paths. Check the staged diff and commit identity before sharing. Leave unexecuted extensions marked Not Tested.
