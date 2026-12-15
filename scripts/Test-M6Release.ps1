[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Adb,
    [Parameter(Mandatory)] [string]$Aapt,
    [Parameter(Mandatory)] [string]$SecurityApk,
    [Parameter(Mandatory)] [string]$StartupApk
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repoRoot
foreach ($variable in 'Adb','Aapt','SecurityApk','StartupApk') {
    Set-Variable -Name $variable -Value (Resolve-Path -LiteralPath (Get-Variable -Name $variable -ValueOnly)).Path
}
$testApp = 'com.example.ruffle.m6release'
foreach ($apk in $SecurityApk,$StartupApk) {
    $badging = & $Aapt dump badging $apk
    if ($LASTEXITCODE -ne 0 -or -not ($badging | Where-Object { $_ -match "^package: name='com\.example\.ruffle\.m6release' " })) {
        throw 'Both APKs must be the isolated M6 release package.'
    }
}
$devices = @((& $Adb devices) | Where-Object { $_ -match '\tdevice$' })
if ($LASTEXITCODE -ne 0 -or $devices.Count -ne 1) { throw 'Exactly one authorised device is required.' }
$galaxy = ($devices[0] -split '\s+')[0]
foreach ($package in $testApp,'com.example.ruffle.m5test') {
    if ((& $Adb -s $galaxy shell pm list packages $package) -contains "package:$package") {
        throw 'An isolated test package is already installed; finish that run first.'
    }
}
$logRoot = Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
function Launch-Probe([string]$Phase, [string]$Marker) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    & $Adb -s $galaxy shell am start -W -n "$testApp/com.example.ruffle.MainActivity" *> "$logRoot/m6-release-$Phase-launch.log"
    if ($LASTEXITCODE -ne 0) { throw 'Isolated release launch failed.' }
    $testPid = [string](& $Adb -s $galaxy shell pidof $testApp)
    if (-not $testPid -or $testPid.Trim() -notmatch '^\d+$') { throw 'Isolated process missing.' }
    $homeReported = $false
    do {
        $lines = & $Adb -s $galaxy logcat --pid=$($testPid.Trim()) -d -v brief
        $lines | Set-Content -LiteralPath "$logRoot/m6-release-$Phase-process.log"
        if (-not $homeReported -and ($lines | Select-String 'M6_STARTUP_HOME')) {
            "HOST_HOME_UPPER_BOUND_MS=$($clock.ElapsedMilliseconds)" | Add-Content "$logRoot/m6-release-$Phase-launch.log"
            $homeReported = $true
        }
        if ($lines | Select-String 'M6_RELEASE_FAILED|M6_STARTUP_FAILED') { throw "Probe failed during $Phase. Inspect local logs." }
        if ($lines | Select-String $Marker) {
            Write-Output "M6 release $Phase passed; host launch-to-marker upper bound $($clock.ElapsedMilliseconds) ms"
            $lines | Select-String 'M6_RELEASE_|M6_STARTUP_' | ForEach-Object { $_.Line }
            return
        }
        Start-Sleep -Milliseconds 200
    } while ($clock.Elapsed.TotalSeconds -lt 120)
    throw "Probe timed out during $Phase."
}
try {
    & $Adb -s $galaxy install $SecurityApk
    if ($LASTEXITCODE -ne 0) { throw 'Security APK installation failed.' }
    Launch-Probe 'security' 'M6_RELEASE_TRANSACTION_OPEN'
    & $Adb -s $galaxy shell am force-stop $testApp
    Launch-Probe 'recovery' 'M6_RELEASE_RECOVERED_PASS'
    & $Adb -s $galaxy shell dumpsys package $testApp *> "$logRoot/m6-release-package-local.log"
    & $Adb -s $galaxy shell bmgr enabled *> "$logRoot/m6-release-backup-enabled.log"
    & $Adb -s $galaxy shell bmgr backupnow $testApp *> "$logRoot/m6-release-backup-attempt.log"
    # These are two synthetic test entry points at the same version. This is
    # not the version-to-version final-pilot upgrade acceptance test.
    & $Adb -s $galaxy install -r $StartupApk
    if ($LASTEXITCODE -ne 0) { throw 'Startup APK installation failed.' }
    for ($index = 1; $index -le 5; $index++) {
        & $Adb -s $galaxy shell am force-stop $testApp
        Launch-Probe "startup-$index" 'M6_STARTUP_PASS'
    }
} finally {
    & $Adb -s $galaxy shell am force-stop $testApp
    if ((& $Adb -s $galaxy shell pm list packages $testApp) -contains "package:$testApp") {
        & $Adb -s $galaxy uninstall $testApp
    }
}
