# install.ps1 - put the `ciqkit` command on your PATH. Run it through install.cmd.
#
# Writes a small ciqkit.cmd launcher into a bin directory (default
# %USERPROFILE%\.local\bin) and adds that directory to your USER Path. A launcher is
# used instead of a symlink because symlinks need admin rights or Developer Mode.
# Re-runnable, no admin rights. Override the location with $env:CIQKIT_BINDIR.
$ErrorActionPreference = 'Stop'
$binDir = if ($env:CIQKIT_BINDIR) { $env:CIQKIT_BINDIR } else { Join-Path $HOME '.local\bin' }

New-Item -ItemType Directory -Force -Path $binDir | Out-Null
$launcher = Join-Path $binDir 'ciqkit.cmd'
$target = Join-Path $PSScriptRoot 'ciqkit.cmd'
$text = "@echo off`r`ncall `"$target`" %*`r`nexit /b %ERRORLEVEL%`r`n"
[IO.File]::WriteAllText($launcher, $text, [Text.Encoding]::Default)
Write-Host "[ok] $launcher -> $target"

# Edit the registry value directly: it keeps entries such as %USERPROFILE%\bin
# unexpanded, which [Environment]::SetEnvironmentVariable would flatten.
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
try {
    $raw = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $have = [Environment]::ExpandEnvironmentVariables($raw).Split(';') | ForEach-Object { $_.TrimEnd('\') }
    if ($have -contains $binDir.TrimEnd('\')) {
        Write-Host "[ok] $binDir is already on your user Path"
    } else {
        $new = if ($raw) { $raw.TrimEnd(';') + ';' + $binDir } else { $binDir }
        $key.SetValue('Path', $new, 'ExpandString')
        # Setting any user variable through .NET tells Explorer to reload the environment.
        [Environment]::SetEnvironmentVariable('CIQKIT_INSTALL_PING', '1', 'User')
        [Environment]::SetEnvironmentVariable('CIQKIT_INSTALL_PING', $null, 'User')
        Write-Host "[ok] added $binDir to your user Path. Open a NEW terminal to pick it up."
    }
} finally { $key.Close() }

Write-Host ''
Write-Host 'Next:  ciqkit setup   # check/bootstrap SDK, Java, key, extension'
