#requires -Version 7.3
using namespace System.Net
using namespace System.Net.Sockets
$ErrorActionPreference = 'Stop'
# Fixed DNS A question for payroll.test. and one control record.
$loop = [IPAddress]::Loopback
$server = [UdpClient]::new([IPEndPoint]::new($loop,0))
$client = [UdpClient]::new([IPEndPoint]::new($loop,0))
try {
    $client.Connect($server.Client.LocalEndPoint)
    $client.Client.ReceiveTimeout = $server.Client.ReceiveTimeout = 1500
    $zone = @{ 'status.test' = 41 }
    function ResolveLab($name,$id,$expected) {
        [byte[]]$query = 0,$id,1,0,0,1,0,0,0,0,0,0
        foreach ($label in $name.Split('.')) {
            $query += [byte]$label.Length
            $query += [Text.Encoding]::ASCII.GetBytes($label)
        }
        $query += [byte[]](0,0,1,0,1)
        [void]$client.Send($query,$query.Length)
        $peer = [IPEndPoint]::new([IPAddress]::Any,0)
        $q = $server.Receive([ref]$peer)
        if (!$peer.Equals($client.Client.LocalEndPoint) -or ![Linq.Enumerable]::SequenceEqual[byte]($query,$q)) {
            throw 'Unexpected DNS question'
        }
        $last = $zone[$name]
        $rcode = if ($last) { 0 } else { 3 }
        # Authoritative answer, zero TTL, compressed owner name pointing to byte 12.
        [byte[]]$reply = @($q[0],$q[1],133,$rcode,0,1,0,[int][bool]$last,0,0,0,0) + $q[12..($q.Length-1)]
        if ($last) { $reply += [byte[]](192,12,0,1,0,1,0,0,0,0,0,4,127,0,0,$last) }
        [void]$server.Send($reply,$reply.Length,$peer)
        $r = $client.Receive([ref]$peer)
        $code = $r[3] -band 15
        $value = if ($code -eq 3 -and !$r[7]) { 'NXDOMAIN' }
        elseif (!$code -and $r[7] -eq 1) { $r[-4..-1] -join '.' }
        if ($r[1] -ne $id -or !($r[2] -band 128) -or $value -ne $expected) { throw 'Unexpected DNS answer' }
        "INC-002 | UDP id=$id A $name RCODE=$code answers=$($r[7]) result=$value"
    }
    ResolveLab 'status.test' 1 '127.0.0.41'
    ResolveLab 'payroll.test' 2 'NXDOMAIN'
    $zone['payroll.test'] = 42
    ResolveLab 'payroll.test' 3 '127.0.0.42'
    ResolveLab 'status.test' 4 '127.0.0.41'
} finally {
    $client.Dispose()
    $server.Dispose()
}
