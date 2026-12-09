[CmdletBinding()]
param(
    [string]$Base = 'origin/main'
)

$ErrorActionPreference = 'Stop'
$root = (& git rev-parse --show-toplevel)
if ($LASTEXITCODE -ne 0) { throw 'Run inside the Ruffle repository.' }
Push-Location $root
try {
    $changed = @(& git diff --name-only "$Base...HEAD")
    if ($LASTEXITCODE -ne 0) { throw "Cannot compare against $Base." }
    $changed += @(& git diff --name-only HEAD)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read working-tree changes.' }
    $changed += @(& git ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read untracked files.' }
    $changed = @($changed | Where-Object { $_ } | Sort-Object -Unique)
    Write-Output 'Changed paths:'
    $changed | ForEach-Object { Write-Output "  $_" }
    if (@($changed | Where-Object { $_ -match '^(lib/|android/|test/|integration_test/|test_driver/|tool/|pubspec\.(yaml|lock)$|analysis_options\.yaml$|\.github/workflows/android-baseline\.yml$)' }).Count) {
        Write-Output 'Recommended: one Android baseline run (dependency lock, formatting, analysis, encryption tests, release APK build).'
    } else {
        Write-Output 'Recommended: no Android baseline run based on the changed paths.'
    }
    Write-Output 'Assessment only: confirm the CI plan before triggering a run.'
} finally {
    Pop-Location
}
