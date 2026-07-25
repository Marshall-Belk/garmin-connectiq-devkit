#!/usr/bin/env bash
# scripts/build.sh — compile the target project for one device.
# Usage: scripts/build.sh [device] [--release]
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../lib/common.sh"

DEVICE="$(ciq_device "${1:-}")"
RELEASE=false
for a in "$@"; do [[ "$a" == "--release" || "$a" == "-r" ]] && RELEASE=true; done

ciq_load_sdk
ciq_require_key
[[ -f "$CIQKIT_JUNGLE" ]] || die "no jungle at $CIQKIT_JUNGLE (set CIQKIT_JUNGLE in ciqkit.conf)"
mkdir -p "$CIQKIT_BIN"
OUT="$(ciq_prg "$DEVICE")"

echo "Building $CIQKIT_APP for $DEVICE ($([[ $RELEASE == true ]] && echo release || echo debug))..."
if $RELEASE; then
    monkeyc -f "$CIQKIT_JUNGLE" -d "$DEVICE" -y "$CIQKIT_DEV_KEY" -o "$OUT" -w -l 3 -r -O 2
else
    monkeyc -f "$CIQKIT_JUNGLE" -d "$DEVICE" -y "$CIQKIT_DEV_KEY" -o "$OUT" -w -l 3
fi
echo "Built $OUT"
