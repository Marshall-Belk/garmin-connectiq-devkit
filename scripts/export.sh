#!/usr/bin/env bash
# scripts/export.sh — build the Connect IQ Store package (.iq) for all devices.
# Usage: scripts/export.sh [output.iq]
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../lib/common.sh"

ciq_load_sdk
ciq_require_key
mkdir -p "$CIQKIT_BIN"
OUT="${1:-$CIQKIT_BIN/$CIQKIT_APP.iq}"

# shellcheck disable=SC2046
monkeyc -e -f "$CIQKIT_JUNGLE" -y "$CIQKIT_DEV_KEY" -o "$OUT" $(ciq_strict_flags) -r -O 2
echo "Exported $OUT"
