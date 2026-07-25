#!/usr/bin/env bash
# scripts/build.sh — compile the target project for one device.
# Usage: scripts/build.sh [device] [--release]
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../lib/common.sh"

# Parse args position-independently: first non-flag arg is the device.
DEVICE_ARG=""
RELEASE=false
for a in "$@"; do
    case "$a" in
        --release|-r) RELEASE=true ;;
        -*) die "unknown flag: $a" ;;
        *) if [[ -z "$DEVICE_ARG" ]]; then DEVICE_ARG="$a"; else die "unexpected extra arg: $a"; fi ;;
    esac
done
DEVICE="$(ciq_device "$DEVICE_ARG")"

ciq_load_sdk
ciq_require_key
[[ -f "$CIQKIT_JUNGLE" ]] || die "no jungle at $CIQKIT_JUNGLE (set CIQKIT_JUNGLE in ciqkit.conf)"
mkdir -p "$CIQKIT_BIN"
OUT="$(ciq_prg "$DEVICE")"

echo "Building $CIQKIT_APP for $DEVICE ($([[ $RELEASE == true ]] && echo release || echo debug), typecheck $CIQKIT_TYPECHECK)..."
# shellcheck disable=SC2046
if $RELEASE; then
    monkeyc -f "$CIQKIT_JUNGLE" -d "$DEVICE" -y "$CIQKIT_DEV_KEY" -o "$OUT" $(ciq_strict_flags) -r -O 2
else
    monkeyc -f "$CIQKIT_JUNGLE" -d "$DEVICE" -y "$CIQKIT_DEV_KEY" -o "$OUT" $(ciq_strict_flags)
fi
echo "Built $OUT"
