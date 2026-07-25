#!/usr/bin/env bash
# scripts/simctl.sh — drive the Connect IQ simulator for scenario testing.
#
# FILE-FIRST design (see docs/SIMULATOR_CONTROL.md for the reverse-engineering):
#   * Device state (battery, charging, DND, notifications, color-shift, sleep,
#     units, time, alarms, ...) lives in ~/Library/Application Support/Garmin/
#     ConnectIQ/simulator.ini, which the simulator reads only at PROCESS STARTUP.
#     So each state change is: stop sim -> patch ini -> relaunch + repush app.
#     No UI automation.
#   * WEATHER and DISPLAY-MODE/AOD have no file and no scriptable command — they
#     are the only things that need UI automation (AppleScript), marked [UI].
#
# Project awareness comes from lib/common.sh (ciqkit.conf / manifest.xml).
#
# Usage: scripts/simctl.sh <command> [args]   (no args = help)

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$HERE/../lib/common.sh"

SIM_INI="$HOME/Library/Application Support/Garmin/ConnectIQ/simulator.ini"
SHOT_DIR="${CIQKIT_SHOT_DIR:-$CIQKIT_BIN/screenshots}"
SIM_PROC="simulator"

require_running() { sim_running || die "simulator not running — scripts/simctl.sh launch"; }
osa() { osascript "$@" >/dev/null; }

# ---------------------------------------------------------------------------
# lifecycle
# ---------------------------------------------------------------------------
_kill_sim() {
    if sim_running; then
        pkill -f "ConnectIQ.*simulator" 2>/dev/null || true
        for _ in {1..20}; do sim_running || break; sleep 0.5; done
        if sim_running; then die "could not stop the simulator"; fi
    fi
}

_push_app() {  # $1 = device
    local device; device="$(ciq_device "${1:-}")"
    ciq_load_sdk
    local prg; prg="$(ciq_prg "$device")"
    [[ -f "$prg" ]] || "$HERE/build.sh" "$device" >/dev/null
    monkeydo "$prg" "$device" -a "$(ciq_settings_json "$device"):$(ciq_settings_dest "$device")" >/dev/null 2>&1 &
    sleep 5
}

cmd_launch() { "$HERE/build.sh" "$(ciq_device "${1:-}")" >/dev/null; ciq_start_sim; _push_app "${1:-}"; echo "launched $(ciq_device "${1:-}")"; }
cmd_reload() { require_running; "$HERE/build.sh" "$(ciq_device "${1:-}")" >/dev/null; _push_app "${1:-}"; echo "reloaded app"; }

# ---------------------------------------------------------------------------
# simulator.ini — file-based state (no UI)
# ---------------------------------------------------------------------------
_ini_patch() {
    local key="$1" val="$2" tmp
    [[ -f "$SIM_INI" ]] || die "no simulator.ini yet — launch the sim once first"
    if grep -qE "^$key=" "$SIM_INI"; then
        tmp="$(mktemp)"; sed "s|^$key=.*|$key=$val|" "$SIM_INI" > "$tmp" && mv "$tmp" "$SIM_INI"
    else
        printf '%s=%s\n' "$key" "$val" >> "$SIM_INI"
    fi
}
_bool() { case "$1" in on|1|true|yes) echo 1;; off|0|false|no) echo 0;; *) die "expected on|off, got '$1'";; esac; }
_map_token() {
    local k="${1%%=*}" v="${1#*=}"
    [[ "$1" == "$k" ]] && die "expected key=value, got '$1'"
    case "$k" in
        battery)    echo "BatteryLevel=$v" ;;
        charging)   echo "BatteryCharging=$(_bool "$v")" ;;
        days)       echo "BatteryDaysRemaining=$v" ;;
        dnd)        echo "DoNotDisturb=$(_bool "$v")" ;;
        notify)     echo "NotificationCount=$v" ;;
        alarms)     echo "AlarmCount=$v" ;;
        sleep)      echo "SleepMode=$(_bool "$v")" ;;
        training)   echo "TrainingStatus=$v" ;;
        wifi)       echo "WifiState=$v" ;;
        ble)        echo "BleState=$v" ;;
        fontscale)  echo "fontScale=$v" ;;
        time)       case "$v" in 12) echo "TimeSetting=0";; 24) echo "TimeSetting=1";; *) die "time=12|24";; esac ;;
        units)      case "$v" in metric) echo "Units=0";; statute|imperial) echo "Units=1";; *) die "units=metric|statute";; esac ;;
        colorshift) case "$v" in none) echo "colorMode=0";; red) echo "colorMode=1";; green) echo "colorMode=2";; orange) echo "colorMode=3";; *) die "colorshift=none|red|green|orange";; esac ;;
        *) die "unknown state key '$k'" ;;
    esac
}

