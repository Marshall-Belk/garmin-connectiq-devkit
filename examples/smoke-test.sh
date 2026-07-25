#!/usr/bin/env bash
# examples/smoke-test.sh — end-to-end sanity check for a project.
#
# Builds, runs unit tests, launches the simulator, and screenshots the app.
# Run it from your Monkey C project directory (or set CIQKIT_PROJECT):
#
#   /path/to/garmin-connectiq-devkit/examples/smoke-test.sh
#
# Exits non-zero if the build or tests fail.
set -euo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> build";  "$KIT/scripts/build.sh"
echo "==> test";   "$KIT/scripts/test.sh"
echo "==> launch"; "$KIT/scripts/simctl.sh" launch
echo "==> screenshot"
shot="$("$KIT/scripts/simctl.sh" shot)"
echo "Smoke test OK. Screenshot: $shot"
