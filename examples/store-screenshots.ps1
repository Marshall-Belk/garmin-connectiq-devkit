# examples/store-screenshots.ps1 - capture a curated set of marketing screenshots
# for a Connect IQ Store listing (or a README).
#
# Edit the $shots list below to match how you want your app presented. Each entry
# is a name and its `ciqkit sim set` state. File-based state gives clean, repeatable
# frames; add weather/AOD frames with the [UI] commands if you want them.
#
# Usage (from your project dir, or set $env:CIQKIT_PROJECT):
#   powershell -ExecutionPolicy Bypass -File \path\to\garmin-connectiq-devkit\examples\store-screenshots.ps1
$ErrorActionPreference = 'Stop'
$ciqkit = Join-Path (Split-Path $PSScriptRoot -Parent) 'ciqkit.cmd'
. "$PSScriptRoot\..\lib\common.ps1"   # for $CIQKIT_SHOT_DIR, the project's screenshot folder
$out = Join-Path $CIQKIT_SHOT_DIR 'store'

$shots = [ordered]@{
    '01-hero'     = 'battery=78', 'charging=off', 'dnd=off', 'notify=0', 'time=24'
    '02-charging' = 'battery=41', 'charging=on'
    '03-notifs'   = 'notify=3', 'dnd=off'
    '04-night'    = , 'dnd=on'
}

foreach ($name in $shots.Keys) {
    $state = $shots[$name]
    Write-Host "==> $name  ($state)"
    & $ciqkit sim set --no-shot @state
    if ($LASTEXITCODE -ne 0) { exit 1 }
    & $ciqkit sim shot (Join-Path $out "$name.png")
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

# Example UI-only frames (uncomment to use):
# & $ciqkit sim display aod;  & $ciqkit sim shot "$out\05-aod.png";  & $ciqkit sim display high
# & $ciqkit sim weather --avail on --cond Rain --temp 9; & $ciqkit sim shot "$out\06-rain.png"

Write-Host "Store screenshots in: $out"
