#requires -Version 7.3
using namespace System.Net
using namespace System.Net.Sockets
$ErrorActionPreference = 'Stop'
# Synthetic /24 desk profile. Compare prefixes without touching an adapter.
function OnLink([ipaddress]$address,[ipaddress]$router) {
    ($address.GetAddressBytes()[0..2] -join '.') -eq ($router.GetAddressBytes()[0..2] -join '.')
}
$bad = OnLink '192.0.2.40' '198.51.100.1'
$good = OnLink '192.0.2.40' '192.0.2.1'
if ($bad -or !$good) { throw 'Prefix test failed' }
"INC-003 | fixture /24 gateway on link=$bad corrected=$good"

$loop = [IPAddress]::Loopback
$listener = [TcpListener]::new($loop,0)
try {
    # Reserve a port without listening. Start the very same socket after the negative test.
    $listener.Server.Bind([IPEndPoint]::new($loop,0))
    $port = $listener.Server.LocalEndPoint.Port
    $test = [TcpClient]::new([AddressFamily]::InterNetwork)
    try { $test.Connect($loop,$port); throw 'Unexpected listener' }
    catch [SocketException] { $failure = $_.Exception.GetBaseException().SocketErrorCode }
    finally { $test.Dispose() }
    if ($failure -ne 'ConnectionRefused') { throw "Unexpected result $failure" }
    $listener.Server.Listen(4)
    function Exchange($route) {
        $client = [TcpClient]::new([AddressFamily]::InterNetwork)
        $peer = $null
        try {
            $client.Connect($loop,$port)
            $peer = $listener.Server.Accept()
            if (!$peer.RemoteEndPoint.Equals($client.Client.LocalEndPoint)) { throw 'Unexpected peer' }
            $rx = $client.GetStream()
            $tx = [NetworkStream]::new($peer)
            $rx.ReadTimeout = $tx.ReadTimeout = 2000
            $rx.Write([Text.Encoding]::ASCII.GetBytes("$route`n"))
            $reader = [IO.StreamReader]::new($tx)
            $request = $reader.ReadLine()
            $reply = switch ($request) {
                '/health' { '200 READY' }
                '/v2/export' { '200 CSV:42' }
                default { '404 ROUTE' }
            }
            # Delay the second write until the first read completes.
            $bytes = [Text.Encoding]::ASCII.GetBytes($reply)
            $tx.Write($bytes,0,3)
            $buf = [byte[]]::new(64)
            $first = $rx.Read($buf,0,64)
            $tx.Write($bytes,3,$bytes.Length-3)
            $peer.Shutdown([SocketShutdown]::Send)
            $count = $first
            while (($n = $rx.Read($buf,$count,64-$count)) -gt 0) { $count += $n }
            [pscustomobject]@{First=$first; Total=$count; Body=[Text.Encoding]::ASCII.GetString($buf,0,$count)}
        } finally {
            if ($peer) { $peer.Dispose() }
            $client.Dispose()
        }
    }
    $health = Exchange '/health'
    if ($health.Body -ne '200 READY') { throw 'Health probe failed' }
    "INC-004 | IPv4 loopback before=$failure same port after=$($health.Body)"
    $old = Exchange '/v1/export'
    $new = Exchange '/v2/export'
    if ($new.First -gt 3 -or $new.Total -ne 10 -or $new.Body -ne '200 CSV:42') { throw 'Incomplete response' }
    "INC-014 | first read bytes=$($new.First) through EOF=$($new.Total) payload=$($new.Body)"
    if ($old.Body -ne '404 ROUTE') { throw 'Expected route rejection' }
    "INC-015 | health=$($health.Body) v1=$($old.Body) v2=$($new.Body)"
} finally { $listener.Server.Dispose() }
"Listener stopped=$($listener.Server.SafeHandle.IsClosed)"
