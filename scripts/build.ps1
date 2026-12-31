# scripts/build.ps1 - compile the target project for one device.
# Usage: ciqkit build [device] [--release]
. "$PSScriptRoot\..\lib\common.ps1"

# Parse args position-independently: first non-flag arg is the device.
$deviceArg = ''
$release = $false
foreach ($a in $args) {
    if ($a -in '--release', '-r') { $release = $true }
    elseif ("$a".StartsWith('-')) { Die "unknown flag: $a" }
    elseif (-not $deviceArg) { $deviceArg = "$a" }
    else { Die "unexpected extra arg: $a" }
}
$device = Get-CiqDevice $deviceArg

Import-CiqSdk
Assert-CiqKey
if (-not (Test-Path -LiteralPath $CIQKIT_JUNGLE)) { Die "no jungle at $CIQKIT_JUNGLE (set CIQKIT_JUNGLE in ciqkit.conf)" }
New-Item -ItemType Directory -Force -Path $CIQKIT_BIN | Out-Null
$out = Get-CiqPrg $device

$mode = if ($release) { 'release' } else { 'debug' }
Write-Host "Building $CIQKIT_APP for $device ($mode, typecheck $CIQKIT_TYPECHECK)..."
$flags = @('-f', $CIQKIT_JUNGLE, '-d', $device, '-y', $CIQKIT_DEV_KEY, '-o', $out) + (Get-CiqStrictFlags)
if ($release) { $flags += '-r', '-O', '2' }
Invoke-CiqTool (Join-Path $CiqSdkBin 'monkeyc.bat') $flags
if ($LASTEXITCODE -ne 0) { Die "build failed for $device" }
Write-Host "Built $out"
exit 0
