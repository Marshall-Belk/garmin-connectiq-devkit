# scripts/simctl.ps1 - drive the Connect IQ simulator for scenario testing.
#
# FILE-FIRST design (see docs/SIMULATOR_CONTROL.md for the reverse-engineering):
#   * Device state (battery, charging, DND, notifications, color-shift, sleep,
#     units, time, alarms, ...) lives in %APPDATA%\Garmin\ConnectIQ\simulator.ini,
#     which the simulator reads only at PROCESS STARTUP. So each state change is:
#     stop sim -> patch ini -> relaunch + repush app. No UI automation.
#   * WEATHER and DISPLAY-MODE/AOD have no file and no scriptable command - they and
#     screenshots are the only things that need UI automation (lib\simui.ps1), marked [UI].
#
# Project awareness comes from lib\common.ps1 (ciqkit.conf / manifest.xml).
#
# Usage: ciqkit sim <command> [args]   (no args = help)
. "$PSScriptRoot\..\lib\common.ps1"

if ($CIQKIT_WAIT -notin 'fixed', 'ready') { Die "CIQKIT_WAIT must be fixed or ready, not '$CIQKIT_WAIT'" }

$SimIni = Join-Path $CiqGarminDir 'simulator.ini'
$ShotDir = $CIQKIT_SHOT_DIR

function Assert-Running { if (-not (Test-CiqSimRunning)) { Die 'simulator not running - ciqkit sim launch' } }
function Write-WarnLine([string]$Text) { [Console]::Error.WriteLine("  ! $Text") }

