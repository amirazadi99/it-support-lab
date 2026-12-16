#requires -Version 7.3
param([switch]$LocalAccounts)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../Lab.ps1"
Initialize-LabPaths $LocalAccounts.IsPresent
if (Test-Path -LiteralPath $lab) { throw 'Replay path already exists. Inspect it before cleanup. Nothing overwritten.' }
# New-Item without Force reserves a fresh tree. Record ownership before provisioning.
New-Item -ItemType Directory -Path $lab | Out-Null
$state = @{format='ITSupportLab-Replay-v1'; id=[guid]::NewGuid().ToString('N').Substring(0,10)
    sids=@{}; ready=$false; Finance=@(); HR=@('Staff02')}
function Save-State { $state | ConvertTo-Json | Set-Content -LiteralPath $marker }
Save-State
try {
    if ($LocalAccounts) {
        $description = "ITSupportLab replay $($state.id)"
        foreach ($role in ($teams + @('Staff01','Staff02'))) {
            $name = Get-LabName $state $role
            if ($role -in $teams) {
                $obj = New-LocalGroup -Name $name -Description $description
            } else {
                # Disabled identities for membership inspection only. No reusable password.
                $secret = [securestring]::new()
                try {
                    foreach ($ch in ('Aa1!' + [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(24))).ToCharArray()) {
                        $secret.AppendChar($ch)
                    }
                    $obj = New-LocalUser -Name $name -Description $description -Disabled -Password $secret
                } finally { $secret.Dispose() }
            }
            $state.sids[$role] = $obj.SID.Value
            Save-State
        }
        Add-LocalGroupMember -Name (Get-LabName $state HR) -Member (Get-LabPrincipal $state Staff02)
    }
    foreach ($team in $teams) {
        $folder = New-Item -ItemType Directory -Path (Join-Path $lab $team)
        $acl = Get-Acl -LiteralPath $folder.FullName
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
        if ($LocalAccounts) { $sid = (Get-LabPrincipal $state $team).SID }
        $grant = [Security.AccessControl.FileSystemAccessRule]::new($sid,'Modify','ContainerInherit,ObjectInherit','None','Allow')
        $acl.AddAccessRule($grant)
        Set-Acl -LiteralPath $folder.FullName -AclObject $acl
    }
    foreach ($path in $files.Keys) {
        [IO.File]::WriteAllText((Join-Path $lab $path),$files[$path])
    }
    $state.ready = $true
    Save-State
    "Replay ready | departments=4 files=2 localAccounts=$($LocalAccounts.IsPresent)"
} catch {
    Write-Warning 'Incomplete setup. Run Cleanup-Lab.ps1 in the same mode. Review any ownership mismatch manually.'
    throw
}
