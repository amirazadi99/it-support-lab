#requires -Version 7.3
using namespace System.Security.AccessControl
$ErrorActionPreference = 'Stop'
$root = [IO.Directory]::CreateTempSubdirectory('ITSupportLab-').FullName
try {
    $file = Join-Path $root 'report.txt'
    [IO.File]::WriteAllText($file,'draft')
    $acl = Get-Acl $file
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent().User
    # Block writes to this disposable file only. Keep delete and ACL control.
    $rule = [FileSystemAccessRule]::new($identity,'WriteData','Deny')
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $file -AclObject $acl
    $errorCode = 0
    try { [IO.File]::WriteAllText($file,'edited') }
    catch { $errorCode = $_.Exception.GetBaseException().HResult -band 65535 }
    if ($errorCode -ne 5 -or [IO.File]::ReadAllText($file) -ne 'draft') { throw 'Expected read-only access' }
    $acl.RemoveAccessRuleSpecific($rule)
    Set-Acl -LiteralPath $file -AclObject $acl
    [IO.File]::WriteAllText($file,'edited')
    if ([IO.File]::ReadAllText($file) -ne 'edited') { throw 'Edit failed' }
    "INC-001 | same caller read=OK writeWin32=$errorCode after removing test deny write+readback=OK"

    # Recreate a shortcut whose Start in directory differs from the script folder.
    $other = New-Item -ItemType Directory "$root\empty"
    $probe = "$root\launch.ps1"
    @'
param([switch]$Relative)
$path = if ($Relative) { './report.txt' } else { Join-Path $PSScriptRoot 'report.txt' }
if (!(Test-Path -LiteralPath $path)) { exit 21 }
if ([IO.File]::ReadAllText((Resolve-Path $path).Path) -ne 'edited') { exit 22 }
exit 0
'@ | Set-Content $probe
    $shell = "$PSHOME\pwsh.exe"
    & $shell -NoProfile -WorkingDirectory $other.FullName -File $probe -Relative
    $bad = $LASTEXITCODE
    & $shell -NoProfile -WorkingDirectory $root -File $probe -Relative
    $control = $LASTEXITCODE
    & $shell -NoProfile -WorkingDirectory $other.FullName -File $probe
    $fixed = $LASTEXITCODE
    if ($bad -ne 21 -or $control -or $fixed) { throw 'Launch matrix failed' }
    "INC-010 | relative wrong cwd=$bad relative correct cwd=$control script-relative wrong cwd=$fixed"

    Add-Type -AssemblyName System.Drawing.Common
    $printer = [Drawing.Printing.PrinterSettings]::new()
    $printer.PrinterName = 'ITSupportLab-Retired'
    if ($printer.IsValid) { throw 'Reserved test alias exists' }
    $printer.PrinterName = 'Microsoft Print to PDF'
    if (!$printer.IsValid) { throw 'PDF queue unavailable' }
    $forms = $printer.PaperSizes
    $a4 = $forms | Where-Object Kind -eq A4 | Select-Object -First 1
    if (!$a4) { throw 'No A4 support' }
    $page = $printer.DefaultPageSettings
    $page.PaperSize = $a4
    $graphics = $printer.CreateMeasurementGraphics($page)
    try { $width = $graphics.VisibleClipBounds.Width } finally { $graphics.Dispose() }
    if ($width -le 0 -or $page.PaperSize.Kind -ne 'A4') { throw 'Page layout unavailable' }
    "INC-007 | retired valid=False PDF valid=True forms=$($forms.Count) A4 measurement context usable=True"
} finally { Remove-Item -LiteralPath $root -Recurse -Force }

# Compare a service's localized display name with its actual SCM key.
$svc = Get-Service -Name Spooler
$sc = "$env:SystemRoot\System32\sc.exe"
& $sc query $svc.DisplayName | Out-Null
$bad = $LASTEXITCODE
& $sc query $svc.Name | Out-Null
$good = $LASTEXITCODE
$deps = @($svc.ServicesDependedOn)
$up = @($deps | Where-Object Status -eq Running).Count
if ($bad -ne 1060 -or $good -or $svc.Status -ne 'Running' -or $up -ne $deps.Count) { throw 'Unexpected SCM state' }
"INC-011 | sc display name exit=$bad key exit=$good state=$($svc.Status) start=$($svc.StartType) dependencies running=$up/$($deps.Count)"
