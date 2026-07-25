#!/usr/bin/env bash
# lib/common.sh — shared config, environment, and helpers for the toolkit.
# Source this from every script:  source "<toolkit>/lib/common.sh"
#
# It resolves, in order:
#   1. The TARGET PROJECT (the Monkey C app you are building/testing).
#   2. Project config from  $CIQKIT_PROJECT/ciqkit.conf  (see ciqkit.conf.example).
#   3. The Connect IQ SDK + a Java 17 runtime.
#   4. The developer key.
#
# Everything is overridable via environment variables, so the toolkit can live
# anywhere (sibling dir, submodule, PATH) and drive any project.

set -euo pipefail

# --- toolkit + project roots ------------------------------------------------
CIQKIT_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# The project is the current directory by default, or wherever CIQKIT_PROJECT points.
CIQKIT_PROJECT="${CIQKIT_PROJECT:-$PWD}"

# Load per-project config if present (plain shell: CIQKIT_APP=..., etc.)
if [[ -f "$CIQKIT_PROJECT/ciqkit.conf" ]]; then
    # shellcheck disable=SC1091
    source "$CIQKIT_PROJECT/ciqkit.conf"
fi

# --- project settings (with defaults) ---------------------------------------
CIQKIT_JUNGLE="${CIQKIT_JUNGLE:-$CIQKIT_PROJECT/monkey.jungle}"
CIQKIT_BIN="${CIQKIT_BIN:-$CIQKIT_PROJECT/bin}"
# App/PRG basename. Default: the target project's directory name, CamelCased-ish.
if [[ -z "${CIQKIT_APP:-}" ]]; then
    CIQKIT_APP="$(basename "$CIQKIT_PROJECT")"
fi

# Devices: explicit CIQKIT_DEVICES wins; else parse manifest.xml <iq:product id>.
if [[ -z "${CIQKIT_DEVICES:-}" && -f "$CIQKIT_PROJECT/manifest.xml" ]]; then
    CIQKIT_DEVICES="$(grep -oE 'iq:product id="[^"]+"' "$CIQKIT_PROJECT/manifest.xml" \
        | sed -E 's/.*id="([^"]+)".*/\1/' | tr '\n' ' ' | sed 's/ *$//')"
fi
CIQKIT_DEVICES="${CIQKIT_DEVICES:-}"
# Default single device = first in the list.
CIQKIT_DEVICE_DEFAULT="${CIQKIT_DEVICE_DEFAULT:-${CIQKIT_DEVICES%% *}}"

# Developer key: env override, else a shared per-user key outside any repo.
CIQKIT_DEV_KEY="${CIQKIT_DEV_KEY:-${GARMIN_DEV_KEY:-$HOME/.garmin/keys/developer_key.der}}"

# Publish-readiness defaults: strict type checking (level 3) + warnings, always.
# Garmin's type-check levels: 0/1 gradual, 2 informative, 3 strict (enforced).
# Keep these strict from day one so type/lint debt never accumulates.
CIQKIT_TYPECHECK="${CIQKIT_TYPECHECK:-3}"
CIQKIT_WARN="${CIQKIT_WARN:-on}"

ciq_strict_flags() {  # echo the monkeyc strictness flags (-l N [-w])
    local f="-l $CIQKIT_TYPECHECK"
    [[ "$CIQKIT_WARN" == "on" ]] && f="$f -w"
    echo "$f"
}

# --- helpers ----------------------------------------------------------------
die() { echo "ciqkit: $*" >&2; exit 1; }

ciq_load_sdk() {
    local cfg="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg"
    [[ -f "$cfg" ]] || die "no active Connect IQ SDK. Run: $CIQKIT_HOME/scripts/setup.sh"
    CONNECT_IQ_SDK="$(cat "$cfg")"
    [[ -d "$CONNECT_IQ_SDK/bin" ]] || die "SDK path invalid: $CONNECT_IQ_SDK"
    export CONNECT_IQ_SDK
    export PATH="$CONNECT_IQ_SDK/bin:$PATH"
    # Java 17 (monkeyc/monkeydo need a JRE).
    if [[ -d "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home" ]]; then
        export JAVA_HOME="/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
        export PATH="$JAVA_HOME/bin:$PATH"
    elif command -v /usr/libexec/java_home >/dev/null 2>&1; then
        JAVA_HOME="$(/usr/libexec/java_home -v 17 2>/dev/null || /usr/libexec/java_home 2>/dev/null || true)"
        if [[ -n "$JAVA_HOME" ]]; then export JAVA_HOME; export PATH="$JAVA_HOME/bin:$PATH"; fi
    fi
    return 0
}

ciq_require_key() {
    [[ -f "$CIQKIT_DEV_KEY" ]] || die "developer key not found: $CIQKIT_DEV_KEY (run setup.sh)"
}

ciq_prg()           { echo "$CIQKIT_BIN/$CIQKIT_APP-$1.prg"; }
ciq_settings_json() { echo "$CIQKIT_BIN/$CIQKIT_APP-$1-settings.json"; }
ciq_settings_dest() { echo "GARMIN/Settings/$(basename "$(ciq_prg "$1")" .prg | tr '[:lower:]' '[:upper:]')-settings.json"; }

ciq_device() {  # echo the device to use: arg, else project default
    local d="${1:-$CIQKIT_DEVICE_DEFAULT}"
    [[ -n "$d" ]] || die "no device (pass one or set CIQKIT_DEVICES in ciqkit.conf)"
    echo "$d"
}

sim_running() { pgrep -f "ConnectIQ.*simulator" >/dev/null 2>&1; }

ciq_start_sim() {  # launch the simulator app if not running
    ciq_load_sdk
    if sim_running; then return 0; fi
    connectiq >/dev/null 2>&1 &
    for _ in {1..30}; do sim_running && break; sleep 1; done
    sim_running || die "simulator did not start"
    sleep 3
}
