[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Flutter,
    [Parameter(Mandatory)] [string]$Adb,
    [ValidateRange(30,1800)] [int]$Seconds = 1800
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repoRoot
$Flutter = (Resolve-Path -LiteralPath $Flutter).Path
$Adb = (Resolve-Path -LiteralPath $Adb).Path
$devices = @((& $Adb devices) | Where-Object { $_ -match '\tdevice$' })
if ($LASTEXITCODE -ne 0 -or $devices.Count -ne 1) { throw 'Exactly one authorised test device is required.' }
$galaxy = ($devices[0] -split '\s+')[0]
$testApp = 'com.example.ruffle.m5test'
if ((& $Adb -s $galaxy shell pm list packages $testApp) -contains "package:$testApp") {
    throw 'Existing isolated package will not be overwritten.'
}
if (Get-ChildItem Env: | Where-Object { $_.Name -like 'RUFFLE_*ISOLATED' -and $_.Value -eq '1' }) {
    throw 'Clear existing isolated-build flags before this test.'
}
$peak = [string](& $Adb -s $galaxy shell settings get system peak_refresh_rate)
$minimum = [string](& $Adb -s $galaxy shell settings get system min_refresh_rate)
$peak = $peak.Trim(); $minimum = $minimum.Trim()
if ($peak -notmatch '^(null|\d+(\.\d+)?)$' -or $minimum -notmatch '^(null|\d+(\.\d+)?)$') { throw 'Unexpected refresh preference.' }
$logRoot = Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
$prefix = Join-Path $logRoot "m6-soak-$Seconds"
$childPath = "$prefix-child.ps1"
@'
$ErrorActionPreference = 'Stop'
& $env:RUFFLE_M6_FLUTTER drive --no-pub --profile --driver=test_driver/integration_test.dart --target=integration_test/m6_soak_test.dart --dart-define="RUFFLE_M6_SOAK_SECONDS=$env:RUFFLE_M6_SECONDS" --keep-app-running -d $env:RUFFLE_M6_DEVICE *> $env:RUFFLE_M6_LOG
exit $LASTEXITCODE
'@ | Set-Content -LiteralPath $childPath -Encoding utf8
$child = $null
$result = 1
try {
    $env:RUFFLE_M5_ISOLATED = '1'
    $env:RUFFLE_M6_FLUTTER = $Flutter
    $env:RUFFLE_M6_DEVICE = $galaxy
    $env:RUFFLE_M6_SECONDS = [string]$Seconds
    $env:RUFFLE_M6_LOG = "$prefix-flutter.log"
    & $Adb -s $galaxy shell settings put system peak_refresh_rate 60.0
    & $Adb -s $galaxy shell settings put system min_refresh_rate 60.0
    & $Adb -s $galaxy shell getprop *> "$prefix-device-local.log"
    $shellPath = (Get-Process -Id $PID).Path
    $child = Start-Process -FilePath $shellPath -ArgumentList @('-NoProfile','-File',('"' + $childPath + '"')) -WindowStyle Hidden -PassThru
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while (-not $child.HasExited) {
        $stamp = $clock.Elapsed.TotalSeconds.ToString('F0')
        "HOST_SAMPLE elapsed_seconds=$stamp utc=$([DateTime]::UtcNow.ToString('o'))" | Add-Content "$prefix-host.log"
        & $Adb -s $galaxy shell dumpsys battery | Add-Content "$prefix-host.log"
        & $Adb -s $galaxy shell dumpsys thermalservice | Add-Content "$prefix-host.log"
        & $Adb -s $galaxy shell dumpsys meminfo $testApp | Add-Content "$prefix-host.log"
        $testProcess = [string](& $Adb -s $galaxy shell pidof $testApp)
        if ($testProcess -and $testProcess.Trim() -match '^\d+$') {
            & $Adb -s $galaxy shell cat "/proc/$($testProcess.Trim())/status" |
                Select-String '^VmHWM:|^VmRSS:' | Add-Content "$prefix-host.log"
        }
        & $Adb -s $galaxy shell dumpsys display | Select-String 'mActiveModeId|renderFrameRate|mRefreshRate' | Add-Content "$prefix-host.log"
        if (Test-Path -LiteralPath "$prefix-flutter.log") {
            Get-Content -LiteralPath "$prefix-flutter.log" -Tail 6 | Select-String 'M6_|All tests passed|FAIL|Exception'
        }
        Write-Output "M6 host sample at ${stamp}s"
        if ($clock.Elapsed.TotalSeconds -gt ($Seconds + 900)) { throw 'Soak exceeded its build/test deadline.' }
        Start-Sleep -Seconds 30
        $child.Refresh()
    }
    $child.WaitForExit()
    $result = $child.ExitCode
    & $Adb -s $galaxy shell dumpsys gfxinfo $testApp framestats *> "$prefix-gfxinfo.log"
    Get-Content -LiteralPath "$prefix-flutter.log" -Tail 30
} finally {
    & $Adb -s $galaxy shell am force-stop $testApp
    if ($child -and -not $child.HasExited) { $child.WaitForExit(15000) | Out-Null }
    if ((& $Adb -s $galaxy shell pm list packages $testApp) -contains "package:$testApp") { & $Adb -s $galaxy uninstall $testApp }
    foreach ($preference in @(@('peak_refresh_rate',$peak),@('min_refresh_rate',$minimum))) {
        if ($preference[1] -eq 'null') { & $Adb -s $galaxy shell settings delete system $preference[0] | Out-Null }
        else { & $Adb -s $galaxy shell settings put system $preference[0] $preference[1] }
        $restored = [string](& $Adb -s $galaxy shell settings get system $preference[0])
        if ($restored.Trim() -ne $preference[1]) { throw 'Display preference restoration failed.' }
    }
    foreach ($name in 'RUFFLE_M5_ISOLATED','RUFFLE_M6_FLUTTER','RUFFLE_M6_DEVICE','RUFFLE_M6_SECONDS','RUFFLE_M6_LOG') {
        Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
    }
}
if ($result -ne 0) { throw "M6 soak failed (exit $result). Inspect the ignored local logs." }
