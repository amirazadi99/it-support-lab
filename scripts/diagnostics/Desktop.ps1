#requires -Version 7.3
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
function Check($id,$ok,$detail) {
    if (!$ok) { throw "INC-$id failed: $detail" }
    "INC-$id | $detail"
}
$dir = [IO.Directory]::CreateTempSubdirectory('ITSupportLab-').FullName
try {
    # Reject a URL in a hostname field before sending any query.
    $bad = [Uri]::CheckHostName('http://localhost:8080/')
    $name = ([uri]'http://localhost:8080/').DnsSafeHost
    $ips = [Net.Dns]::GetHostAddresses($name)
    Check '002' ($bad -eq 'Unknown' -and '127.0.0.1' -in $ips.IPAddressToString) "URL as host=$bad corrected=$name IPv4 loopback resolved"

    $data = "$dir\export.bin"
    [IO.File]::WriteAllBytes($data,[byte[]]::new(1MB))
    function ScanFiles($paths) {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $hashes = @(foreach ($path in $paths) { (Get-FileHash $path).Hash })
        $timer.Stop()
        [pscustomobject]@{Reads=$hashes.Count; Unique=@($hashes | Sort-Object -Unique).Count; Milliseconds=$timer.ElapsedMilliseconds}
    }
    $batch = @($data) * 32
    $before = ScanFiles $batch
    $after = ScanFiles ($batch | Sort-Object -Unique)
    Check '005' ($before.Reads -eq 32 -and $after.Reads -eq 1 -and $before.Unique -eq $after.Unique) "before=$before after=$after"

    # A handled startup failure in a separate process. No system crash dump.
    $worker = "$dir\worker.ps1"
    @'
try {
    $config = Get-Content "$PSScriptRoot\settings.json" -Raw | ConvertFrom-Json -ErrorAction Stop
    if ($config.mode -ne 'preview') { throw 'mode' }
    'READY'
} catch {
    "startup: $($_.FullyQualifiedErrorId)" | Set-Content "$PSScriptRoot\app.log"
    exit 12
}
'@ | Set-Content $worker
    '{"mode":' | Set-Content "$dir\settings.json"
    & "$PSHOME\pwsh.exe" -NoProfile -File $worker
    $fail = $LASTEXITCODE
    $log = Get-Content "$dir\app.log"
    '{"mode":"preview"}' | Set-Content "$dir\settings.json"
    $result = & "$PSHOME\pwsh.exe" -NoProfile -File $worker
    Check '006' ($fail -eq 12 -and $log -match 'Json' -and $result -eq 'READY' -and !$LASTEXITCODE) "exit=$fail log=$log retry=$result exit=$LASTEXITCODE"

    $cache = "$dir\stale.cache"
    [IO.File]::WriteAllBytes($cache,[byte[]]::new(768KB))
    function FreeBudget { 2MB - (Get-ChildItem $dir -File | Measure-Object Length -Sum).Sum }
    $free = FreeBudget
    $diskOK = (Get-PSDrive -Name ($dir.Substring(0,1))).Free -gt 1MB
    Remove-Item -LiteralPath $cache
    $available = FreeBudget
    if ($available -ge 512KB) { [IO.File]::WriteAllBytes("$dir\new.bin",[byte[]]::new(512KB)) }
    Check '009' ($diskOK -and $free -lt 512KB -and (Get-Item "$dir\new.bin").Length -eq 512KB) "volume above 1 MiB=$diskOK budget bytes=$free reclaimed=786432 available=$available wrote=524288"

    $probe = "$dir\probe.ps1"
    'if (Test-Path -LiteralPath ./settings.json) { "FOUND" } else { "MISSING" }' | Set-Content $probe
    $empty = New-Item -ItemType Directory "$dir\empty"
    $shell = "$PSHOME\pwsh.exe"
    $wrong = & $shell -NoProfile -WorkingDirectory $empty.FullName -File $probe
    $right = & $shell -NoProfile -WorkingDirectory $dir -File $probe
    Check '010' ($wrong -eq 'MISSING' -and $right -eq 'FOUND') "same identity relative lookup=$wrong explicit correct directory=$right"

    $lock = [IO.File]::Open($data,'Open','ReadWrite','None')
    $code = 0
    try {
        try { [IO.File]::OpenRead($data).Dispose() }
        catch { $code = $_.Exception.GetBaseException().HResult -band 65535 }
    } finally { $lock.Dispose() }
    $stream = [IO.File]::OpenRead($data)
    try { $bytes = $stream.Length } finally { $stream.Dispose() }
    Check '011' ($code -eq 32 -and $bytes -eq 1MB) "exclusive handle Win32=$code retry length=$bytes"

    $csv = "$dir\sales.csv"
    'Team;Total','Sales;12,50' | Set-Content $csv
    $row = Import-Csv $csv
    $fixed = Import-Csv $csv -Delimiter ';'
    $amount = [decimal]::Parse($fixed.Total,[cultureinfo]'de-DE')
    Check '012' ($null -eq $row.Team -and $fixed.Team -eq 'Sales' -and $amount -eq 12.5) "default Team missing corrected=$($fixed.Team) cents=$($amount*100)"

    $copy = "$dir\replica.bin"
    Copy-Item $data $copy
    $file = [IO.File]::OpenWrite($copy)
    try { $file.WriteByte(1) } finally { $file.Dispose() }
    (Get-Item $copy).LastWriteTimeUtc = (Get-Item $data).LastWriteTimeUtc
    $same = (Get-Item $copy).Length -eq (Get-Item $data).Length
    $stamp = (Get-Item $copy).LastWriteTimeUtc -eq (Get-Item $data).LastWriteTimeUtc
    $sourceHash = (Get-FileHash $data).Hash
    $diff = (Get-FileHash $copy).Hash -ne $sourceHash
    Move-Item $copy "$dir\conflict.bin"
    Copy-Item $data $copy
    $match = (Get-FileHash $copy).Hash -eq $sourceHash
    Check '013' ($same -and $stamp -and $diff -and $match) "equal size=$same equal mtime=$stamp hash mismatch=$diff restored match=$match"
} finally {
    Remove-Item -LiteralPath $dir -Recurse -Force
}
"Temporary directory removed=$(!(Test-Path $dir))"
