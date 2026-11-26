#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/antigravity-plugin/lot-map"
DEST="$HOME/.gemini/config/plugins/lot-map"

mkdir -p "$(dirname "$DEST")"
rm -rf "$DEST"
cp -R "$SRC" "$DEST"
chmod +x "$DEST/hooks/emit.py"

echo "Installed Antigravity Lot Map plugin to: $DEST"
echo "Antigravity will automatically load the plugin hooks on your next agent turn."
