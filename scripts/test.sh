#!/usr/bin/env bash
# scripts/test.sh — build the (:test) binary and run unit tests in the simulator.
# Usage: scripts/test.sh [device] [test_name]
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../lib/common.sh"

DEVICE="$(ciq_device "${1:-}")"
TEST_NAME="${2:-}"
ciq_load_sdk
ciq_require_key
mkdir -p "$CIQKIT_BIN"
OUT="$CIQKIT_BIN/$CIQKIT_APP-test-$DEVICE.prg"

echo "Building test binary for $DEVICE (typecheck $CIQKIT_TYPECHECK)..."
# shellcheck disable=SC2046
monkeyc -f "$CIQKIT_JUNGLE" -d "$DEVICE" -y "$CIQKIT_DEV_KEY" -o "$OUT" -t $(ciq_strict_flags)

ciq_start_sim
echo "Running tests on $DEVICE..."
set +e
if [[ -n "$TEST_NAME" ]]; then
    OUT_TXT="$(monkeydo "$OUT" "$DEVICE" -t "$TEST_NAME" 2>&1)"
else
    OUT_TXT="$(monkeydo "$OUT" "$DEVICE" -t 2>&1)"
fi
STATUS=$?
set -e
printf '%s\n' "$OUT_TXT"

# SDK 9.2 monkeydo can exit 1 even on a passing suite; trust the summary line.
if [[ "$OUT_TXT" == *"PASSED (passed="* && "$OUT_TXT" == *"failed=0, errors=0)"* ]]; then
    exit 0
fi
exit "$STATUS"
