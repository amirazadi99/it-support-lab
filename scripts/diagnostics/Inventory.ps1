#requires -Version 7.3
$ErrorActionPreference = 'Stop'
# Join DHCP configuration, live addresses and default routes by interface index.
$cfg = @(Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -and $_.DHCPEnabled })
$addresses = @(Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp -AddressState Preferred)
$routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0')
foreach ($c in $cfg) {
    $lease = @($addresses | Where-Object InterfaceIndex -eq $c.InterfaceIndex)
    if (!$lease.Count) { continue }
    $defaults = @($routes | Where-Object InterfaceIndex -eq $c.InterfaceIndex)
    $valid = $c.DHCPLeaseObtained -le (Get-Date) -and $c.DHCPLeaseExpires -gt (Get-Date)
    $agree = @($defaults | Where-Object { $_.NextHop -in $c.DefaultIPGateway }).Count -gt 0
    "INC-003 | preferred=$($lease.Count) lease current=$valid default routes=$($defaults.Count) next hop matches configured gateway=$agree"
    if (!$valid -or !$agree) { continue }
    # Compare a routing decision in memory with Windows' own route lookup. No packets sent.
    $target = '192.0.2.77'
    $live = Find-NetRoute -RemoteIPAddress $target | Where-Object DestinationPrefix
    if ($live.InterfaceIndex -ne $c.InterfaceIndex -or $live.DestinationPrefix -ne '0.0.0.0/0') {
        "INC-003 | different route selected, skip snapshot"
        continue
    }
    $table = @(Get-NetRoute -InterfaceIndex $c.InterfaceIndex -AddressFamily IPv4)
    function BestPrefix($rows,$destination) {
        $bits = { param($ip) (([ipaddress]$ip).GetAddressBytes() | ForEach-Object { [Convert]::ToString($_,2).PadLeft(8,'0') }) -join '' }
        $dest = & $bits $destination
        $best = -1
        foreach ($row in $rows) {
            $network,$size = $row.DestinationPrefix.Split('/')
            if ($dest.StartsWith((& $bits $network).Substring(0,[int]$size))) {
                $best = [Math]::Max($best,[int]$size)
            }
        }
        return $best
    }
    $broken = @($table | Where-Object DestinationPrefix -ne '0.0.0.0/0')
    $local = BestPrefix $broken $lease[0].IPAddress
    $missing = BestPrefix $broken $target
    $restored = BestPrefix ($broken + $defaults) $target
    if ($local -lt 1 -or $missing -ne -1 -or $restored -ne 0) { throw 'Unexpected route decision' }
    "INC-003 | Windows selected /0 | snapshot without default local address match=/$local remote match=none | restored remote=/$restored"
}

$devices = @(Get-PnpDevice -PresentOnly -Status ERROR -ErrorAction SilentlyContinue)
$drivers = @(Get-CimInstance Win32_PnPSignedDriver)
foreach ($device in $devices) {
    $properties = Get-PnpDeviceProperty -InstanceId $device.InstanceId
    function ReadProperty($key) {
        ($properties | Where-Object KeyName -eq "DEVPKEY_Device_$key").Data
    }
    $matches = @($drivers | Where-Object DeviceID -eq $device.InstanceId)
    $inf = @($matches | Where-Object InfName).Count
    $versions = @($matches | Where-Object DriverVersion).Count
    "INC-008 | present=$(ReadProperty IsPresent) code=$(ReadProperty ProblemCode) hardware IDs available=$([bool](ReadProperty HardwareIds)) driver rows=$($matches.Count) INF populated=$inf version populated=$versions"
}
$healthy = @($drivers | Where-Object { $_.InfName -and $_.DriverVersion } | Select-Object -First 1)
"INC-008 | inventory control with both fields=$($healthy.Count -eq 1)"
