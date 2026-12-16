[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Adb,
    [Parameter(Mandatory)] [string]$Aapt,
    [Parameter(Mandatory)] [string]$ApkSigner,
    [Parameter(Mandatory)] [string]$OldApk,
    [Parameter(Mandatory)] [string]$NewApk
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
Set-Location -LiteralPath $repoRoot
foreach ($variable in 'Adb','Aapt','ApkSigner','OldApk','NewApk') {
    Set-Variable -Name $variable -Value (Resolve-Path -LiteralPath (Get-Variable -Name $variable -ValueOnly)).Path
}
$testApp = 'com.example.ruffle.m6release'
function Inspect-Apk([string]$Path) {
    $badging = & $Aapt dump badging $Path
    if ($LASTEXITCODE -ne 0) { throw 'APK metadata inspection failed.' }
    $package = $badging | Where-Object { $_ -match "^package: name='com\.example\.ruffle\.m6release' versionCode='(\d+)'" }
    if (-not $package -or $package.Count -ne 1) { throw 'Use only isolated M6 APKs.' }
    $version = [regex]::Match($package, "versionCode='(\d+)'").Groups[1].Value
    $signatures = & $ApkSigner verify --print-certs $Path
    if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
    $certificate = @($signatures | ForEach-Object {
        if ($_ -match '^Signer #1 certificate SHA-256 digest: ([0-9a-fA-F]+)$') { $Matches[1].ToLowerInvariant() }
    })
    if ($certificate.Count -ne 1) { throw 'Expected one verified signing certificate.' }
    return @{ version = [int]$version; certificate = $certificate[0]; sha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant(); bytes = (Get-Item -LiteralPath $Path).Length }
}
$old = Inspect-Apk $OldApk
$new = Inspect-Apk $NewApk
if ($old.version -ne 1 -or $new.version -ne 2 -or $old.certificate -ne $new.certificate) {
    throw 'Rehearsal requires version 1 -> 2 with the same verified certificate.'
}
$devices = @((& $Adb devices) | Where-Object { $_ -match '\tdevice$' })
if ($LASTEXITCODE -ne 0 -or $devices.Count -ne 1) { throw 'Exactly one authorised device is required.' }
$galaxy = ($devices[0] -split '\s+')[0]
function Device([string[]]$Arguments) {
    $output = & $Adb -s $galaxy @Arguments
    if ($LASTEXITCODE -ne 0) { throw 'ADB update-rehearsal operation failed.' }
    return $output
}
if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") {
    throw 'Finish the existing isolated M6 run before this rehearsal.'
}
function Protected-Apk([string]$Package) {
    if ((Device -Arguments @('shell','pm','list','packages',$Package)) -notcontains "package:$Package") {
        return 'absent'
    }
    $paths = @(Device -Arguments @('shell','pm','path',$Package))
    if (-not $paths.Count) { return 'absent' }
    $base = $paths | Where-Object { $_ -match '/base\.apk$' }
    if (@($base).Count -ne 1) { throw 'Cannot identify protected app base APK.' }
    $path = $base.Substring('package:'.Length)
    $digest = [string](Device -Arguments @('shell','sha256sum',$path))
    if ($digest -notmatch '^([0-9a-f]{64})\s') { throw 'Cannot inspect protected app fingerprint.' }
    return $Matches[1]
}
$protected = @{}
foreach ($package in 'com.example.ruffle') {
    $protected[$package] = Protected-Apk $package
}
$restoreMain = @((Device -Arguments @('shell','dumpsys','activity','activities')) |
    Where-Object { $_ -match 'topResumedActivity=.*com\.example\.ruffle/' }).Count -gt 0
$logRoot = Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
$seenProcesses = [Collections.Generic.HashSet[string]]::new()
function Installed-Version {
    $info = (Device -Arguments @('shell','dumpsys','package',$testApp)) -join "`n"
    if ($info -notmatch '(?m)^\s*versionCode=(\d+)\b') { throw 'Installed version unavailable.' }
    return [int]$Matches[1]
}
function Run-Probe([string]$Phase, [string]$Marker) {
    Device -Arguments @('shell','am','start','-W','-n',"$testApp/com.example.ruffle.MainActivity") | Set-Content "$logRoot/m6-update-$Phase-launch.log"
    $testProcess = ([string](Device -Arguments @('shell','pidof',$testApp))).Trim()
    if ($testProcess -notmatch '^\d+$' -or -not $seenProcesses.Add($testProcess)) { throw 'Expected a fresh isolated process.' }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = Device -Arguments @('logcat',"--pid=$testProcess",'-d','-v','brief')
        $lines | Set-Content "$logRoot/m6-update-$Phase-process-local.log"
        $joined = $lines -join "`n"
        if ($joined -match 'M6_UPDATE_FAILED|FATAL EXCEPTION|Unhandled Exception') { throw "Probe failed: $Phase; inspect ignored local logs." }
        if ($joined.Contains($Marker)) {
            $lines | Select-String 'M6_UPDATE_' | ForEach-Object { $_.Line }
            return
        }
        Start-Sleep -Milliseconds 250
    } while ($timer.Elapsed.TotalSeconds -lt 90)
    throw "Update probe timed out: $Phase"
}
$ownsTestApp = $false
try {
    $ownsTestApp = $true
    Device -Arguments @('install',$OldApk)
    if ((Installed-Version) -ne 1) { throw 'Old version not installed.' }
    Run-Probe 'seed' 'M6_UPDATE_SEEDED'
    Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
    # This is the update under test: no uninstall, clear-data or downgrade flag.
    Device -Arguments @('install','-r',$NewApk)
    if ((Installed-Version) -ne 2) { throw 'Version increment not applied.' }
    Run-Probe 'verify' 'M6_UPDATE_VERIFIED'
    Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
    Run-Probe 'cold-relaunch' 'M6_UPDATE_VERIFIED'
    @{ old = $old; new = $new; update = 'install -r'; cold_relaunch = $true; provisional_debug_signing = $true } |
        ConvertTo-Json -Depth 4 | Set-Content "$logRoot/m6-update-artifacts.json"
    Write-Output 'M6 version 1 -> 2 and cold-relaunch preservation passed; final pilot signing remains deferred.'
} finally {
    if ($ownsTestApp) {
        Device -Arguments @('shell','am','force-stop',$testApp) | Out-Null
        if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") {
            Device -Arguments @('uninstall',$testApp)
        }
        if ((Device -Arguments @('shell','pm','list','packages',$testApp)) -contains "package:$testApp") { throw 'Isolated package remains installed.' }
    }
    foreach ($package in $protected.Keys) {
        if ((Protected-Apk $package) -ne $protected[$package]) { throw 'Protected app APK fingerprint changed.' }
    }
    if ($restoreMain) {
        Device -Arguments @('shell','am','start','-W','-n','com.example.ruffle/com.example.ruffle.MainActivity') | Out-Null
    }
    Write-Output 'M6 update package absent; ordinary Ruffle APK unchanged; no research package targeted.'
}
