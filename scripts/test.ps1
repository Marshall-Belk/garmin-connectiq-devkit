# scripts/test.ps1 - build the (:test) binary and run unit tests in the simulator.
# Usage: ciqkit test [device] [test_name]
# Env:   CIQKIT_TEST_TIMEOUT=300  seconds before a silent run counts as a failure
. "$PSScriptRoot\..\lib\common.ps1"

$device = Get-CiqDevice $(if ($args.Count -gt 0) { "$($args[0])" } else { '' })
$testName = if ($args.Count -gt 1) { "$($args[1])" } else { '' }
$timeout = [int](Get-CiqSetting 'CIQKIT_TEST_TIMEOUT' '300')
Import-CiqSdk
Assert-CiqKey
New-Item -ItemType Directory -Force -Path $CIQKIT_BIN | Out-Null
$out = Join-Path $CIQKIT_BIN "$CIQKIT_APP-test-$device.prg"

Write-Host "Building test binary for $device (typecheck $CIQKIT_TYPECHECK)..."
$flags = @('-f', $CIQKIT_JUNGLE, '-d', $device, '-y', $CIQKIT_DEV_KEY, '-o', $out, '-t') + (Get-CiqStrictFlags)
Invoke-CiqTool (Join-Path $CiqSdkBin 'monkeyc.bat') $flags
if ($LASTEXITCODE -ne 0) { Die 'test build failed' }

Start-CiqSim
Write-Host "Running tests on $device..."
# monkeydo.bat takes /t where the macOS script takes -t.
$runArgs = @((Format-CiqArg $out), $device, '/t')
if ($testName) { $runArgs += $testName }
$log = [IO.Path]::GetTempFileName()
$errLog = [IO.Path]::GetTempFileName()
try {
    $p = Start-Process -FilePath (Join-Path $CiqSdkBin 'monkeydo.bat') -ArgumentList $runArgs `
        -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError $errLog
    $null = $p.Handle   # 5.1 only reports ExitCode if the handle was opened early
    $finished = $p.WaitForExit($timeout * 1000)
    if (-not $finished) { & taskkill.exe /T /F /PID $p.Id | Out-Null }
    $text = "$(Get-Content -LiteralPath $log -Raw)$(Get-Content -LiteralPath $errLog -Raw)"
} finally {
    Remove-Item -LiteralPath $log, $errLog -ErrorAction SilentlyContinue
}
Write-Host $text
if (-not $finished) { Die "tests did not finish within $timeout s (try: ciqkit sim stop, then run again)" }

# monkeydo's exit code is unreliable (SDK 9.2 can exit 1 on a passing suite), so trust
# the summary line. Its wording varies: "failed=0, errors=0" or "failures=0, errors=0".
if ($text -match 'PASSED \([^)]*fail(ed|ures)=0, errors=0\)') { exit 0 }
Die 'tests failed, or no test summary was printed'
