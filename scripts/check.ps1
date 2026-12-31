# scripts/check.ps1 - publish-readiness preflight for a Connect IQ project.
#
# Runs the gate Garmin effectively requires before a Store submission, and fails
# on the first problem so issues are caught from day one instead of at submit time:
#
#   1. Strict RELEASE build for EVERY target device (type-check level 3 + warnings).
#   2. Unit tests (must report no failures and no errors).
#   3. Store package export (.iq) for all devices.
#
# Usage:  ciqkit check             # from a project dir (or set CIQKIT_PROJECT)
# Env:    CIQKIT_TYPECHECK=3 (default, strict)  CIQKIT_WARN=on (default)
. "$PSScriptRoot\..\lib\common.ps1"

function Write-Pass([string]$Text) { Write-Host "  [ok] $Text" -ForegroundColor Green }
function Write-Head([string]$Text) { Write-Host "`n==> $Text" -ForegroundColor Cyan }

# Run a toolkit script in a child process and capture everything it prints. Quiet on
# success except for compiler warnings, which would otherwise go unseen.
function Invoke-Step([string]$Script, [string[]]$Arguments) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $lines = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot $Script) @Arguments 2>&1 |
        ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($code -ne 0) {
        $lines | ForEach-Object { Write-Host $_ }
        Die "$Script failed"
    }
    return $lines
}
function Show-Warnings([string[]]$Lines) {
    $Lines | Where-Object { $_ -match '^WARNING' } | ForEach-Object { Write-Host "  [!] $_" -ForegroundColor Yellow }
}

if ($CIQKIT_DEVICES.Count -eq 0) { Die 'no devices - set CIQKIT_DEVICES or add products to manifest.xml' }

Write-Head "Publish-readiness check for $CIQKIT_APP"
Write-Host "  devices: $CIQKIT_DEVICES"
Write-Host "  type-check level: $CIQKIT_TYPECHECK   warnings: $CIQKIT_WARN"

Write-Head '1/3 Strict release build (all devices)'
foreach ($d in $CIQKIT_DEVICES) {
    $output = Invoke-Step 'build.ps1' @($d, '--release')
    Show-Warnings $output
    Write-Pass "release build OK: $d"
}

Write-Head '2/3 Unit tests'
$output = Invoke-Step 'test.ps1' @($CIQKIT_DEVICE_DEFAULT)
$output | Where-Object { $_ -match 'PASSED \(' } | ForEach-Object { Write-Host "  $_" }
Write-Pass 'tests passed'

Write-Head '3/3 Store package export'
$null = Invoke-Step 'export.ps1' @()
Write-Pass "exported $(Join-Path $CIQKIT_BIN "$CIQKIT_APP.iq")"

Write-Head 'READY'
Write-Host @"
  Build (strict L$CIQKIT_TYPECHECK), tests, and export all passed.
  Still your responsibility before submitting (see docs/PUBLISHING.md):
    - Minimal permissions in manifest.xml
    - Store assets (icon, screenshots, description)
    - On-device soak test on real hardware
"@
exit 0
