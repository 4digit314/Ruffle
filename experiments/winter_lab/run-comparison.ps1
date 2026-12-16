param(
    [Parameter(Mandatory)][string]$FlutterSdk,
    [Parameter(Mandatory)][string]$AndroidSdk,
    [Parameter(Mandatory)][string]$JavaDirectory,
    [string]$GradleCache,
    [ValidateRange(21, 1800)][int]$SecondsPerMode = 25,
    [ValidateSet('flutter,compose,video', 'video,compose,flutter', 'compose,video,flutter', 'flutter,video,compose', 'video,flutter,compose', 'compose,flutter,video')]
    [string]$ModeOrder = 'flutter,compose,video',
    [switch]$Fixed60Hz,
    [switch]$AllowForegroundHandoff
)
$ErrorActionPreference = 'Stop'
# Native progress on stderr is not a PowerShell exception; check exit codes.
$PSNativeCommandUseErrorActionPreference = $false
$labDirectory = $PSScriptRoot
$adb = Join-Path $AndroidSdk 'platform-tools/adb.exe'
$flutter = Join-Path $FlutterSdk 'bin/flutter.bat'
$labPackage = 'com.example.ruffle.winter_lab'
$env:JAVA_HOME = $JavaDirectory
$env:ANDROID_HOME = $AndroidSdk
if ($GradleCache) { $env:GRADLE_USER_HOME = $GradleCache }
$devices = @((& $adb devices) | Where-Object { $_ -match '\tdevice$' })
if ($LASTEXITCODE -ne 0 -or $devices.Count -ne 1) { throw 'Exactly one authorised Android device is required.' }
$labDevice = ($devices[0] -split '\s+')[0]
$foreground = [string](& $adb -s $labDevice shell dumpsys activity activities | Select-String 'topResumedActivity=' | Select-Object -First 1)
if (!$AllowForegroundHandoff -and $foreground -match 'com\.example\.ruffle(?!\.winter_lab\b)') {
    throw 'Another Ruffle app is foreground. Reserve the device before using -AllowForegroundHandoff.'
}
$runDirectory = Join-Path $labDirectory ('build/runs/' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null
$log = Join-Path $runDirectory 'drive.log'
$displayBaselines = @{}
Push-Location $labDirectory
try {
    if ($Fixed60Hz) {
        foreach ($setting in @('peak_refresh_rate', 'min_refresh_rate')) {
            $baseline = ([string](& $adb -s $labDevice shell settings get system $setting)).Trim()
            if ($LASTEXITCODE -ne 0 -or $baseline -notmatch '^(null|\d+(\.\d+)?)$') { throw "Cannot capture display baseline: $setting" }
            $displayBaselines[$setting] = $baseline
        }
        $displayBaselines | ConvertTo-Json | Set-Content (Join-Path $runDirectory 'display-baselines.json')
        foreach ($setting in $displayBaselines.Keys) {
            & $adb -s $labDevice shell settings put system $setting 60.0 | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Cannot set comparison refresh rate: $setting" }
        }
    }
    & $adb -s $labDevice shell dumpsys battery | Set-Content (Join-Path $runDirectory 'battery-before.txt')
    & $adb -s $labDevice shell dumpsys thermalservice | Set-Content (Join-Path $runDirectory 'thermal-before.txt')
    & $flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/comparison_test.dart "--dart-define=WINTER_SECONDS=$SecondsPerMode" "--dart-define=WINTER_ORDER=$ModeOrder" --keep-app-running -d $labDevice *> $log
    $driveResult = $LASTEXITCODE
    Get-Content $log -Tail 12
    if ($driveResult -ne 0) { throw "Winter comparison failed; inspect $log" }
    $report = Join-Path $labDirectory 'build/winter-report.json'
    if (!(Test-Path -LiteralPath $report)) { throw 'Successful driver did not produce a report.' }
    if ($Fixed60Hz) {
        $measurements = Get-Content -LiteralPath $report -Raw | ConvertFrom-Json
        foreach ($row in $measurements.reports) {
            foreach ($sample in @($row.before) + @($row.after) + @($row.samples)) {
                if ([Math]::Abs($sample.native.refreshHz - 60.0) -gt 0.5) { throw 'Actual display refresh differed from the requested 60 Hz baseline.' }
            }
        }
    }
    Copy-Item -LiteralPath $report -Destination (Join-Path $runDirectory 'report.json')
    Write-Host "Winter comparison passed. Local results: $runDirectory"
} finally {
    & $adb -s $labDevice shell dumpsys battery | Set-Content (Join-Path $runDirectory 'battery-after.txt')
    & $adb -s $labDevice shell dumpsys thermalservice | Set-Content (Join-Path $runDirectory 'thermal-after.txt')
    # Stop only this standalone lab. Never clear/uninstall a raffle package.
    & $adb -s $labDevice shell am force-stop $labPackage
    foreach ($setting in $displayBaselines.Keys) {
        if ($displayBaselines[$setting] -eq 'null') { & $adb -s $labDevice shell settings delete system $setting | Out-Null }
        else { & $adb -s $labDevice shell settings put system $setting $displayBaselines[$setting] | Out-Null }
        $restored = ([string](& $adb -s $labDevice shell settings get system $setting)).Trim()
        if ($LASTEXITCODE -ne 0 -or $restored -ne $displayBaselines[$setting]) { Write-Error "Display baseline restoration failed: $setting" }
    }
    Pop-Location
}