# ---------------------------------------------------------------------------
# lifecycle
# ---------------------------------------------------------------------------
function Invoke-Build([string]$Device) {
    & "$PSScriptRoot\build.ps1" $Device
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

function Push-App([string]$Device) {
    $Device = Get-CiqDevice $Device
    Import-CiqSdk
    $prg = Get-CiqPrg $Device
    if (-not (Test-Path -LiteralPath $prg)) { Invoke-Build $Device }
    $runArgs = @((Format-CiqArg $prg), $Device)
    # Only apps with resources\settings produce this file. monkeydo.bat wants source and
    # destination as two arguments and joins them with ';' itself.
    $settings = Join-Path $CIQKIT_BIN "$CIQKIT_APP-$Device-settings.json"
    if (Test-Path -LiteralPath $settings) {
        $name = [IO.Path]::GetFileNameWithoutExtension($prg).ToUpperInvariant()
        $runArgs += '/a', (Format-CiqArg $settings), "GARMIN/Settings/$name-settings.json"
    }
    $ready = $CIQKIT_WAIT -eq 'ready'
    if ($ready) {
        . "$PSScriptRoot\..\lib\simui.ps1"
        $empty = Stop-SimApp
        $before = Get-SimAppTime
    }
    # monkeydo stays alive to stream the app's log, so run it hidden in the background.
    Start-Process -FilePath (Join-Path $CiqSdkBin 'monkeydo.bat') -ArgumentList $runArgs -WindowStyle Hidden
    if ($ready) { Wait-SimApp $before $empty } else { Start-Sleep -Seconds 5 }
}

function Invoke-Launch([string]$Device) {
    $Device = Get-CiqDevice $Device
    Invoke-Build $Device
    Start-CiqSim
    Push-App $Device
    Write-Host "launched $Device"
}
function Invoke-Reload([string[]]$Rest) {  # [device] [--no-build]
    Assert-Running
    $build = $Rest -notcontains '--no-build'
    $Device = Get-CiqDevice "$(@($Rest | Where-Object { $_ -ne '--no-build' })[0])"
    if ($build) { Invoke-Build $Device }
    elseif (-not (Test-Path -LiteralPath (Get-CiqPrg $Device))) { Die "no build of $Device to reload: $(Get-CiqPrg $Device)" }
    Push-App $Device
    Write-Host 'reloaded app'
}

# ---------------------------------------------------------------------------
# simulator.ini - file-based state (no UI)
# ---------------------------------------------------------------------------
function Set-IniValues($Pairs) {  # ordered dictionary; call only while the sim is stopped
    if (-not (Test-Path -LiteralPath $SimIni)) { Die 'no simulator.ini yet - launch the sim once first' }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.AddRange([string[]][IO.File]::ReadAllLines($SimIni))
    foreach ($key in $Pairs.Keys) {
        $entry = "$key=$($Pairs[$key])"
        $index = $lines.FindIndex([Predicate[string]] { param($l) $l.StartsWith("$key=") })
        if ($index -ge 0) { $lines[$index] = $entry } else { $lines.Add($entry) }
    }
    # No byte-order mark: the simulator would read it as part of the first key.
    [IO.File]::WriteAllLines($SimIni, $lines, (New-Object Text.UTF8Encoding $false))
}

function ConvertTo-Bit([string]$Value) {
    if ($Value -in 'on', '1', 'true', 'yes') { return '1' }
    if ($Value -in 'off', '0', 'false', 'no') { return '0' }
    Die "expected on|off, got '$Value'"
}
function ConvertTo-Choice([string]$Name, [string]$Value, $Choices) {
    if (-not $Choices.Contains($Value)) { Die "$Name=$($Choices.Keys -join '|')" }
    return $Choices[$Value]
}
function ConvertTo-Number([string]$Name, [string]$Value) {
    if ($Value -notmatch '^-?\d+(\.\d+)?$') { Die "$Name expects a number, got '$Value'" }
    return $Value
}
function ConvertTo-IniEntry([string]$Token) {  # 'battery=15' -> 'BatteryLevel', '15'
    if ($Token -notmatch '^([a-z]+)=(.+)$') { Die "expected key=value, got '$Token'" }
    $k = $Matches[1]; $v = $Matches[2]
    switch ($k) {
        'battery'    { return 'BatteryLevel', (ConvertTo-Number $k $v) }
        'charging'   { return 'BatteryCharging', (ConvertTo-Bit $v) }
        'days'       { return 'BatteryDaysRemaining', (ConvertTo-Number $k $v) }
        'dnd'        { return 'DoNotDisturb', (ConvertTo-Bit $v) }
        'notify'     { return 'NotificationCount', (ConvertTo-Number $k $v) }
        'alarms'     { return 'AlarmCount', (ConvertTo-Number $k $v) }
        'sleep'      { return 'SleepMode', (ConvertTo-Bit $v) }
        'training'   { return 'TrainingStatus', (ConvertTo-Number $k $v) }
        'wifi'       { return 'WifiState', (ConvertTo-Number $k $v) }
        'ble'        { return 'BleState', (ConvertTo-Number $k $v) }
        'fontscale'  { return 'fontScale', (ConvertTo-Number $k $v) }
        'time'       { return 'TimeSetting', (ConvertTo-Choice $k $v ([ordered]@{ '12' = '0'; '24' = '1' })) }
        'units'      { return 'Units', (ConvertTo-Choice $k $v ([ordered]@{ metric = '0'; statute = '1'; imperial = '1' })) }
        'colorshift' { return 'colorMode', (ConvertTo-Choice $k $v ([ordered]@{ none = '0'; red = '1'; green = '2'; orange = '3' })) }
    }
    Die "unknown state key '$k'"
}

function Invoke-Set([string[]]$Tokens) {  # [--device D] [--no-shot] [--no-app] key=val ...
    $device = ''; $shot = $true; $app = $true; $pairs = [ordered]@{}; $given = @()
    for ($i = 0; $i -lt $Tokens.Count; $i++) {
        $t = $Tokens[$i]
        if ($t -eq '--device') { $i++; $device = $Tokens[$i] }
        elseif ($t -eq '--no-shot') { $shot = $false }
        elseif ($t -eq '--no-app') { $app = $false; $shot = $false }
        elseif ($t.Contains('=')) { $key, $value = ConvertTo-IniEntry $t; $pairs[$key] = $value; $given += $t }
        else { Die "set: bad arg '$t'" }
    }
    if ($pairs.Count -eq 0) { Die 'set: nothing to set (e.g. battery=15 charging=on)' }
    $device = Get-CiqDevice $device
    Write-Host "set: $given  ->  $(($pairs.Keys | ForEach-Object { "$_=$($pairs[$_])" }) -join ' ')"
    # Build first, so a compile error doesn't leave the simulator closed.
    if (-not (Test-Path -LiteralPath (Get-CiqPrg $device))) { Invoke-Build $device }
    Stop-CiqSim
    Set-IniValues $pairs
    Start-CiqSim
    if ($app) { Push-App $device }
    if ($shot) { Invoke-Shot }
}

function Invoke-Ini([string[]]$Rest) {
    if (-not (Test-Path -LiteralPath $SimIni)) { Die 'no simulator.ini yet' }
    $action = if ($Rest.Count -gt 0) { $Rest[0] } else { 'get' }
    if ($action -eq 'get') {
        $lines = [IO.File]::ReadAllLines($SimIni)
        if ($Rest.Count -lt 2) { $lines | Write-Output; return }
        $hit = @($lines | Where-Object { $_.StartsWith("$($Rest[1])=") })
        if ($hit.Count) { $hit | Write-Output } else { Write-Output "(unset: $($Rest[1]))" }
    } elseif ($action -eq 'set' -and $Rest.Count -eq 3) {
        Stop-CiqSim
        Set-IniValues ([ordered]@{ $Rest[1] = $Rest[2] })
        Write-Host "ini: $($Rest[1])=$($Rest[2]) (relaunch to apply)"
    } else { Die 'ini: get [KEY] | set KEY VAL' }
}

# ---------------------------------------------------------------------------
# UI automation - weather + display mode + screenshots
# ---------------------------------------------------------------------------
function Invoke-Shot([string]$Path) {
    Assert-Running
    . "$PSScriptRoot\..\lib\simui.ps1"
    $out = if ($Path) { Get-CiqFullPath $Path } else { Join-Path $ShotDir "shot-$(Get-Date -Format 'yyyyMMdd-HHmmss').png" }
    New-Item -ItemType Directory -Force -Path (Split-Path $out -Parent) | Out-Null
    # Remove an old file first, or the dialog would stop to ask about overwriting it.
    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out }
    foreach ($attempt in 1, 2) {
        if (Save-SimScreen $out) { Write-Output $out; return }
        Start-Sleep -Seconds 1
    }
    Die "screenshot not written after 2 attempts (is another simulator dialog open?): $out"
}

