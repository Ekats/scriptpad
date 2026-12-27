#!/usr/bin/env bash
set -e

# Packs package/ into scriptpad-<version>.plasmoid (a zip with metadata.json at
# its root), the format the KDE Store and "Get New Widgets" install.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$SCRIPT_DIR/package"
VERSION=$(sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' "$PACKAGE_DIR/metadata.json")
if [ -z "$VERSION" ]; then
    echo "error: no Version in $PACKAGE_DIR/metadata.json" >&2
    exit 1
fi
OUT="$SCRIPT_DIR/scriptpad-$VERSION.plasmoid"

rm -f "$OUT"
cd "$PACKAGE_DIR"
zip -qr "$OUT" metadata.json contents

echo "==> Built $OUT"
