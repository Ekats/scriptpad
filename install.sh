#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$SCRIPT_DIR/package"
PLASMOID_ID="com.github.ekats.scriptbar"

echo "==> Installing plasmoid..."
if [ -d "$HOME/.local/share/plasma/plasmoids/$PLASMOID_ID" ]; then
    kpackagetool6 -t Plasma/Applet -u "$PACKAGE_DIR"
else
    kpackagetool6 -t Plasma/Applet -i "$PACKAGE_DIR"
fi

echo "==> Restarting plasmashell..."
PSPID=$(pgrep -x plasmashell || true)
kquitapp6 plasmashell 2>/dev/null || true
sleep 3
if [ -n "$PSPID" ]; then
    # Both exit non-zero once plasmashell is already gone, which is the normal
    # case after kquitapp6 — without `|| true` set -e would abort the script
    # before the restart below.
    pkill -KILL -P "$PSPID" 2>/dev/null || true
    kill -9 "$PSPID" 2>/dev/null || true
fi
sleep 0.5
systemctl --user start plasma-plasmashell.service

echo "==> Done. Add 'Scriptbar' from the widget picker."
