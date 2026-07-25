#!/usr/bin/env bash
# examples/battery-sweep.sh — screenshot the app at several battery levels.
#
# A concrete, deterministic automation: no AI needed. Produces one PNG per level
# so you can compare how the face renders battery state (e.g. the charging color).
#
# Usage (from your project dir, or set CIQKIT_PROJECT):
#   /path/to/garmin-connectiq-devkit/examples/battery-sweep.sh [levels...]
# Default levels: 100 50 20 8 (each screenshotted; 8 also shown charging).
set -euo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIMCTL="$KIT/scripts/simctl.sh"

levels=("$@"); [[ ${#levels[@]} -eq 0 ]] && levels=(100 50 20 8)
out="${CIQKIT_SHOT_DIR:-./bin/screenshots}/battery-sweep"
mkdir -p "$out"

for lvl in "${levels[@]}"; do
    echo "==> battery ${lvl}% (not charging)"
    "$SIMCTL" set --no-shot "battery=$lvl" "charging=off"
    "$SIMCTL" shot "$out/battery-$lvl.png"
done

echo "==> battery 8% (charging)"
"$SIMCTL" set --no-shot battery=8 charging=on
"$SIMCTL" shot "$out/battery-8-charging.png"

echo "Done. Compare: $out"
