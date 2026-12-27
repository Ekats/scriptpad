#!/usr/bin/env bash
set -e

PLASMOID_ID="com.github.ekats.scriptpad"

if [ "$EUID" -eq 0 ]; then
    echo "error: run ./uninstall.sh as your normal user, not with sudo" >&2
    exit 1
fi

echo "==> Removing plasmoid..."
kpackagetool6 -t Plasma/Applet -r "$PLASMOID_ID"

echo "==> Done. Remove any Scriptpad widgets left on your panel."