function Invoke-Display([string]$Mode) {  # [UI] high|aod|off
    Assert-Running
    . "$PSScriptRoot\..\lib\simui.ps1"
    $leaf = switch ($Mode) {
        'high'      { 'High Power' }
        'aod'       { 'Always-On' }
        'always-on' { 'Always-On' }
        'alwayson'  { 'Always-On' }
        'off'       { 'Off' }
        default     { Die 'display: high|aod|off' }
    }
    Invoke-SimMenu 'Settings', 'Display Mode', $leaf
    Start-Sleep -Seconds 1
    Write-Host "[UI] display: $Mode"
}

function Invoke-Weather([string[]]$Rest) {  # [UI] [--device D] [--avail on|off] [--cond NAME] [--temp C]
    Assert-Running
    . "$PSScriptRoot\..\lib\simui.ps1"
    $avail = ''; $cond = ''; $temp = ''; $device = ''
    for ($i = 0; $i -lt $Rest.Count; $i += 2) {
        if ($i + 1 -ge $Rest.Count) { Die "weather: $($Rest[$i]) needs a value" }
        switch ($Rest[$i]) {
            '--avail' { $avail = $Rest[$i + 1]; $null = ConvertTo-Bit $avail }
            '--device' { $device = $Rest[$i + 1] }
            '--cond'  { $cond = $Rest[$i + 1] }
            '--temp'  { $temp = ConvertTo-Number 'temp' $Rest[$i + 1] }
            default   { Die "weather: unknown arg $($Rest[$i])" }
        }
    }
    if (-not ($avail -or $cond -or $temp)) { Die 'usage: weather [--avail on|off] [--cond NAME] [--temp C]' }
    if ($avail) { $avail = if ((ConvertTo-Bit $avail) -eq '1') { 'on' } else { 'off' } }
    Set-SimWeather $avail $cond $temp
    # Apps often cache weather, so a running one may keep drawing the old conditions.
    # Weather survives an app restart (display mode doesn't: set that afterwards).
    if (-not $device -and (Test-Path -LiteralPath $SimIni)) {
        foreach ($line in [IO.File]::ReadAllLines($SimIni)) { if ($line -match '^LastUsedDevice=(.+)$') { $device = $Matches[1].Trim() } }
    }
    if ($device -and (Test-Path -LiteralPath (Get-CiqPrg $device))) { Push-App $device }
    else { Write-WarnLine 'app not restarted (no build for the open device), so it may still show the old weather' }
    $show = { param($v) if ($v) { $v } else { 'unchanged' } }
    Write-Host "[UI] weather: avail=$(& $show $avail) cond=$(& $show $cond) temp=$(& $show $temp)"
}

