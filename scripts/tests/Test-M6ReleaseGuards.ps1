[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$work = Join-Path $repoRoot ('.project-setup/m6-release-guards-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work -Force | Out-Null
$adb = Join-Path $work 'fake-adb.ps1'
$aapt = Join-Path $work 'fake-aapt.ps1'
$logPrefix = 'm6-release-guards-' + [guid]::NewGuid().ToString('N')
$apk = Join-Path $work 'fixture.apk'
Set-Content -LiteralPath $apk -Value 'host-only fixture, not an APK'
Set-Content -LiteralPath $aapt -Value @'
Write-Output "package: name='com.example.ruffle.m6release' versionCode='1'"
exit 0
'@
Set-Content -LiteralPath $adb -Value @'
$command = $args -join ' '
Add-Content -LiteralPath $env:RUFFLE_M6_GUARD_TRACE -Value $command
$installed = $env:RUFFLE_M6_GUARD_TRACE + '.installed'
$case = $env:RUFFLE_M6_GUARD_CASE
if ($command -eq 'devices') { Write-Output "synthetic`tdevice"; exit 0 }
if ($command -match 'shell pm list packages') {
    if ($case -eq 'preflight-failure') { exit 1 }
    if ($command.EndsWith('com.example.ruffle.m6release') -and
        ($case -eq 'existing-package' -or (Test-Path -LiteralPath $installed))) {
        Write-Output 'package:com.example.ruffle.m6release'
    }
    exit 0
}
if ($command -match ' install ') {
    if ($case -eq 'install-failure') { exit 1 }
    Set-Content -LiteralPath $installed -Value 'owned fake package'
    exit 0
}
if ($command -match ' uninstall ') {
    if ($case -eq 'uninstall-failure') { exit 1 }
    Remove-Item -LiteralPath $installed -ErrorAction SilentlyContinue
    exit 0
}
if ($command -match 'shell am force-stop' -and $case -eq 'force-stop-failure') { exit 1 }
if ($command -match 'shell pidof') { Write-Output '12345'; exit 0 }
if ($command -match ' logcat ') {
    if ($case -eq 'logcat-failure') { exit 1 }
    Write-Output 'M6_RELEASE_TRANSACTION_OPEN M6_RELEASE_RECOVERED_PASS M6_STARTUP_HOME M6_STARTUP_PASS'
}
exit 0
'@
$oldCase = $env:RUFFLE_M6_GUARD_CASE
$oldTrace = $env:RUFFLE_M6_GUARD_TRACE
try {
    foreach ($case in 'preflight-failure','existing-package','install-failure','logcat-failure','force-stop-failure','uninstall-failure','success') {
        $env:RUFFLE_M6_GUARD_CASE = $case
        $env:RUFFLE_M6_GUARD_TRACE = Join-Path $work ($case + '.trace')
        $output = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $repoRoot 'scripts/Test-M6Release.ps1') -Adb $adb -Aapt $aapt -SecurityApk $apk -StartupApk $apk -LogPrefix "$logPrefix-$case" 2>&1
        $exitCode = $LASTEXITCODE
        $output | Set-Content -LiteralPath (Join-Path $work ($case + '.log'))
        if (($case -eq 'success') -ne ($exitCode -eq 0)) { throw "Unexpected exit for $case ($exitCode); inspect ignored host logs." }
        $trace = Get-Content -LiteralPath $env:RUFFLE_M6_GUARD_TRACE
        if ($case -in 'preflight-failure','existing-package') {
            if ($trace -match ' install | uninstall |force-stop') { throw "Preflight mutated a package: $case" }
        }
        if ($case -eq 'install-failure' -and ($trace -match ' uninstall |force-stop')) { throw 'Failed installation granted cleanup ownership.' }
        if ($case -eq 'force-stop-failure' -and -not ($trace -match ' uninstall ')) { throw 'Stop failure skipped package cleanup.' }
        if ($case -eq 'success' -and (Test-Path -LiteralPath ($env:RUFFLE_M6_GUARD_TRACE + '.installed'))) { throw 'Successful cleanup left a package.' }
        Write-Output "PASS $case"
    }
} finally {
    $env:RUFFLE_M6_GUARD_CASE = $oldCase
    $env:RUFFLE_M6_GUARD_TRACE = $oldTrace
}
