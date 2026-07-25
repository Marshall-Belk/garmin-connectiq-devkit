#!/usr/bin/env bash
# examples/store-screenshots.sh — capture a curated set of marketing screenshots
# for a Connect IQ Store listing (or a README).
#
# Edit the `shots` list below to match how you want your app presented. Each entry
# is "<name> :: <simctl set/scenario args>". File-based state gives clean, repeatable
# frames; add weather/AOD frames with the [UI] commands if you want them.
#
# Usage (from your project dir, or set CIQKIT_PROJECT):
#   /path/to/garmin-connectiq-devkit/examples/store-screenshots.sh
set -euo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIMCTL="$KIT/scripts/simctl.sh"
out="${CIQKIT_SHOT_DIR:-./bin/screenshots}/store"
mkdir -p "$out"

# name :: state tokens (file-based)
shots=(
  "01-hero      :: battery=78 charging=off dnd=off notify=0 time=24"
  "02-charging  :: battery=41 charging=on"
  "03-notifs    :: notify=3 dnd=off"
  "04-night     :: dnd=on"
)

for entry in "${shots[@]}"; do
    name="${entry%% ::*}"; name="${name// /}"
    args="${entry#*:: }"
    echo "==> $name  ($args)"
    # shellcheck disable=SC2086
    "$SIMCTL" set --no-shot $args
    "$SIMCTL" shot "$out/$name.png"
done

# Example UI-only frames (uncomment; needs Accessibility permission):
# "$SIMCTL" display aod;  "$SIMCTL" shot "$out/05-aod.png";  "$SIMCTL" display high
# "$SIMCTL" weather --avail on --cond Rain --temp 9; "$SIMCTL" shot "$out/06-rain.png"

echo "Store screenshots in: $out"
