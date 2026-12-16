#requires -Version 7.3
# Windows x64. Emit only selected fields, never raw inventory.
$ErrorActionPreference = 'Stop'
$root = 'C:\ITSupportLab\Departments'
function Record($number,$values) {
    "INC-{0:000} | {1}" -f $number,($values -join ' | ')
}
foreach ($dept in 'Finance','HR','Sales','IT') {
    $acl = Get-Acl "$root\$dept"
    $broad = @($acl.Access | Where-Object {
        $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -eq 'S-1-5-11' -and
        $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band 2) -and
        !($_.PropagationFlags -band 2)
    }).Count
    Record 1 "$dept protected=$($acl.AreAccessRulesProtected) authenticatedUsersWriteEntries=$broad"
}
$file = Get-Acl "$root\Finance\report.txt"
$rule = $file.Access | Where-Object { $_.IdentityReference.Value.EndsWith('\LAB_Finance') }
Record 1 "report group=$($rule.AccessControlType) rights=$($rule.FileSystemRights) inherited=$($rule.IsInherited)"
$members = @(Get-LocalGroupMember LAB_Finance)
Record 1 "Finance direct members=$($members.Count) HR control members=$(@(Get-LocalGroupMember LAB_HR).Count)"
$links = @(Get-NetIPInterface -AddressFamily IPv4 -ConnectionState Connected -Dhcp Enabled)
$leases = @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
    $_.InterfaceIndex -in $links.InterfaceIndex -and $_.PrefixOrigin -eq 'Dhcp' -and $_.AddressState -eq 'Preferred'
})
Record 3 "connected DHCP interfaces=$($links.Count) preferred DHCP addresses=$($leases.Count) client=$((Get-Service Dhcp).Status)"
Record 4 "enabled firewall profiles=$(@(Get-NetFirewallProfile | Where-Object Enabled -eq True).Count)"
$queues = @(Get-Printer)
$jobs = @($queues | ForEach-Object { Get-PrintJob -PrinterName $_.Name })
Record 7 "spooler=$((Get-Service Spooler).Status) queues=$($queues.Count) jobs=$($jobs.Count)"
$devices = @(Get-PnpDevice -PresentOnly)
Record 8 "present=$($devices.Count) errors=$(@($devices | Where-Object Status -eq 'Error').Count)"
$devices | Where-Object Status -eq Error | ForEach-Object {
    Record 8 "problem=$([int]$_.ConfigManagerErrorCode) category=$($_.Problem)"
}
$user = Get-LocalUser LAB_Employee01
Record 10 "enabled=$($user.Enabled) priorLogonRecorded=$($null -ne $user.LastLogon) secondaryLogon=$((Get-Service seclogon).Status)"
$events = @(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Microsoft-Windows-Search-ProfileNotify';Id=5} -MaxEvents 100 -ErrorAction SilentlyContinue | Where-Object Message -match 'LAB_Employee01')
Record 10 "Search-ProfileNotify ID 5 matches in latest 100 or fewer=$($events.Count)"
# Queue selection only. Never submit or cancel jobs.
$stale = @($queues | Where-Object Name -eq 'ITSupportLab-Retired')
$pdf = @($queues | Where-Object Name -eq 'Microsoft Print to PDF')
Record 7 "retired alias matches=$($stale.Count) PDF control matches=$($pdf.Count) status=$($pdf.PrinterStatus)"
