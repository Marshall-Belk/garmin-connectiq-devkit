# scripts/export.ps1 - build the Connect IQ Store package (.iq) for all devices.
# Usage: ciqkit export [output.iq]
. "$PSScriptRoot\..\lib\common.ps1"

Import-CiqSdk
Assert-CiqKey
New-Item -ItemType Directory -Force -Path $CIQKIT_BIN | Out-Null
$out = if ($args.Count -gt 0) { Get-CiqFullPath "$($args[0])" } else { Join-Path $CIQKIT_BIN "$CIQKIT_APP.iq" }

$flags = @('-e', '-f', $CIQKIT_JUNGLE, '-y', $CIQKIT_DEV_KEY, '-o', $out) + (Get-CiqStrictFlags) + @('-r', '-O', '2')
Invoke-CiqTool (Join-Path $CiqSdkBin 'monkeyc.bat') $flags
if ($LASTEXITCODE -ne 0) { Die 'export failed' }
Write-Host "Exported $out"
exit 0
