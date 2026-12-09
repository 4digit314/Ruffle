[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Flutter,
    [Parameter(Mandatory)] [string]$Adb,
    [Parameter(Mandatory)] [string]$Device
)

$ErrorActionPreference = 'Stop'
$installed = @(& $Adb -s $Device shell pm list packages com.example.ruffle)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect the selected device.' }
if ($installed | Where-Object { $_.Trim() -eq 'package:com.example.ruffle' }) {
    throw 'The base Ruffle app is installed. Use a dedicated test device without it: Flutter drive may uninstall it even when testing the isolated app ID.'
}
$previous = $env:RUFFLE_WP02_ISOLATED
try {
    $env:RUFFLE_WP02_ISOLATED = '1'
    & $Flutter drive --profile --keep-app-running --driver test_driver/integration_test.dart --target integration_test/android_encryption_test.dart -d $Device
    if ($LASTEXITCODE -ne 0) { throw 'WP02 device test failed.' }
} finally {
    $env:RUFFLE_WP02_ISOLATED = $previous
}
