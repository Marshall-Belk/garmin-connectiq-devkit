# ciqkit - single entry point for the garmin-connectiq-devkit toolkit.
#
# Install once with .\install.cmd (puts `ciqkit` on your PATH), then run from any
# Monkey C project directory (or set $env:CIQKIT_PROJECT = 'C:\path\to\project'):
#
#   ciqkit setup                 # check/bootstrap SDK, Java, key, VS Code extension
#   ciqkit build [device] [--release]
#   ciqkit test  [device] [test_name]
#   ciqkit check                 # publish-readiness gate (strict L3 + tests + .iq)
#   ciqkit export [out.iq]
#   ciqkit sim <cmd> [args]      # drive the simulator (launch, set, shot, scenario, ...)
#
# `ciqkit sim` is the simulator controller; run `ciqkit sim help` for its commands.
$ErrorActionPreference = 'Stop'
$scripts = Join-Path $PSScriptRoot 'scripts'

$cmd = 'help'
$rest = @()
if ($args.Count -gt 0) { $cmd = [string]$args[0] }
if ($args.Count -gt 1) { $rest = @($args[1..($args.Count - 1)]) }

$target = switch ($cmd) {
    'setup'  { 'setup.ps1' }
    'build'  { 'build.ps1' }
    'test'   { 'test.ps1' }
    'export' { 'export.ps1' }
    'check'  { 'check.ps1' }
    'sim'    { 'simctl.ps1' }
    'simctl' { 'simctl.ps1' }
    default  { '' }
}
if ($target) {
    $global:LASTEXITCODE = 0
    & (Join-Path $scripts $target) @rest
    exit $LASTEXITCODE
}
if ($cmd -in 'help', '-h', '--help') {
    Get-Content $PSCommandPath | Select-Object -First 13 | ForEach-Object { $_ -replace '^# ?', '' }
    exit 0
}
[Console]::Error.WriteLine("ciqkit: unknown command '$cmd' (try: ciqkit help)")
exit 1
