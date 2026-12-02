#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  qt-plugin-dir.sh — print the system's Qt 6 plugin directory
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if command -v python3 &>/dev/null && [ -f "$SCRIPT_DIR/distro-map.py" ]; then
    dir="$(python3 -I "$SCRIPT_DIR/distro-map.py" qt-plugin-dir --mode system 2>/dev/null || true)"
    if [ -n "$dir" ] && [ -d "$dir" ]; then
        echo "$dir"
        exit 0
    fi
fi

for tool in qtpaths6 qtpaths-qt6 /usr/lib/qt6/bin/qtpaths6 /usr/lib/qt6/bin/qtpaths \
            /usr/lib64/qt6/bin/qtpaths6 /usr/lib64/qt6/bin/qtpaths qmake6 qmake-qt6; do
    command -v "$tool" &>/dev/null || continue
    dir="$("$tool" -query QT_INSTALL_PLUGINS 2>/dev/null || true)"
    case "$dir" in
        */qt6/*|*/qt6|*/qt-6/*|*/qt-6) [ -d "$dir" ] && { echo "$dir"; exit 0; } ;;
    esac
done

for dir in /usr/lib64/qt6/plugins /usr/lib/qt6/plugins /usr/lib/*-linux-gnu*/qt6/plugins; do
    [ -d "$dir/plasma/applets" ] && { echo "$dir"; exit 0; }
done
exit 1
