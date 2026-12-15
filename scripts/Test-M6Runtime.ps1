[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Adb,
    [Parameter(Mandatory)] [string]$Aapt,
    [Parameter(Mandatory)] [string]$RuntimeApk,
    [Parameter(Mandatory)] [string]$InvalidationApk,
    [ValidatePattern('^m6(?:-[a-z0-9-]+)?$')] [string]$LogPrefix = 'm6'
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repoRoot
foreach ($variable in 'Adb','Aapt','RuntimeApk','InvalidationApk') {
    Set-Variable -Name $variable -Value (Resolve-Path -LiteralPath (Get-Variable -Name $variable -ValueOnly)).Path
}
$testApp = 'com.example.ruffle.m6release'
foreach ($apk in $RuntimeApk,$InvalidationApk) {
    $badging = & $Aapt dump badging $apk
    if ($LASTEXITCODE -ne 0 -or -not ($badging | Where-Object { $_ -match "^package: name='com\.example\.ruffle\.m6release' " })) {
        throw 'Both APKs must be the isolated M6 release package.'
    }
}
$devices = @((& $Adb devices) | Where-Object { $_ -match '\tdevice$' })
if ($LASTEXITCODE -ne 0 -or $devices.Count -ne 1) { throw 'Exactly one authorised test device is required.' }
$galaxy = ($devices[0] -split '\s+')[0]
if ($galaxy -match '[:.]') { throw 'Use USB ADB before disabling Wi-Fi.' }
function Device([string[]]$Arguments) {
    $result = & $Adb -s $galaxy @Arguments
    if ($LASTEXITCODE -ne 0) { throw 'ADB test operation failed.' }
    return $result
}
foreach ($package in $testApp,'com.example.ruffle.m5test') {
    if ((Device -Arguments @('shell','pm','list','packages',$package)) -contains "package:$package") {
        throw 'Finish the existing isolated device run first.'
    }
}
$wifi = ([string](Device -Arguments @('shell','settings','get','global','wifi_on'))).Trim()
$data = ([string](Device -Arguments @('shell','settings','get','global','mobile_data'))).Trim()
$airplane = ([string](Device -Arguments @('shell','settings','get','global','airplane_mode_on'))).Trim()
$rotation = ([string](Device -Arguments @('shell','wm','user-rotation'))).Trim()
if ($wifi -notmatch '^[012]$' -or ($wifi -eq '2' -and $airplane -ne '1') -or $data -notmatch '^[01]$' -or $rotation -notmatch '^(free|lock [0-3])$') {
    throw 'Cannot safely capture and restore radio/rotation preferences.'
}
$logRoot = Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
function Assert-Offline([string]$Phase) {
    $connectivity = Device -Arguments @('shell','dumpsys','connectivity')
    $connectivity | Set-Content "$logRoot/$LogPrefix-runtime-offline-$Phase-local.log"
    if (-not ($connectivity | Where-Object { $_.Trim() -eq 'Active default network: none' })) {
        throw 'Android still has a default network; offline test cannot proceed.'
    }
}
function Run-Probe([string]$Phase, [string]$Marker) {
    Device -Arguments @('shell','am','start','-W','-n',"$testApp/com.example.ruffle.MainActivity") | Set-Content "$logRoot/$LogPrefix-$Phase-launch.log"
    $testProcess = ([string](Device -Arguments @('shell','pidof',$testApp))).Trim()
    if ($testProcess -notmatch '^\d+$') { throw 'Isolated release process missing.' }
    $handled = [Collections.Generic.HashSet[string]]::new()
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = Device -Arguments @('logcat',"--pid=$testProcess",'-d','-v','brief')
        $lines | Set-Content "$logRoot/$LogPrefix-$Phase-process.log"
        $joined = $lines -join "`n"
        if ($joined -match 'M6_RUNTIME_FAILED|M6_INVALIDATION_FAILED') { throw "Probe failed: $Phase. Inspect ignored local logs." }
        foreach ($action in @('ROTATE_1','ROTATE_0','HOME','BACK')) {
            if ($joined.Contains("M6_RUNTIME_HOST_$action") -and $handled.Add($action)) {
                switch ($action) {
                    'ROTATE_1' { Device -Arguments @('shell','wm','user-rotation','lock','1') | Out-Null }
                    'ROTATE_0' { Device -Arguments @('shell','wm','user-rotation','lock','0') | Out-Null }
                    'HOME' {
                        Device -Arguments @('shell','input','keyevent','3') | Out-Null
                        Start-Sleep -Seconds 3
                        Device -Arguments @('shell','am','start','-W','-n',"$testApp/com.example.ruffle.MainActivity") | Out-Null
                    }
                    'BACK' { Device -Arguments @('shell','input','keyevent','4') | Out-Null }
                }
                Write-Output "M6 runtime host action $action completed"
            }
        }
        if ($joined.Contains($Marker)) {
            $lines | Select-String 'M6_RUNTIME_|M6_INVALIDATION_' | Where-Object { $_.Line -notmatch 'M6_RUNTIME_MEMORY ' } | ForEach-Object { $_.Line }
            return
        }
        Start-Sleep -Milliseconds 200
    } while ($clock.Elapsed.TotalSeconds -lt 300)
    throw "Probe timed out: $Phase"
}
try {
    # USB ADB stays connected. Bluetooth, system volume and credentials are untouched.
    Device -Arguments @('shell','svc','wifi','disable') | Out-Null
    Device -Arguments @('shell','svc','data','disable') | Out-Null
    Device -Arguments @('shell','wm','user-rotation','lock','0') | Out-Null
    Start-Sleep -Seconds 3
    Device -Arguments @('shell','dumpsys','display') | Set-Content "$logRoot/$LogPrefix-runtime-display-local.log"
    Device -Arguments @('shell','dumpsys','battery') | Set-Content "$logRoot/$LogPrefix-runtime-battery-local.log"
    Assert-Offline 'before'
    Device -Arguments @('install',$RuntimeApk)
    Run-Probe 'runtime' 'M6_RUNTIME_PASS'
    Assert-Offline 'after'
    Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
    Device -Arguments @('uninstall',$testApp)
    # Fresh UID-scoped envelope/key: the invalidation probe cannot touch the main app.
    Device -Arguments @('install',$InvalidationApk)
    Run-Probe 'invalidation' 'M6_INVALIDATION_PASS'
} finally {
    $restoreErrors = [Collections.Generic.List[string]]::new()
    try {
        Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
        if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") { Device -Arguments @('uninstall',$testApp) }
        if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") { throw 'Package remains installed' }
    } catch { $restoreErrors.Add('Isolated package cleanup failed') }
    foreach ($setting in @(@('wifi',$wifi),@('data',$data))) {
        try { Device -Arguments @('shell','svc',$setting[0],$(if ($setting[1] -ne '0') {'enable'} else {'disable'})) | Out-Null }
        catch { $restoreErrors.Add("Radio restoration failed: $($setting[0])") }
    }
    try { Device -Arguments (@('shell','wm','user-rotation') + ($rotation -split ' ')) | Out-Null }
    catch { $restoreErrors.Add('Rotation restoration failed') }
    Start-Sleep -Seconds 3
    foreach ($setting in @(@('wifi_on',$wifi),@('mobile_data',$data))) {
        try {
            if (([string](Device -Arguments @('shell','settings','get','global',$setting[0]))).Trim() -ne $setting[1]) { throw 'Mismatch' }
        } catch { $restoreErrors.Add("Radio verification failed: $($setting[0])") }
    }
    try {
        if (([string](Device -Arguments @('shell','settings','get','global','airplane_mode_on'))).Trim() -ne $airplane) { throw 'Mismatch' }
    } catch { $restoreErrors.Add('Airplane-mode verification failed') }
    try {
        if (([string](Device -Arguments @('shell','wm','user-rotation'))).Trim() -ne $rotation) { throw 'Mismatch' }
    } catch { $restoreErrors.Add('Rotation verification failed') }
    if ($restoreErrors.Count) { throw ($restoreErrors -join '; ') }
    Write-Output 'M6 isolated package removed; original Wi-Fi, mobile data and rotation verified restored.'
}
