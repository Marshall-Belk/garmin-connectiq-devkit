#!/usr/bin/env bash
# install.sh — put the `ciqkit` command on your PATH.
#
# Symlinks ./ciqkit into a bin directory (default ~/.local/bin). Re-runnable.
# Override the location with CIQKIT_BINDIR=/usr/local/bin ./install.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINDIR="${CIQKIT_BINDIR:-$HOME/.local/bin}"

chmod +x "$ROOT/ciqkit" "$ROOT/scripts/"*.sh 2>/dev/null || true
mkdir -p "$BINDIR"
ln -sf "$ROOT/ciqkit" "$BINDIR/ciqkit"
echo "✓ linked $BINDIR/ciqkit -> $ROOT/ciqkit"

case ":$PATH:" in
  *":$BINDIR:"*)
    echo "✓ $BINDIR is on your PATH — try:  ciqkit help" ;;
  *)
    echo ""
    echo "Add $BINDIR to your PATH (e.g. for zsh):"
    echo "  echo 'export PATH=\"$BINDIR:\$PATH\"' >> ~/.zshrc && source ~/.zshrc"
    echo "then:  ciqkit help" ;;
esac

echo ""
echo "Next:  ciqkit setup   # bootstrap SDK / Java / key / extension"
