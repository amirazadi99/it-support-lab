#requires -Version 7.3
param([switch]$LocalAccounts)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../Lab.ps1"
Initialize-LabPaths $LocalAccounts.IsPresent
$state = Read-LabState
if (!$state.ready) { throw 'Setup incomplete.' }
foreach ($team in $teams) { Assert-RegularPath (Join-Path $lab $team) }
$finance = @($state.Finance).Count
$hr = @($state.HR).Count
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
$mode = 'model'
if ($LocalAccounts) {
    $mode = 'local'
    foreach ($role in ($teams + @('Staff01','Staff02'))) {
        $obj = Get-LabPrincipal $state $role
        if (!$obj -or $obj.Enabled) { throw 'Missing principal or unexpectedly enabled account.' }
    }
    $sid = (Get-LabPrincipal $state Finance).SID
    $finance = @(Get-LocalGroupMember -SID $sid).Count
    $members = @(Get-LocalGroupMember -SID (Get-LabPrincipal $state HR).SID)
    $hr = $members.Count
    if ($members.SID.Value -notcontains $state.sids.Staff02) { throw 'Missing HR control member.' }
}
$report = Join-Path $lab 'Finance\report.txt'
Assert-RegularPath $report
$rules = (Get-Acl -LiteralPath $report).GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])
$modify = [Security.AccessControl.FileSystemRights]::Modify
$grant = @($rules | Where-Object {
    $_.IdentityReference -eq $sid -and $_.IsInherited -and $_.AccessControlType -eq 'Allow' -and
    ($_.FileSystemRights -band $modify) -eq $modify
}).Count -gt 0
"INC-001 | membership=$mode Finance=$finance HR=$hr report inherited Modify=$grant"
if (!$grant -or $finance -ne 0 -or $hr -ne 1) { throw 'Unexpected replay baseline.' }
