#!/usr/bin/env bash
# scripts/setup.sh — bootstrap a Connect IQ / Monkey C dev environment on macOS.
#
# Automates everything that can be automated (Java, developer key, VS Code
# extension, env checks) and prints precise manual steps for the parts Garmin
# gates behind a login (the SDK Manager download + SDK/device installs).
#
# Safe to re-run: it only fills in what is missing.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CIQKIT_HOME="$(cd "$HERE/.." && pwd)"

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
todo() { printf '  \033[36m→\033[0m %s\n' "$*"; }

[[ "$(uname)" == "Darwin" ]] || { echo "This toolkit targets macOS."; exit 1; }

# --- 1. Homebrew + Java 17 --------------------------------------------------
say "Java 17 (required by monkeyc / monkeydo)"
if /usr/libexec/java_home -v 17 >/dev/null 2>&1 || \
   [[ -d /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home ]]; then
    ok "Java 17 present"
else
    if command -v brew >/dev/null 2>&1; then
        todo "Installing openjdk@17 via Homebrew..."
        brew install openjdk@17
        ok "Installed openjdk@17"
    else
        warn "Homebrew not found. Install it (https://brew.sh) then: brew install openjdk@17"
        warn "…or install any JDK 17 and ensure /usr/libexec/java_home -v 17 resolves."
    fi
fi

# --- 2. Connect IQ SDK Manager + SDK ---------------------------------------
say "Connect IQ SDK"
SDK_CFG="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg"
if [[ -f "$SDK_CFG" ]] && [[ -d "$(cat "$SDK_CFG")/bin" ]]; then
    ok "Active SDK: $(cat "$SDK_CFG")"
else
    warn "No active Connect IQ SDK found. This step needs a free Garmin account and cannot be fully scripted:"
    todo "1. Download the Connect IQ SDK Manager: https://developer.garmin.com/connect-iq/sdk/"
    todo "2. Unzip and run it, sign in with a Garmin account, accept the license."
    todo "3. Install the latest Connect IQ SDK and mark it Active."
    todo "4. In the SDK Manager 'Devices' tab, install the device(s) you target"
    todo "   (e.g. the Venu / Fenix / Forerunner model your project's manifest.xml lists)."
    todo "Then re-run this script."
fi

# --- 3. Developer key -------------------------------------------------------
say "Developer key"
KEY="${CIQKIT_DEV_KEY:-${GARMIN_DEV_KEY:-$HOME/.garmin/keys/developer_key.der}}"
PEM="${KEY%.der}.pem"
if [[ -f "$KEY" ]]; then
    ok "Key present: $KEY"
else
    todo "Generating a developer key at $KEY (kept outside any repo)..."
    mkdir -p "$(dirname "$KEY")"
    openssl genrsa -out "$PEM" 4096
    openssl pkcs8 -topk8 -inform PEM -outform DER -in "$PEM" -out "$KEY" -nocrypt
    chmod 600 "$PEM" "$KEY"
    ok "Generated $KEY  (back this up; Garmin uses it to identify your app's updates)"
fi

# --- 4. VS Code Monkey C extension -----------------------------------------
say "VS Code Monkey C extension (optional but recommended)"
if command -v code >/dev/null 2>&1; then
    if code --list-extensions 2>/dev/null | grep -qi '^garmin.monkey-c$'; then
        ok "garmin.monkey-c already installed"
    else
        todo "Installing garmin.monkey-c..."
        code --install-extension garmin.monkey-c && ok "Installed" || warn "Install failed; add it from the VS Code marketplace."
    fi
else
    warn "'code' CLI not found. In VS Code: Cmd+Shift+P → 'Shell Command: Install code command', then re-run,"
    warn "or install the 'Monkey C' extension by Garmin from the Marketplace manually."
fi

# --- 5. Summary -------------------------------------------------------------
say "Summary"
if [[ -f "$SDK_CFG" ]] && [[ -d "$(cat "$SDK_CFG")/bin" ]]; then
    ok "Ready. Try:  cd <your-project> && $CIQKIT_HOME/scripts/build.sh"
    ok "Then:        $CIQKIT_HOME/scripts/simctl.sh launch"
else
    warn "Finish the SDK Manager steps above, then re-run this script."
fi
