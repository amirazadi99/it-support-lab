#requires -Version 7.3
# Shared scope for setup, inspection and cleanup. No user-supplied paths.
function Initialize-LabPaths([bool]$Native) {
    if (!$IsWindows -or ![Environment]::Is64BitProcess) { throw 'Use x64 PowerShell on Windows.' }
    $admin = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator' -as [Security.Principal.WindowsBuiltInRole])
    if ($Native) {
        if (!$admin) { throw 'LocalAccounts mode requires an approved elevated session.' }
        Import-Module Microsoft.PowerShell.LocalAccounts
        $base = [Environment]::GetFolderPath('ProgramFiles')
    } else {
        $base = [Environment]::GetFolderPath('LocalApplicationData')
    }
    if (!$base -or (Get-Item -LiteralPath $base).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw 'A regular local base directory is required.'
    }
    $script:lab = Join-Path $base 'ITSupportLab-Replay-v1'
    $script:marker = Join-Path $lab 'owner.json'
    $script:teams = 'Finance','HR','Sales','IT'
    $script:files = @{'Finance\report.txt'='Synthetic closing report'; 'HR\employees.txt'='Synthetic employee list'}
}
function Assert-RegularPath($Path) {
    if ((Get-Item -LiteralPath $Path -Force).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw 'Unexpected link. Stop and review the replay folder.'
    }
}
function Read-LabState {
    Assert-RegularPath $lab
    Assert-RegularPath $marker
    $state = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json -AsHashtable
    if ($state.format -cne 'ITSupportLab-Replay-v1' -or $state.id -cnotmatch '^[a-f0-9]{10}$') { throw 'Invalid ownership marker.' }
    return $state
}
function Get-LabName($state,$role) { 'IL' + $state.id + '_' + $role }
function Get-LabPrincipal($state,$role) {
    $name = Get-LabName $state $role
    $entry = if ($role -in $teams) {
        Get-LocalGroup | Where-Object Name -eq $name
    } else {
        Get-LocalUser | Where-Object Name -eq $name
    }
    if ($entry -and ($entry.Description -cne "ITSupportLab replay $($state.id)" -or
        $entry.SID.Value -ne $state.sids[$role])) { throw "Ownership mismatch for $role" }
    return $entry
}