cmd_set() {  # [--device D] [--no-shot] key=val ...
    local device="" shot=1 tokens=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --device) device="$2"; shift 2 ;;
            --no-shot) shot=0; shift ;;
            *=*) tokens+=("$1"); shift ;;
            *) die "set: bad arg '$1'" ;;
        esac
    done
    [[ ${#tokens[@]} -gt 0 ]] || die "set: nothing to set (e.g. battery=15 charging=on)"
    local pairs=() t
    for t in "${tokens[@]}"; do pairs+=("$(_map_token "$t")"); done
    echo "set: ${tokens[*]}  ->  ${pairs[*]}"
    _kill_sim
    local p
    for p in "${pairs[@]}"; do _ini_patch "${p%%=*}" "${p#*=}"; done
    ciq_start_sim
    _push_app "$device"
    if [[ $shot -eq 1 ]]; then cmd_shot; fi
}

cmd_battery() {
    [[ $# -ge 1 ]] || die "usage: battery <pct> [on|off]"
    local a="battery=$1"; shift
    if [[ -n "${1:-}" ]]; then cmd_set "$a" "charging=$1"; else cmd_set "$a"; fi
}
cmd_dnd()        { cmd_set "dnd=${1:?usage: dnd on|off}"; }
cmd_sleepmode()  { cmd_set "sleep=${1:?usage: sleep on|off}"; }
cmd_notify()     { cmd_set "notify=${1:?usage: notify <count>}"; }
cmd_alarms()     { cmd_set "alarms=${1:?usage: alarms <count>}"; }
cmd_time()       { cmd_set "time=${1:?usage: time 12|24}"; }
cmd_units()      { cmd_set "units=${1:?usage: units metric|statute}"; }
cmd_colorshift() { cmd_set "colorshift=${1:?usage: colorshift none|red|green|orange}"; }

cmd_ini() {
    [[ -f "$SIM_INI" ]] || die "no simulator.ini yet"
    case "${1:-get}" in
        get) if [[ -n "${2:-}" ]]; then grep -E "^$2=" "$SIM_INI" || echo "(unset: $2)"; else cat "$SIM_INI"; fi ;;
        set) local k="${2:?}" v="${3?}"; _kill_sim; _ini_patch "$k" "$v"; echo "ini: $k=$v (relaunch to apply)" ;;
        *) die "ini: get|set" ;;
    esac
}

# ---------------------------------------------------------------------------
# UI automation — weather + display mode + screenshots
# ---------------------------------------------------------------------------
# Dismiss any stray "Save" panel (a failed capture can leave one open, which then
# blocks every later UI command).
_dismiss_save() {
    osascript >/dev/null 2>&1 <<OSA || true
tell application "System Events" to tell process "$SIM_PROC"
  set frontmost to true
  repeat 3 times
    if (exists window "Save") then
      key code 53
      delay 0.3
    end if
  end repeat
end tell
OSA
}

_shot_once() {  # $1 = absolute output path
    local out="$1"
    _dismiss_save        # start from a clean state — no leftover Save panel
    osa <<OSA
tell application "System Events" to tell process "$SIM_PROC"
  set frontmost to true
  click menu item "Save Screen Capture" of menu 1 of menu bar item "File" of menu bar 1
  delay 1.0
  tell window "Save"
    keystroke "g" using {command down, shift down}
    delay 0.5
    keystroke "$out"
    delay 0.3
    key code 36
    delay 0.5
    key code 36
    delay 0.6
  end tell
end tell
OSA
    sleep 0.5
    if [[ -f "$out" ]]; then return 0; fi
    _dismiss_save        # capture failed — don't leave the panel blocking the retry
    return 1
}

cmd_shot() {
    require_running
    mkdir -p "$SHOT_DIR"
    local out="${1:-$SHOT_DIR/shot-$(date +%Y%m%d-%H%M%S).png}"
    case "$out" in /*) : ;; *) out="$PWD/$out" ;; esac
    mkdir -p "$(dirname "$out")"    # the save panel silently hangs on a missing dir
    rm -f "$out"
    # The Save-dialog automation can rarely flake under rapid succession; retry once.
    local attempt
    for attempt in 1 2; do
        if _shot_once "$out"; then echo "$out"; return 0; fi
        sleep 1
    done
    die "screenshot not written after 2 attempts (grant Accessibility permission? modal open?): $out"
}

cmd_display() {  # [UI] high|aod|off
    require_running
    local leaf
    case "${1:?usage: display high|aod|off}" in
        high) leaf="High Power" ;;
        aod|always-on|alwayson) leaf="Always-On" ;;
        off) leaf="Off" ;;
        *) die "display: high|aod|off" ;;
    esac
    osa <<OSA
tell application "System Events" to tell process "$SIM_PROC"
  set frontmost to true
  click menu item "$leaf" of menu 1 of menu item "Display Mode" of menu 1 of menu bar item "Settings" of menu bar 1
end tell
OSA
    echo "[UI] display: $1"
}

cmd_weather() {  # [UI] [--avail on|off] [--cond NAME] [--temp C]
    require_running
    local avail="" cond="" temp=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --avail) avail="$2"; shift 2 ;;
            --cond)  cond="$2";  shift 2 ;;
            --temp)  temp="$2";  shift 2 ;;
            *) die "weather: unknown arg $1" ;;
        esac
    done
    local avail_line="" cond_line="" temp_line=""
    if [[ "$avail" == "on" ]]; then avail_line='if (value of checkbox "Weather Data Available" of dlg) is 0 then click checkbox "Weather Data Available" of dlg'
    elif [[ "$avail" == "off" ]]; then avail_line='if (value of checkbox "Weather Data Available" of dlg) is 1 then click checkbox "Weather Data Available" of dlg'; fi
    # Select the condition, then read the popup back and retry — the popup
    # occasionally doesn't register the first click.
    [[ -n "$cond" ]] && cond_line="try
        set tg to tab group 1 of dlg
        click radio button \"Current Weather\" of tg
        delay 0.3
        repeat 3 times
          tell pop up button 1 of tg
            click
            delay 0.5
            try
              click menu item \"$cond\" of menu 1
            end try
          end tell
          delay 0.4
          if (value of pop up button 1 of tg as string) is \"$cond\" then exit repeat
        end repeat
      end try"
    [[ -n "$temp" ]] && temp_line="try
        set value of text field 1 of (tab group 1 of dlg) to \"$temp\"
      end try"
    osa <<OSA
tell application "System Events" to tell process "$SIM_PROC"
  set frontmost to true
  click menu item "Set Weather" of menu 1 of menu bar item "Settings" of menu bar 1
  delay 1.2
  set dlg to window "Weather Editor"
  $avail_line
  $cond_line
  $temp_line
  click button "OK" of dlg
end tell
OSA
    echo "[UI] weather: avail=${avail:-unchanged} cond=${cond:-unchanged} temp=${temp:-unchanged}"
}

# ---------------------------------------------------------------------------
# scenarios (data-driven from scenarios/*.scenarios) + tests
# ---------------------------------------------------------------------------
# Emit candidate scenario files, one per line (space-safe for CIQKIT_HOME/PROJECT).
_scenario_files() {
    printf '%s\n' "$CIQKIT_HOME/scenarios/default.scenarios"
    # CIQKIT_SCENARIOS is a documented space-separated list of extra files.
    local extra
    for extra in ${CIQKIT_SCENARIOS:-}; do printf '%s\n' "$extra"; done
    printf '%s\n' "$CIQKIT_PROJECT/scenarios.local"
}
_scenario_line() {  # $1 = name -> echoes the definition (last match wins)
    local name="$1" f line def=""
    while IFS= read -r f; do
        [[ -f "$f" ]] || continue
        line="$(grep -E "^[[:space:]]*$name[[:space:]]*:" "$f" | tail -1 || true)"
        [[ -n "$line" ]] && def="${line#*:}"
    done < <(_scenario_files)
    echo "$def"
}
# Apply a scenario's state WITHOUT screenshotting. Returns non-zero on unknown name.
_apply_scenario() {
    local name="$1" def
    def="$(_scenario_line "$name")"
    [[ -n "$def" ]] || { warn_line "unknown scenario '$name'"; return 1; }
    if [[ "$def" == *"ui:"* ]]; then
        require_running
        local ui="${def#*ui:}"
        # shellcheck disable=SC2086
        case "$ui" in
            display*) cmd_display ${ui#display } ;;
            weather*) cmd_weather ${ui#weather } ;;
            *) die "bad ui: directive in scenario '$name'" ;;
        esac
    else
        # shellcheck disable=SC2086
        cmd_set --no-shot $def
    fi
}

cmd_scenario() {
    local name="${1:?usage: scenario <name>|list}"
    if [[ "$name" == "list" ]]; then
        local f
        while IFS= read -r f; do
            [[ -f "$f" ]] && grep -E "^[[:space:]]*[a-zA-Z0-9_-]+[[:space:]]*:" "$f" || true
        done < <(_scenario_files) | sed -E 's/:.*//; s/ //g' | sort -u | tr '\n' ' '
        echo
        return
    fi
    _apply_scenario "$name" || die "unknown scenario '$name' (scenario list)"
    if sim_running; then cmd_shot "$SHOT_DIR/scenario-$name.png"; fi
}

# gallery — run several scenarios back-to-back, screenshotting each into ONE
# timestamped folder + an index.md, so you can eyeball the differences. Fully
# deterministic; no AI needed. `gallery all` runs every known scenario.
cmd_gallery() {
    local names=()
    if [[ "${1:-all}" == "all" ]]; then
        # shellcheck disable=SC2207
        names=($(cmd_scenario list))
    else
        names=("$@")
    fi
    local dir="$SHOT_DIR/gallery-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$dir"
    local index="$dir/index.md"
    echo "# Simulator gallery — $CIQKIT_APP" > "$index"
    echo "" >> "$index"
    local n
    for n in "${names[@]}"; do
        echo "gallery: $n"
        _apply_scenario "$n" >/dev/null 2>&1 || { warn_line "scenario '$n' failed"; continue; }
        if sim_running; then
            cmd_shot "$dir/$n.png" >/dev/null || true
            printf '## %s\n\n![%s](%s.png)\n\n' "$n" "$n" "$n" >> "$index"
        fi
    done
    echo "gallery written: $dir"
    echo "$dir"
}
warn_line() { printf '  ! %s\n' "$*" >&2; }

cmd_test() { "$HERE/test.sh" "$(ciq_device "${1:-}")"; }

usage() {
    cat <<EOF
ciqkit simctl — control the Connect IQ simulator (file-first).
Project: $CIQKIT_APP   devices: ${CIQKIT_DEVICES:-<none — set CIQKIT_DEVICES>}

Lifecycle:
  launch [device] | reload [device]

File-based state (no UI; kill -> patch simulator.ini -> relaunch):
  set [--device D] [--no-shot] key=val ...
      battery=<pct> charging=on|off days=<n> dnd=on|off notify=<n> alarms=<n>
      sleep=on|off time=12|24 units=metric|statute colorshift=none|red|green|orange
      training=<n> wifi=<n> ble=<n>
  battery <pct> [on|off] | dnd on|off | sleep on|off | notify <n> | alarms <n>
  time 12|24 | units metric|statute | colorshift none|red|green|orange
  ini get [KEY] | set KEY VAL

UI automation (weather + display have no file — needs Accessibility):
  display high|aod|off        [UI]
  weather [--avail on|off] [--cond NAME] [--temp C]   [UI]
  shot [path]

Scenarios & tests:
  scenario <name> | list      (from scenarios/*.scenarios + project scenarios.local)
  gallery [name...|all]       Run scenarios back-to-back, screenshot each to one folder
  test [device]
  running

Examples:
  scripts/simctl.sh launch
  scripts/simctl.sh set battery=15 charging=on dnd=on notify=3
  scripts/simctl.sh scenario charging
EOF
}

main() {
    local cmd="${1:-help}"; shift || true
    case "$cmd" in
        launch) cmd_launch "$@" ;;   reload) cmd_reload "$@" ;;
        set) cmd_set "$@" ;;         battery) cmd_battery "$@" ;;
        dnd) cmd_dnd "$@" ;;         sleep) cmd_sleepmode "$@" ;;
        notify) cmd_notify "$@" ;;   alarms) cmd_alarms "$@" ;;
        time) cmd_time "$@" ;;       units) cmd_units "$@" ;;
        colorshift) cmd_colorshift "$@" ;;   ini) cmd_ini "$@" ;;
        display) cmd_display "$@" ;; weather) cmd_weather "$@" ;;
        shot) cmd_shot "$@" ;;       scenario) cmd_scenario "$@" ;;
        gallery) cmd_gallery "$@" ;;
        test) cmd_test "$@" ;;
        running) sim_running && echo running || { echo "not running"; exit 1; } ;;
        help|-h|--help) usage ;;
        *) usage; die "unknown command: $cmd" ;;
    esac
}
main "$@"
