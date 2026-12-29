# examples/smoke-test.ps1 - end-to-end sanity check for a project.
#
# Builds, runs unit tests, launches the simulator, and screenshots the app.
# Run it from your Monkey C project directory (or set $env:CIQKIT_PROJECT):
#
#   powershell -ExecutionPolicy Bypass -File \path\to\garmin-connectiq-devkit\examples\smoke-test.ps1
#
# Exits non-zero if any step fails.
$ErrorActionPreference = 'Stop'
$ciqkit = Join-Path (Split-Path $PSScriptRoot -Parent) 'ciqkit.cmd'

foreach ($step in @('build'), @('test'), @('sim', 'launch'), @('sim', 'shot')) {
    Write-Host "==> $step"
    & $ciqkit @step
    if ($LASTEXITCODE -ne 0) { Write-Host "Smoke test FAILED at: $step"; exit 1 }
}
Write-Host 'Smoke test OK.'
