#requires -Version 7.3
[CmdletBinding(SupportsShouldProcess)]
param([switch]$LocalAccounts)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../Lab.ps1"
Initialize-LabPaths $LocalAccounts.IsPresent
if (!(Test-Path -LiteralPath $lab)) { 'No replay folder. Nothing removed.'; return }
$state = Read-LabState
# Preflight the complete tree before deleting anything. Never follow links or recurse on removal.
foreach ($item in Get-ChildItem -LiteralPath $lab -Force) {
    Assert-RegularPath $item.FullName
    if ($item.Name -eq 'owner.json') { continue }
    if (!$item.PSIsContainer -or $item.Name -notin $teams) { throw 'Unexpected item in replay root.' }
    foreach ($child in Get-ChildItem -LiteralPath $item.FullName -Force) {
        Assert-RegularPath $child.FullName
        $key = Join-Path $item.Name $child.Name
        if ($child.PSIsContainer -or !$files.ContainsKey($key) -or
            [IO.File]::ReadAllText($child.FullName) -cne $files[$key]) { throw 'Unexpected or modified replay file.' }
    }
}
$owned = @{}
if ($LocalAccounts) {
    foreach ($role in ($teams + @('Staff01','Staff02'))) {
        $entry = Get-LabPrincipal $state $role
        if (!$entry) { continue }
        if ($role -in $teams) {
            foreach ($member in Get-LocalGroupMember -SID $entry.SID) {
                if ($role -ne 'HR' -or $member.SID.Value -ne $state.sids.Staff02) { throw 'Unexpected group membership.' }
            }
        } elseif ($entry.Enabled -or $entry.LastLogon) { throw 'Account was used or enabled. Review manually.' }
        $owned[$role] = $entry.SID
    }
}
if (!$PSCmdlet.ShouldProcess('ITSupportLab replay only',"Remove generated files and $($owned.Count) local principals")) { return }
foreach ($path in $files.Keys) { [IO.File]::Delete((Join-Path $lab $path)) }
foreach ($team in $teams) {
    $dir = Join-Path $lab $team
    if ([IO.Directory]::Exists($dir)) { [IO.Directory]::Delete($dir,$false) }
}
foreach ($role in $teams) { if ($owned[$role]) { Remove-LocalGroup -SID $owned[$role] } }
foreach ($role in 'Staff01','Staff02') { if ($owned[$role]) { Remove-LocalUser -SID $owned[$role] } }
[IO.File]::Delete($marker)
[IO.Directory]::Delete($lab,$false)
'Replay removed.'
