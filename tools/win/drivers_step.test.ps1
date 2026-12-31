# Self-check of drivers_step.ps1 on Linux with a simulated Windows: pwsh -NoProfile -File drivers_step.test.ps1
param($Case)
$ErrorActionPreference = 'Stop'
if (-not $Case) {
    $want = @{
        'new-partial'           = '^(?!.*INSTALL (qcgpio|qcipcc|qcbt|qcwlan)).*INSTALL qcpmic .*INSTALLED: buttons\.'
        'new'                   = 'trust.*INSTALL qcgpio7280.*INSTALL ft3683touch.*INSTALL qcpmic .*INSTALL qcipcc.*INSTALL qcbt7180.*INSTALL amssstats.*INSTALL qcwlan7180.*INSTALLED: touch, buttons, battery, bluetooth, wifi\.'
        'buttons'               = '^(?!.*INSTALL (qcpmic|qcgpio7280) ).*INSTALL qcipcc.*INSTALLED: battery, bluetooth, wifi\.'
        'wifi'                  = '^(?!.*INSTALL ).*Checking: touch.*Checking: wifi.*ALL DRIVERS INSTALLED'
        'wifi-mac'              = 'MAC WRITTEN.*Restart Windows once more'
        'wifi-bad'              = '^(?!.*(INSTALL |ALL DRIVERS)).*CHECK FAILED: touch\.'
        'wifi-inbox'            = '^(?!.*(INSTALL |ALL DRIVERS)).*CHECK FAILED: buttons\.'
        'wifi-pending'          = '^(?!.*INSTALL ).*Restart Windows first'
        'new-fail'              = '^(?!.*(INSTALLED|INSTALL qcrpen)).*INSTALL qcpmic .*SOMETHING FAILED'
        'new-missing'           = '^(?!.*(trust|INSTALL )).*Missing on the USB stick: kit.qcwlan7180.*SOMETHING FAILED'
        'new-none-group'        = 'INSTALL ft3683touch.*INSTALLED: touch\.'
        'touch-none-group'      = 'Checking: touch.*INSTALL qcspmi8380.*INSTALLED: buttons\.'
        'touch-no-group'        = '^(?!.*INSTALL ).*Stopped: touch does not work'
        'touch-bad-group'       = '^(?!.*INSTALL ).*CHECK FAILED: touch'
        'wifi-none-group'       = '^(?!.*INSTALL ).*ALL DRIVERS INSTALLED'
        # GPU: PNP is the real install-drivers.ps1 calling pnputil, START the Start value of the service.
        'new-gpu'               = '^(?!.*(TASK start|PNP)).*INSTALL qcwlan7180.*GPU driver comes in the next run.*INSTALLED: touch, buttons, battery, bluetooth, wifi\.'
        'wifi-gpu'              = '^(?!.*INSTALL qc).*Checking: touch.*Checking: wifi.*powercfg /hibernate off.*trust.*TASK start.*AUTOPOST removed.*COPY without macaddress.txt,SOURCE,SHA256SUMS.*PNP.*START 4 FLUSH.*TASK stop TASK unregister START 3.*MARKER gpu.*build\.sh uefi.*INSTALLED: gpu\.'
        'wifi-gpu-group'        = 'Checking: wifi.*TASK start.*PNP.*START 4.*TASK unregister START 3.*INSTALLED: gpu\.'
        'alone-gpu'             = '^(?!.*Checking).*TASK start.*PNP.*START 4.*TASK unregister START 3.*INSTALLED: gpu\.'
        'wifi-gpuno'            = '^(?!.*(TASK (stop|unregister)|START 3|MARKER|INSTALLED:)).*TASK start.*PNP.*START 4.*not confirmed.*restarts by itself'
        'wifi-gpulater'         = '^(?!.*(TASK|PNP|START \d|powercfg|MARKER)).*GPU driver not installed. The other drivers stay'
        'wifi-gpunoservice'     = '^(?!.*(START \d|MARKER|INSTALLED:|Is the picture)).*TASK start.*PNP /add-driver.*PNP /delete-driver oem9\.inf.*restarts by itself'
        'wifi-gpufail'          = '^(?!.*(TASK (stop|unregister)|START 3|MARKER|INSTALLED:|Is the picture)).*TASK start.*PNP.*START 4.*pnputil .*failed \(5\).*restarts by itself'
        'wifi-gpureboot'        = '^(?!.*(TASK (stop|unregister)|START 3|MARKER|INSTALLED:|Is the picture)).*TASK start.*PNP.*START 4.*did not start the GPU driver \(3010\).*restarts by itself'
        'wifi-gpudead'          = '^(?!.*(TASK (stop|unregister)|START 3|MARKER|INSTALLED:|Is the picture)).*TASK start.*PNP.*START 4.*did not start \(code 43\).*restarts by itself'
        'wifi-gpunotask'        = '^(?!.*(PNP|START \d|AUTOPOST|MARKER|INSTALLED:)).*TASK start.*could not be armed.*SOMETHING FAILED'
        'wifi-gpuabsent'        = '^(?!.*(trust|TASK|PNP|START \d|powercfg|MARKER)).*no driver was changed.*no GPU device.*build one on the PC'
        'wifi-gpuhash'          = '^(?!.*(trust|TASK|PNP|START \d|powercfg|MARKER)).*garnet_d3d11umd.dll is damaged'
        'wifi-gpustaged'        = '^(?!.*(trust|TASK|PNP|START \d|powercfg|MARKER)).*already in Windows.*-Group gpu'
        'gpu-gpu'               = '^(?!.*(TASK start|PNP|START \d)).*Checking: gpu.*Task Manager.*ALL DRIVERS INSTALLED'
        'gpu-gpuversion'        = '^(?!.*(TASK start|PNP|ALL DRIVERS)).*has GPU driver 0.0.116.0.*CHECK FAILED: gpu\.'
        'gpu-gpuabsent'         = '^(?!.*(TASK start|PNP|ALL DRIVERS)).*no GPU device.*CHECK FAILED: gpu\.'
    }
    foreach ($c in $want.Keys) {
        $out = (pwsh -NoProfile -File $PSCommandPath $c) -join ' '
        if ($out -notmatch $want[$c]) { throw "FAIL ${c}: $out" }
        "ok   $c"
    }
    'ALL OK'
    return
}
$dir = Join-Path ([IO.Path]::GetTempPath()) "garnet-drivers-$PID"
[void][IO.Directory]::CreateDirectory($dir)
$code = [IO.File]::ReadAllText("$PSScriptRoot/drivers_step.ps1").Replace('function Get-SigningCert', "function Add-Trust(`$a) { `"trust `$a`" | Out-Host }`nfunction Get-SigningCert")
[IO.File]::WriteAllText("$dir/drivers_step.ps1", ($code -replace '\[Microsoft\.Win32\.Registry\].*Close\(\)', "'KEY' | Out-Host"))
[IO.File]::WriteAllText("$dir/install-drivers.ps1", 'param($KitDir, $CertThumbprint, $Package) if ($case -eq "new-fail" -and $Package -eq "qcipcc") { throw "boom" }; "INSTALL $Package ." | Out-Host')
[IO.File]::WriteAllText("$dir/Install-GarnetWlanMac.ps1", 'param($MacFile) "MAC WRITTEN" | Out-Host')
$global:case = $Case; $name, $global:mode, $group = $Case -split '-'
if ($mode -eq 'partial') { [IO.File]::WriteAllText("$dir/groups.txt", 'buttons') }
$order = 'touch', 'buttons', 'battery', 'bluetooth', 'wifi'
if ($mode -ne 'partial') { [IO.File]::WriteAllLines("$dir/groups.txt", [string[]]$order) }
if ($mode -like 'gpu*') {
    $order += 'gpu'
    [IO.File]::WriteAllLines("$dir/groups.txt", [string[]]$(if ($name -eq 'alone') { 'gpu' } else { $order }))
    # The real installer for the GPU package, without its administrator check.
    $real = [IO.File]::ReadAllText("$PSScriptRoot/install-drivers.ps1") -replace '(?s)if \(-not \[Environment\]::Is64Bit.*?\n}', ''
    [IO.File]::WriteAllText("$dir/install-real.ps1", $real)
    [IO.File]::WriteAllText("$dir/install-drivers.ps1", 'param($KitDir, $CertThumbprint, $Package) if ($Package -ne "garnetwddm") { "INSTALL $Package ." | Out-Host; return }; & "$PSScriptRoot/install-real.ps1" @PSBoundParameters')
}
$global:gpuState = $null; $global:gpuStart = 3; $global:task = $null
$global:installed = if ($name -in $order) { $order[0..$order.IndexOf($name)] } else { @() }
function Join-Path($a, $b) { "$a/$($b -replace '\\', '/')" }
function Test-Path($LiteralPath) {
    if ($LiteralPath -like 'HKLM:*garnetwddm') { [bool]$gpuState }
    elseif ($LiteralPath -like 'HKLM:*') { $mode -eq 'pending' }
    elseif ($LiteralPath -match 'drivers_(\w+)\.txt') { $Matches[1] -in $installed }
    else { -not ($mode -eq 'missing' -and $LiteralPath -like '*kit*qcwlan7180*') }
}
function New-Item { } function Start-Transcript { } function Stop-Transcript { } function Write-VolumeCache { } function Start-Sleep { }
function Set-Content($LiteralPath) { if ($LiteralPath -like '*gpu*') { 'MARKER gpu' | Out-Host } } function Remove-Item { } function Set-Date { } function Get-NetAdapter { } function Get-ItemProperty { [pscustomobject]@{ HibernateEnabled = 0; Start = $gpuStart } }
function Get-PnpDevice { if ($mode -ne 'gpuabsent') { 1 } }
function Get-WindowsDriver { if ($mode -eq 'gpustaged' -or $staged) { [pscustomobject]@{ Driver = 'oem9.inf'; OriginalFileName = 'C:\x\garnetwddm.inf' } } }
function Get-Content($LiteralPath) {
    if ($LiteralPath -like '*SHA256SUMS') { foreach ($f in 'garnetwddm.inf', 'garnetwddm.sys', 'garnet_d3d11umd.dll') { "$('a' * 64)  $f" } }
    else { 'DriverVer=12/31/2026,0.0.116.0', 'PnpLockdown=1', '1=%Disk%', 'garnetwddm.sys=1', 'garnet_d3d11umd.dll=1 ; umd' }
}
function powercfg.exe { "powercfg $args"; if ($args[0] -eq '/query') { 'AC 0x00000000', 'DC 0x00000000' }; $global:LASTEXITCODE = 0 }
function New-ScheduledTaskAction { } function New-ScheduledTaskSettingsSet { } function Register-ScheduledTask { $global:task = 'Ready' }
function Start-ScheduledTask { 'TASK start' | Out-Host; if ($mode -ne 'gpunotask') { $global:task = 'Running' } }
function Stop-ScheduledTask { 'TASK stop' | Out-Host; $global:task = 'Ready' }
function Unregister-ScheduledTask { 'TASK unregister' | Out-Host; $global:task = $null }
function Get-ScheduledTask { if ($task) { [pscustomobject]@{ State = $task } } }
function Remove-ItemProperty($p, $n) { if ($n -eq 'DisableAutoAcpiPostDeivce') { 'AUTOPOST removed' | Out-Host } }
function Set-ItemProperty($LiteralPath, $Name, $Value, $Type) { "START $Value" | Out-Host; $global:gpuStart = $Value }
function Get-Item($LiteralPath) {
    if ($LiteralPath -like 'Cert*') { return [pscustomobject]@{ HasPrivateKey = $true } }
    $key = [pscustomobject]@{} | Add-Member -PassThru ScriptMethod SetValue { param($n, $v, $t) "START $v" | Out-Host; $global:gpuStart = $v } |
        Add-Member -PassThru ScriptMethod Flush { 'FLUSH' | Out-Host } | Add-Member -PassThru ScriptMethod Close { }
    [pscustomobject]@{ Key = $key } | Add-Member -PassThru ScriptMethod OpenSubKey { param($n, $w) if ($n -ne 'garnetwddm' -or -not $w) { throw 'read-only key' }; $this.Key }
}
function Resolve-Path($LiteralPath) { [pscustomobject]@{ Path = $LiteralPath } }
function Copy-Item($Path, $Destination, $Exclude, [switch]$Recurse, [switch]$Force) { "COPY without $($Exclude -join ',')" | Out-Host }
function Set-AuthenticodeSignature { [pscustomobject]@{ Status = 'Valid' } } function New-FileCatalog { } function Move-Item { }
function pnputil.exe { "PNP $args"; $global:staged = $mode -eq 'gpunoservice'; $global:gpuState = if ($staged) { $null } elseif ($mode -in 'gpufail', 'gpudead') { 'Stopped' } else { 'Running' }; $global:LASTEXITCODE = switch ($mode) { { $_ -in 'gpufail', 'gpunoservice' } { 5 } 'gpureboot' { 3010 } default { 0 } } }
function Read-Host($p) { if ($p -like 'Next: the exp*' -and $mode -eq 'gpulater') { 'n' } elseif ($p -like 'Does it work*' -and $mode -eq 'no') { 'n' } elseif ($p -like 'Is the picture*') { "$p" | Out-Host; if ($mode -ne 'gpuno') { 'y' } } else { '' } }
function bcdedit.exe { 'identifier {current}', 'testsigning             Yes' }
function Get-ChildItem($p, $LiteralPath, $Filter) {
    if ($Filter -eq '*.inf') { return [pscustomobject]@{ Name = 'garnetwddm.inf'; FullName = 'garnetwddm.inf' } }
    if ($p -like '*kit') { [pscustomobject]@{ LastWriteTime = [datetime]'2020-01-01' } }
}
function New-SelfSignedCertificate { [pscustomobject]@{ Thumbprint = 'ABC' } }
function Get-FileHash($LiteralPath) { [pscustomobject]@{ Hash = $(if ($LiteralPath -like '*garnetwddm*') { if ($mode -eq 'gpuhash' -and $LiteralPath -like '*umd.dll') { 'b' * 64 } else { 'A' * 64 } } elseif ($mode -eq 'mac') { $LiteralPath } else { 'same' }) } }
function Get-CimInstance($c, $Filter) {
    if ($c -eq 'Win32_SystemDriver') { [pscustomobject]@{ Name = 'BasicDisplay'; State = 'Running' } | Where-Object { -not $Filter }; if ($Filter) { [pscustomobject]@{ State = $gpuState } }; return }
    if ($c -ne 'Win32_PnPEntity') { return }
    # The HID child of the touch driver uses an inbox driver and must not be taken for the device.
    foreach ($i in 'HID\FTTS3683\3&1&0&0000', 'ACPI\QCOM0A0C\0', 'ACPI\QCOM0A88\1', 'ACPI\GRNT0001\0', 'ACPI\QCOM0C0E\C', 'ACPI\FTTS3683\0', 'ACPI\QCOM0C0B\1', 'ACPI\QCOM0A2B\0', 'ACPI\QCOM0A2D\1',
        'ACPI\QCOM06C2\0', 'ACPI\QCOM06E1\0', 'ACPI\QCOM0684\0', 'ACPI\QCOM068E\0', 'ACPI\QCOM062A\0', 'ACPI\QCOM0818\9', 'ACPI\VEN_QCOM&DEV_0871&SUBSYS_IDP07180\0',
        'ACPI\QCOM0A0D\0', 'ACPI\QCOM0AE2\0', 'ACPI\QCOM06DF\0', 'WPSS\VEN_QCOM&DEV_0A28&REV_0320\1&2&0', 'ACPI\GRNT0710\0') {
        if ($mode -eq 'gpuabsent' -and $i -like '*GRNT0710*') { continue }
        [pscustomobject]@{ Name = $i; PNPDeviceID = $i; CimInstanceProperties = @{ ConfigManagerErrorCode = @{ Value = [uint32]$(if ($mode -eq 'bad' -and $i -like '*FTTS*') { 10 } elseif ($mode -eq 'gpudead' -and $i -like '*GRNT0710*') { 43 } else { 0 }) } } }
    }
}
function Get-PnpDeviceProperty($InstanceId, $KeyName) {
    [pscustomobject]@{ Data = $(if ($KeyName -like '*InfPath') { if ($InstanceId -like 'HID*') { 'input.inf' } elseif ($mode -eq 'inbox' -and $InstanceId -like '*0A2B*') { 'genpass.inf' } elseif ($InstanceId -notlike '*GRNT0710*' -or $gpuState -or $name -eq 'gpu') { 'oem1.inf' } } elseif ($KeyName -like '*ProblemCode') { 28 } elseif ($InstanceId -like '*GRNT0710*' -and $mode -ne 'gpuversion') { '0.0.116.0' } else { '1.0' }) }
}
try { & "$dir/drivers_step.ps1" -ByGroup:([bool]$group) } finally { [IO.Directory]::Delete($dir, $true) }