# ---------------------------------------------------------------------------
# scenarios (data-driven from scenarios/*.scenarios) + tests
# ---------------------------------------------------------------------------
# name -> definition. Later files override earlier ones: toolkit defaults, then
# CIQKIT_SCENARIOS extras (separate several with ';'), then the project's scenarios.local.
function Get-Scenarios {
    $files = @(Join-Path $CIQKIT_HOME 'scenarios\default.scenarios')
    $files += @((Get-CiqSetting 'CIQKIT_SCENARIOS') -split ';' | Where-Object { $_.Trim() } | ForEach-Object { Get-CiqFullPath $_.Trim() })
    $files += Join-Path $CIQKIT_PROJECT 'scenarios.local'
    $all = @{}
    foreach ($f in $files) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        foreach ($line in Get-Content -LiteralPath $f) {
            if ($line -match '^\s*([A-Za-z0-9_-]+)\s*:\s*(.+?)\s*$') { $all[$Matches[1]] = $Matches[2] }
        }
    }
    return $all
}
# Split on spaces, keeping "quoted words" together (for --cond "Partly Cloudy").
function Split-Tokens([string]$Text) {
    return @([regex]::Matches($Text, '"([^"]*)"|(\S+)') | ForEach-Object { if ($_.Groups[1].Success) { $_.Groups[1].Value } else { $_.Groups[2].Value } })
}

# Apply a scenario's state WITHOUT screenshotting.
function Set-Scenario([string]$Name) {
    $def = (Get-Scenarios)[$Name]
    if (-not $def) { Die "unknown scenario '$Name' (ciqkit sim scenario list)" }
    if ($def.StartsWith('ui:')) {
        Assert-Running
        $tokens = @(Split-Tokens $def.Substring(3))
        $rest = @($tokens | Select-Object -Skip 1)
        switch ($tokens[0]) {
            'display' { Invoke-Display $rest[0] }
            'weather' { Invoke-Weather $rest }
            default   { Die "bad ui: directive in scenario '$Name'" }
        }
    } else {
        Invoke-Set (@('--no-shot') + @(Split-Tokens $def))
    }
}

function Invoke-Scenario([string]$Name) {
    if (-not $Name) { Die 'usage: scenario <name>|list' }
    if ($Name -eq 'list') { Write-Output (((Get-Scenarios).Keys | Sort-Object) -join ' '); return }
    Set-Scenario $Name
    Invoke-Shot (Join-Path $ShotDir "scenario-$Name.png")
}

# gallery - run several scenarios back-to-back, screenshotting each into ONE
# timestamped folder + an index.md, so you can eyeball the differences. Fully
# deterministic; no AI needed. `gallery all` runs every known scenario.
function Invoke-Gallery([string[]]$Names) {
    if ($Names.Count -eq 0 -or $Names[0] -eq 'all') { $Names = @((Get-Scenarios).Keys | Sort-Object) }
    $dir = Join-Path $ShotDir "gallery-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $index = @("# Simulator gallery - $CIQKIT_APP", '')
    $failed = 0
    foreach ($n in $Names) {
        Write-Host "gallery: $n"
        # A child process per scenario, so one failure doesn't end the whole gallery.
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $log = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath _frame $n (Join-Path $dir "$n.png") 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = $previous
        if ($code -ne 0) { $failed++; Write-WarnLine "scenario '$n' failed: $(@($log)[-1])"; continue }
        $index += "## $n", '', "![$n]($n.png)", ''
    }
    [IO.File]::WriteAllLines((Join-Path $dir 'index.md'), [string[]]$index)
    Write-Host "gallery written: $dir"
    Write-Output $dir
    if ($failed) { exit 1 }
}

