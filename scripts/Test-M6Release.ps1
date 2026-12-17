[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Adb,
    [Parameter(Mandatory)] [string]$Aapt,
    [Parameter(Mandatory)] [string]$SecurityApk,
    [Parameter(Mandatory)] [string]$StartupApk,
    [ValidatePattern('^m6-release(?:-[a-z0-9-]+)?$')] [string]$LogPrefix = 'm6-release'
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
function Device([string[]]$Arguments) {
    $output = & $Adb -s $galaxy @Arguments
    if ($LASTEXITCODE -ne 0) { throw 'ADB release-probe operation failed.' }
    return $output
}
foreach ($package in $testApp,'com.example.ruffle.m5test') {
    if ((Device -Arguments @('shell','pm','list','packages',$package)) -contains "package:$package") {
        throw 'An isolated test package is already installed; finish that run first.'
    }
}
$logRoot = Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
function Launch-Probe([string]$Phase, [string]$Marker) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Device -Arguments @('shell','am','start','-W','-n',"$testApp/com.example.ruffle.MainActivity") |
        Set-Content -LiteralPath "$logRoot/$LogPrefix-$Phase-launch.log"
    $testPid = [string](Device -Arguments @('shell','pidof',$testApp))
    if (-not $testPid -or $testPid.Trim() -notmatch '^\d+$') { throw 'Isolated process missing.' }
    $homeReported = $false
    do {
        $lines = Device -Arguments @('logcat',"--pid=$($testPid.Trim())",'-d','-v','brief')
        $lines | Set-Content -LiteralPath "$logRoot/$LogPrefix-$Phase-process.log"
        if (-not $homeReported -and ($lines | Select-String 'M6_STARTUP_HOME')) {
            "HOST_HOME_UPPER_BOUND_MS=$($clock.ElapsedMilliseconds)" | Add-Content "$logRoot/$LogPrefix-$Phase-launch.log"
            $homeReported = $true
        }
        if ($lines | Select-String 'M6_RELEASE_FAILED|M6_STARTUP_FAILED|FATAL EXCEPTION|Unhandled Exception') { throw "Probe failed during $Phase. Inspect local logs." }
        if ($lines | Select-String $Marker) {
            Write-Output "M6 release $Phase passed; host launch-to-marker upper bound $($clock.ElapsedMilliseconds) ms"
            $lines | Select-String 'M6_RELEASE_|M6_STARTUP_' | ForEach-Object { $_.Line }
            return
        }
        Start-Sleep -Milliseconds 200
    } while ($clock.Elapsed.TotalSeconds -lt 120)
    throw "Probe timed out during $Phase."
}
$ownsTestApp = $false
try {
    Device -Arguments @('install',$SecurityApk)
    $ownsTestApp = $true
    Launch-Probe 'security' 'M6_RELEASE_TRANSACTION_OPEN'
    Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
    Launch-Probe 'recovery' 'M6_RELEASE_RECOVERED_PASS'
    Device -Arguments @('shell','dumpsys','package',$testApp) |
        Set-Content -LiteralPath "$logRoot/$LogPrefix-package-local.log"
    Device -Arguments @('shell','bmgr','enabled') |
        Set-Content -LiteralPath "$logRoot/$LogPrefix-backup-enabled.log"
    # Backup refusal may return nonzero; record it for manual interpretation,
    # never silently classify it as a pass or as OEM-transfer evidence.
    & $Adb -s $galaxy shell bmgr backupnow $testApp *> "$logRoot/$LogPrefix-backup-attempt.log"
    "ADB_EXIT_CODE=$LASTEXITCODE" | Add-Content -LiteralPath "$logRoot/$LogPrefix-backup-attempt.log"
    # These are two synthetic test entry points at the same version. This is
    # not the version-to-version final-pilot upgrade acceptance test.
    Device -Arguments @('install','-r',$StartupApk)
    for ($index = 1; $index -le 5; $index++) {
        Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
        Launch-Probe "startup-$index" 'M6_STARTUP_PASS'
    }
} finally {
    # Never clean up an installation this run did not successfully create.
    if ($ownsTestApp) {
        $cleanupErrors = [Collections.Generic.List[string]]::new()
        try { Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null }
        catch { $cleanupErrors.Add('Isolated package stop failed') }
        # A stop failure must not skip the independent uninstall/verification.
        try {
            if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") {
                Device -Arguments @('uninstall',$testApp)
            }
            if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") {
                throw 'Isolated package remains installed'
            }
        } catch { $cleanupErrors.Add('Isolated package cleanup/verification failed') }
        if ($cleanupErrors.Count) { throw ($cleanupErrors -join '; ') }
    }
}
