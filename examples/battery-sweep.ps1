# examples/battery-sweep.ps1 - screenshot the app at several battery levels.
#
# A concrete, deterministic automation: no AI needed. Produces one PNG per level
# so you can compare how the face renders battery state (e.g. the charging color).
#
# Usage (from your project dir, or set $env:CIQKIT_PROJECT):
#   powershell -ExecutionPolicy Bypass -File \path\to\garmin-connectiq-devkit\examples\battery-sweep.ps1 [levels...]
# Default levels: 100 50 20 8 (each screenshotted; 8 also shown charging).
$ErrorActionPreference = 'Stop'
$ciqkit = Join-Path (Split-Path $PSScriptRoot -Parent) 'ciqkit.cmd'
$levels = if ($args.Count -gt 0) { $args } else { 100, 50, 20, 8 }
. "$PSScriptRoot\..\lib\common.ps1"   # for $CIQKIT_SHOT_DIR, the project's screenshot folder
$out = Join-Path $CIQKIT_SHOT_DIR 'battery-sweep'

function Save-Frame([string]$Name, [string[]]$State) {
    & $ciqkit sim set --no-shot @State
    if ($LASTEXITCODE -ne 0) { exit 1 }
    & $ciqkit sim shot (Join-Path $out "$Name.png")
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

foreach ($level in $levels) {
    Write-Host "==> battery $level% (not charging)"
    Save-Frame "battery-$level" "battery=$level", 'charging=off'
}
Write-Host '==> battery 8% (charging)'
Save-Frame 'battery-8-charging' 'battery=8', 'charging=on'

Write-Host "Done. Compare: $out"
