# lib/common.ps1 - shared config, environment, and helpers for the toolkit.
# Dot-source this from every script:  . "$PSScriptRoot\..\lib\common.ps1"
#
# It resolves, in order:
#   1. The TARGET PROJECT (the Monkey C app you are building/testing).
#   2. Project config from  <project>\ciqkit.conf  (see ciqkit.conf.example).
#   3. The Connect IQ SDK + a Java runtime.
#   4. The developer key.
#
# Environment variables win over ciqkit.conf, which wins over the defaults, so the
# toolkit can live anywhere and drive any project.
#
# Must stay compatible with Windows PowerShell 5.1 (ships with Windows): plain ASCII
# source, no `&&`, `??` or ternaries.

$ErrorActionPreference = 'Stop'

function Die([string]$Message) {
    [Console]::Error.WriteLine("ciqkit: $Message")
    exit 1
}

# --- toolkit + project roots ------------------------------------------------
$CIQKIT_HOME = Split-Path $PSScriptRoot -Parent
$CIQKIT_PROJECT = if ($env:CIQKIT_PROJECT) { $env:CIQKIT_PROJECT } else { (Get-Location).ProviderPath }
if (-not (Test-Path -LiteralPath $CIQKIT_PROJECT -PathType Container)) { Die "project folder not found: $CIQKIT_PROJECT" }
$CIQKIT_PROJECT = (Resolve-Path -LiteralPath $CIQKIT_PROJECT).ProviderPath.TrimEnd('\')

$CiqGarminDir = Join-Path $env:APPDATA 'Garmin\ConnectIQ'

# ciqkit.conf is read as data (KEY="value" lines), never executed. $HOME,
# $CIQKIT_PROJECT and %NAME% references inside values are expanded.
$CiqConf = @{}
$confFile = Join-Path $CIQKIT_PROJECT 'ciqkit.conf'
if (Test-Path -LiteralPath $confFile) {
    foreach ($line in Get-Content -LiteralPath $confFile) {
        if ($line -match '^\s*(CIQKIT_[A-Z_]+)\s*=\s*(?:"([^"]*)"|([^#]*))') {
            $name = $Matches[1]
            $value = if ($null -ne $Matches[2]) { $Matches[2] } else { ([string]$Matches[3]).Trim() }
            $value = $value.Replace('${HOME}', $HOME).Replace('$HOME', $HOME)
            $value = $value.Replace('${CIQKIT_PROJECT}', $CIQKIT_PROJECT).Replace('$CIQKIT_PROJECT', $CIQKIT_PROJECT)
            $CiqConf[$name] = [Environment]::ExpandEnvironmentVariables($value)
        }
    }
}

function Get-CiqSetting([string]$Name, [string]$Default = '') {
    $fromEnv = [Environment]::GetEnvironmentVariable($Name)
    if ($fromEnv) { return $fromEnv }
    if ($CiqConf[$Name]) { return $CiqConf[$Name] }
    return $Default
}

# Turn a user-supplied path into a full one. .NET calls and the simulator's save
# dialog do not share PowerShell's current directory, so relative paths are unsafe.
function Get-CiqFullPath([string]$Path) {
    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
}

# --- project settings (with defaults) ---------------------------------------
$CIQKIT_JUNGLE = Get-CiqFullPath (Get-CiqSetting 'CIQKIT_JUNGLE' (Join-Path $CIQKIT_PROJECT 'monkey.jungle'))
$CIQKIT_BIN = Get-CiqFullPath (Get-CiqSetting 'CIQKIT_BIN' (Join-Path $CIQKIT_PROJECT 'bin'))
# Optional: one folder for everything tests produce (builds, results, pictures). There is no
# default folder, because a project may not ignore a new one in Git: unset, it all stays in bin.
$CIQKIT_TEST_DIR = Get-CiqSetting 'CIQKIT_TEST_DIR'
if ($CIQKIT_TEST_DIR) { $CIQKIT_TEST_DIR = Get-CiqFullPath $CIQKIT_TEST_DIR }
$defaultShots = if ($CIQKIT_TEST_DIR) { Join-Path $CIQKIT_TEST_DIR 'pictures' } else { Join-Path $CIQKIT_BIN 'screenshots' }
$CIQKIT_SHOT_DIR = Get-CiqFullPath (Get-CiqSetting 'CIQKIT_SHOT_DIR' $defaultShots)
# App/PRG basename. Default: the target project's directory name.
$CIQKIT_APP = Get-CiqSetting 'CIQKIT_APP' (Split-Path $CIQKIT_PROJECT -Leaf)

# Devices: explicit CIQKIT_DEVICES wins; else parse manifest.xml <iq:product id>.
$CIQKIT_DEVICES = @((Get-CiqSetting 'CIQKIT_DEVICES') -split '\s+' | Where-Object { $_ })
$manifestFile = Join-Path $CIQKIT_PROJECT 'manifest.xml'
if ($CIQKIT_DEVICES.Count -eq 0 -and (Test-Path -LiteralPath $manifestFile)) {
    $manifestText = [IO.File]::ReadAllText($manifestFile)
    $CIQKIT_DEVICES = @([regex]::Matches($manifestText, 'iq:product\s+id="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
}
$firstDevice = if ($CIQKIT_DEVICES.Count -gt 0) { $CIQKIT_DEVICES[0] } else { '' }
$CIQKIT_DEVICE_DEFAULT = Get-CiqSetting 'CIQKIT_DEVICE_DEFAULT' $firstDevice

# Developer key: env/conf override, else a shared per-user key outside any repo.
$defaultKey = if ($env:GARMIN_DEV_KEY) { $env:GARMIN_DEV_KEY } else { Join-Path $HOME '.garmin\keys\developer_key.der' }
$CIQKIT_DEV_KEY = Get-CiqFullPath (Get-CiqSetting 'CIQKIT_DEV_KEY' $defaultKey)

# Publish-readiness defaults: strict type checking (level 3) + warnings, always.
# Garmin's type-check levels: 0 off, 1 gradual, 2 informative, 3 strict (enforced).
$CIQKIT_TYPECHECK = Get-CiqSetting 'CIQKIT_TYPECHECK' '3'
$CIQKIT_WARN = Get-CiqSetting 'CIQKIT_WARN' 'on'

# How to wait for the simulator. 'fixed' waits the same number of seconds every time. 'ready'
# goes on as soon as the app is on the screen, and fails if it never gets there.
$CIQKIT_WAIT = Get-CiqSetting 'CIQKIT_WAIT' 'fixed'

function Get-CiqStrictFlags {
    $flags = @('-l', $CIQKIT_TYPECHECK)
    if ($CIQKIT_WARN -eq 'on') { $flags += '-w' }
    return $flags
}

# --- helpers ----------------------------------------------------------------
# Run a program, stream its output, and return nothing; check $LASTEXITCODE after.
# monkeyc writes warnings to stderr, and PowerShell 5.1 turns redirected stderr into
# terminating errors under 'Stop', so relax that for the duration of the call.
function Invoke-CiqTool([string]$Exe, [string[]]$Arguments) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $Exe @Arguments 2>&1 | ForEach-Object { Write-Host ([string]$_) } }
    finally { $ErrorActionPreference = $previous }
}

function Import-CiqSdk {
    $cfg = Join-Path $CiqGarminDir 'current-sdk.cfg'
    if (-not (Test-Path -LiteralPath $cfg)) { Die 'no active Connect IQ SDK. Run: ciqkit setup' }
    $sdk = ([IO.File]::ReadAllText($cfg)).Trim().TrimEnd('\')
    if (-not (Test-Path -LiteralPath (Join-Path $sdk 'bin\monkeyc.bat'))) { Die "SDK path invalid: $sdk" }
    $script:CiqSdkBin = Join-Path $sdk 'bin'
    # The SDK's .bat files call plain `java`. Prefer JAVA_HOME when it is set.
    if ($env:JAVA_HOME -and (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
        $javaBin = Join-Path $env:JAVA_HOME 'bin'
        if (($env:Path -split ';') -notcontains $javaBin) { $env:Path = "$javaBin;$env:Path" }
    }
    if (-not (Get-Command java.exe -ErrorAction SilentlyContinue)) { Die 'java not found on PATH. Run: ciqkit setup' }
}

function Assert-CiqKey {
    if (-not (Test-Path -LiteralPath $CIQKIT_DEV_KEY)) {
        Die "developer key not found: $CIQKIT_DEV_KEY (run ciqkit setup, or set CIQKIT_DEV_KEY)"
    }
}

function Get-CiqPrg([string]$Device) { return Join-Path $CIQKIT_BIN "$CIQKIT_APP-$Device.prg" }

function Get-CiqDevice([string]$Device) {  # the device to use: arg, else project default
    if (-not $Device) { $Device = $CIQKIT_DEVICE_DEFAULT }
    if (-not $Device) { Die 'no device (pass one or set CIQKIT_DEVICES in ciqkit.conf)' }
    return $Device
}

# --- simulator process ------------------------------------------------------
# Match on the SDK folder too: "simulator.exe" is a common name, and this list is what
# Stop-CiqSim kills.
function Get-CiqSimProcess {
    return @(Get-Process -Name 'simulator' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -like '*\connectiq-sdk-*\bin\simulator.exe' })
}
function Test-CiqSimRunning { return (Get-CiqSimProcess).Count -gt 0 }

# The simulator takes apps on the first free one of these ports.
function Get-CiqSimPorts {
    return @([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners() |
        Where-Object { $_.Port -ge 1234 -and $_.Port -le 1238 } | ForEach-Object { $_.Port } | Select-Object -Unique)
}

function Start-CiqSim {
    Import-CiqSdk
    if (Test-CiqSimRunning) { return }
    $before = @(Get-CiqSimPorts)
    Start-Process -FilePath (Join-Path $CiqSdkBin 'simulator.exe') -WorkingDirectory $CiqSdkBin
    for ($i = 0; $i -lt 60; $i++) {
        if (Get-CiqSimProcess | Where-Object { $_.MainWindowHandle -ne 0 }) {
            # It can take an app once it listens on a new port. Without that sign, 3 seconds.
            for ($j = 0; $j -lt 30; $j++) {
                if ($CIQKIT_WAIT -eq 'ready' -and (Get-CiqSimPorts | Where-Object { $_ -notin $before })) { return }
                Start-Sleep -Milliseconds 100
            }
            return
        }
        Start-Sleep -Milliseconds 500
    }
    Die 'simulator did not start'
}

# A hard kill on purpose: a clean exit rewrites simulator.ini and would undo our edit.
function Stop-CiqSim {
    if (-not (Test-CiqSimRunning)) { return }
    Get-CiqSimProcess | Stop-Process -Force
    for ($i = 0; $i -lt 20; $i++) {
        if (-not (Test-CiqSimRunning)) { return }
        Start-Sleep -Milliseconds 500
    }
    Die 'could not stop the simulator'
}

# Quote one argument for Start-Process, which joins its list without quoting.
function Format-CiqArg([string]$Value) {
    if ($Value -match '[\s;,=&()]') { return '"' + $Value + '"' }
    return $Value
}
