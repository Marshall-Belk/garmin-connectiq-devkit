#!/usr/bin/env bash
# scripts/check.sh — publish-readiness preflight for a Connect IQ project.
#
# Runs the gate Garmin effectively requires before a Store submission, and fails
# on the first problem so issues are caught from day one instead of at submit time:
#
#   1. Strict RELEASE build for EVERY target device (type-check level 3 + warnings).
#   2. Unit tests (must report failed=0, errors=0).
#   3. Store package export (.iq) for all devices.
#
# Usage:  scripts/check.sh            # from a project dir (or set CIQKIT_PROJECT)
# Env:    CIQKIT_TYPECHECK=3 (default, strict)  CIQKIT_WARN=on (default)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../lib/common.sh"

pass() { printf '  \033[32m✓\033[0m %s\n' "$*"; }
head() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

[[ -n "${CIQKIT_DEVICES:-}" ]] || die "no devices — set CIQKIT_DEVICES or add products to manifest.xml"

head "Publish-readiness check for $CIQKIT_APP"
echo "  devices: $CIQKIT_DEVICES"
echo "  type-check level: $CIQKIT_TYPECHECK   warnings: $CIQKIT_WARN"

head "1/3 Strict release build (all devices)"
for d in $CIQKIT_DEVICES; do
    "$HERE/build.sh" "$d" --release >/dev/null
    pass "release build OK: $d"
done

head "2/3 Unit tests"
"$HERE/test.sh" "$CIQKIT_DEVICE_DEFAULT" >/tmp/ciqkit-test.out 2>&1 || { cat /tmp/ciqkit-test.out; die "unit tests failed"; }
grep -E "PASSED \(passed=" /tmp/ciqkit-test.out || true
pass "tests passed"

head "3/3 Store package export"
"$HERE/export.sh" >/dev/null
pass "exported $CIQKIT_BIN/$CIQKIT_APP.iq"

head "READY"
cat <<EOF
  Build (strict L$CIQKIT_TYPECHECK), tests, and export all passed.
  Still your responsibility before submitting (see docs/PUBLISHING.md):
    - Minimal permissions in manifest.xml
    - Store assets (icon, screenshots, description)
    - On-device soak test on real hardware
EOF