function Show-Usage {
    $devices = if ($CIQKIT_DEVICES.Count) { "$CIQKIT_DEVICES" } else { '<none - set CIQKIT_DEVICES>' }
    Write-Host @"
ciqkit sim - control the Connect IQ simulator (file-first).
Project: $CIQKIT_APP   devices: $devices

Lifecycle:
  launch [device] | reload [device] [--no-build] | stop | running
      --no-build  load the build that is there, without compiling again

File-based state (no UI; stop -> patch simulator.ini -> relaunch):
  set [--device D] [--no-shot] [--no-app] key=val ...
      --no-app  don't load the app, because the next command does (weather, reload)
      battery=<pct> charging=on|off days=<n> dnd=on|off notify=<n> alarms=<n>
      sleep=on|off time=12|24 units=metric|statute colorshift=none|red|green|orange
      training=<n> wifi=<n> ble=<n> fontscale=<x>
  battery <pct> [on|off] | dnd on|off | sleep on|off | notify <n> | alarms <n>
  time 12|24 | units metric|statute | colorshift none|red|green|orange
  ini get [KEY] | ini set KEY VAL

UI automation (these have no file; uses window messages, no focus needed):
  display high|aod|off        [UI]
  weather [--device D] [--avail on|off] [--cond NAME] [--temp C]
                              [UI] restarts the app; run before display
  shot [path]                 [UI] default folder: $ShotDir

Scenarios & tests:
  scenario <name> | list      (from scenarios/*.scenarios + project scenarios.local)
  gallery [name...|all]       Run scenarios back-to-back, screenshot each to one folder
  test [device]

Examples:
  ciqkit sim launch
  ciqkit sim set battery=15 charging=on dnd=on notify=3
  ciqkit sim scenario charging
"@
}

$cmd = if ($args.Count -gt 0) { "$($args[0])" } else { 'help' }
[string[]]$rest = @($args | Select-Object -Skip 1 | ForEach-Object { "$_" })
$first = if ($rest.Count -gt 0) { $rest[0] } else { '' }

switch ($cmd) {
    'launch'   { Invoke-Launch $first }
    'reload'   { Invoke-Reload $rest }
    'stop'     { Stop-CiqSim }
    'running'  { if (Test-CiqSimRunning) { Write-Output 'running' } else { Write-Output 'not running'; exit 1 } }
    'set'      { Invoke-Set $rest }
    'battery'  {
        if (-not $first) { Die 'usage: battery <pct> [on|off]' }
        $tokens = @("battery=$first")
        if ($rest.Count -gt 1) { $tokens += "charging=$($rest[1])" }
        Invoke-Set $tokens
    }
    { $_ -in 'dnd', 'sleep', 'notify', 'alarms', 'time', 'units', 'colorshift' } {
        if (-not $first) { Die "usage: $cmd <value>  (ciqkit sim help)" }
        Invoke-Set @("$cmd=$first")
    }
    'ini'      { Invoke-Ini $rest }
    'display'  { Invoke-Display $first }
    'weather'  { Invoke-Weather $rest }
    'shot'     { Invoke-Shot $first }
    'scenario' { Invoke-Scenario $first }
    'gallery'  { Invoke-Gallery $rest }
    '_frame'   { Set-Scenario $rest[0]; Invoke-Shot $rest[1] }   # internal: one gallery image
    'test'     { & "$PSScriptRoot\test.ps1" @rest; exit $LASTEXITCODE }
    { $_ -in 'help', '-h', '--help' } { Show-Usage }
    default    { Show-Usage; Die "unknown command: $cmd" }
}
exit 0
