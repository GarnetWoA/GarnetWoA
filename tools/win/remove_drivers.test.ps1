# Self-check of remove_drivers.ps1 on Linux with a simulated Windows: pwsh -NoProfile -File remove_drivers.test.ps1
param($Case)
$ErrorActionPreference = 'Stop'
if (-not $Case) {
    $want = @{
        'partial'  = '^(?!.*(oem2.inf|SC delete qcwlan)).*PNP /delete-driver oem1.inf.*SC delete qcgpio'
        'list'     = '^(?!.*(DISABLE|PNP|SC |DEL)).*oem1.inf=qcgpio7280.inf.*$'
        'no'       = '^(?!.*(DISABLE|PNP|SC |DEL)).*Cancelled'
        'loaded'   = '^(?!.*(PNP|SC |DEL|DISABLE BthMini)).*DISABLE qcwlan.*DISABLE qcgpio.*RUN 1 FINISHED'
        'stopped'  = '^(?!.*(DISABLE|oem0|BthMini)).*PNP /delete-driver oem2.inf.*PNP /delete-driver oem1.inf.*SC delete qcgpio.*DEL .*You can open DRIVERS.cmd'
        'reboot'   = 'KEY.*REMOVED. Restart Windows'
        'fail'     = '^(?!.*(SC |DEL|REMOVED)).*SOMETHING FAILED'
        'gpu'      = '^(?!.*(oem2.inf|SC delete qcwlan|garnet-test.cer)).*TASK.*PNP /delete-driver oem3.inf.*SC delete garnetwddm.*DEL C:.drivers.garnetwddm DEL HKLM:.SOFTWARE.GarnetWddm.*PNP /scan-devices.*ALL DRIVERS REMOVED'
        'gpuloaded' = '^(?!.*(PNP|SC |DEL|DISABLE qc)).*DISABLE garnetwddm.*RUN 1 FINISHED'
        'gpureboot' = '^(?!.*(SC |DEL|scan-devices|REMOVED)).*PNP /delete-driver oem3.inf.*NOT FINISHED: the GPU driver needs one more restart'
        'gpustays' = '^(?!.*(SC |DEL|scan-devices|REMOVED)).*PNP /delete-driver oem3.inf.*package is still there.*SOMETHING FAILED'
        'five'     = '^(?!.*(CERT|oem3|garnet-driver-backup)).*PNP /delete-driver oem1.inf.*ALL DRIVERS REMOVED'
        'all'      = 'PNP /delete-driver oem3.inf.*PNP /delete-driver oem2.inf.*CERT.*ALL DRIVERS REMOVED'
        'leftover' = '^(?!.*REMOVED).*not removed.*SOMETHING FAILED'
    }
    foreach ($c in $want.Keys) {
        $out = (pwsh -NoProfile -File $PSCommandPath $c) -join ' '
        if ($out -cnotmatch $want[$c]) { throw "FAIL ${c}: $out" }
        "ok   $c"
    }
    'ALL OK'
    return
}
$global:case = $Case; $global:done = $false; $global:gone = $false; $global:gpu = $case -like 'gpu*' -or $case -in 'five', 'all'; $global:LASTEXITCODE = 0
$code = [IO.File]::ReadAllText("$PSScriptRoot/remove_drivers.ps1") -replace '\[Microsoft\.Win32\.Registry\].*Close\(\)', "'KEY' | Out-Host"
$dir = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) "garnet-remove-$PID")).FullName
$file = Join-Path $dir 'remove.ps1'
if ($case -eq 'partial') { [IO.File]::WriteAllText("$dir/groups.txt", 'touch') }
else { [IO.File]::WriteAllLines("$dir/groups.txt", [string[]]('touch','buttons','battery','bluetooth','wifi') + $(if ($case -like 'gpu*' -or $case -eq 'all') { 'gpu' })) }
[IO.File]::WriteAllText($file, $code)
function Split-Path($Path, [switch]$Leaf) { ($Path -split '[\\/]')[-1] }
function Test-Path($LiteralPath) {
    if ($LiteralPath -like 'HKLM:*garnetwddm') { return $gpu -and -not $done }
    if ($LiteralPath -like 'HKLM:*') { return -not $done -and $LiteralPath -match '\\(qcgpio|qcwlan|BthMini)$' }
    -not $done -and ($LiteralPath -like '*minipep*' -or $LiteralPath -like '*drivers?garnet-driver-backup' -or ($gpu -and $LiteralPath -like '*drivers?garnetwddm'))
}
function Unregister-ScheduledTask { 'TASK' | Out-Host }
function Get-WindowsDriver { if ($gpu -and -not $gone) { [pscustomobject]@{ Driver = 'oem3.inf'; OriginalFileName = 'C:\x\garnetwddm.inf' } };  if (-not $done -or $case -eq 'leftover') { foreach ($i in 'oem0:prnms009', 'oem1:qcgpio7280', 'oem2:qcwlan7180-garnet') { $d, $n = $i -split ':'; [pscustomobject]@{ Driver = "$d.inf"; OriginalFileName = "C:\x\$n.inf" } } } }
function Get-CimInstance($c) { if ($c -eq 'Win32_SystemDriver') { if ($gpu) { [pscustomobject]@{ Name = 'garnetwddm'; State = $(if ($case -eq 'gpuloaded') { 'Running' } else { 'Stopped' }) } }; [pscustomobject]@{ Name = 'qcgpio'; State = $(if ($case -in 'loaded', 'no', 'list') { 'Running' } else { 'Stopped' }) } } }
function Get-ChildItem($p) { if ($case -in 'five', 'all' -and -not $done) { 'CERT' | Out-Host } } function New-Item { } function Start-Transcript { } function Stop-Transcript { } function Write-VolumeCache { } function Start-Sleep { }
function Set-ItemProperty($LiteralPath, $Name, $Value, $Type) { "DISABLE $(Split-Path $LiteralPath)" | Out-Host }
function Remove-Item($p) { "DEL $p" | Out-Host }
function Read-Host($p) { if ($p -like 'Remove all*' -and $case -ne 'no') { 'y' } }
function pnputil.exe { "PNP $args"; if ($args[1] -eq 'oem3.inf' -and $case -ne 'gpustays') { $global:gone = $true }; $global:LASTEXITCODE = switch ($case) { { $_ -in 'reboot', 'gpureboot' } { 3010 } 'fail' { 5 } default { 0 } }; if ($args[0] -eq '/scan-devices') { $global:done = $true } }
function sc.exe { "SC $args"; $global:LASTEXITCODE = 0 }
function takeown.exe { } function icacls.exe { }
try { & $file -List:($case -eq 'list') -Group $(if ($case -like 'gpu*') { 'gpu' }) } finally { [IO.Directory]::Delete($dir, $true) }
