#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  verify.sh — check Icon Tasks (org.kde.windowsmodern.icontasks)
#
#  Registers under our dedicated plugin ID org.kde.windowsmodern.icontasks
#  so KDE's stock /usr/share/plasma/plasmoids/org.kde.plasma.icontasks
#  package remains untouched. Exits 1 if any check fails.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

APP_ID="org.kde.windowsmodern.icontasks"
PLUGIN_DIR="$(bash "$(dirname "$0")/../../../scripts/qt-plugin-dir.sh" || echo /usr/lib64/qt6/plugins)"
SYS_SO="${PLUGIN_DIR}/plasma/applets/${APP_ID}.so"
USER_SO=""
for cand in "$HOME/.local/lib/qt6/plugins/plasma/applets/${APP_ID}.so" \
            "$HOME/.local/lib64/qt6/plugins/plasma/applets/${APP_ID}.so" \
            "$HOME/.local/lib/qt-6/plugins/plasma/applets/${APP_ID}.so"; do
    if [ -f "$cand" ]; then
        USER_SO="$cand"
        break
    fi
done
SO_PATH="$SYS_SO"
[ -f "$SO_PATH" ] || SO_PATH="${USER_SO:-$SYS_SO}"

KPACKAGE_PATH="/usr/share/plasma/plasmoids/${APP_ID}"
LOCAL_KPACKAGE="$HOME/.local/share/plasma/plasmoids/${APP_ID}"
LAYOUT_FILE="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

RED="\033[31m"; GREEN="\033[32m"; RESET="\033[0m"
FAILED=0
pass() { echo -e "  ${GREEN}✓${RESET} $1"; }
fail() { echo -e "  ${RED}✗${RESET} $1"; FAILED=1; }

echo ""
echo "Icon Tasks — health check"
echo "========================="
echo ""

if [ -f "$SO_PATH" ]; then
    pass ".so installed at $SO_PATH"
else
    fail ".so NOT FOUND at $SYS_SO (or ~/.local/lib/qt6/plugins) — install windows-11-kde-theme or run ./install.sh icontasks"
fi

if [ -f "$SYS_SO" ] && [ -n "$USER_SO" ]; then
    fail "User-local plugin shadows system package plugin: $USER_SO"
else
    pass "No conflicting system/user plugin shadow"
fi

if [ -d "$KPACKAGE_PATH" ] || [ -d "$LOCAL_KPACKAGE" ]; then
    fail "Compiled applet must not also exist as a KPackage directory ($KPACKAGE_PATH / $LOCAL_KPACKAGE)"
else
    pass "No conflicting KPackage directory for ${APP_ID}"
fi

if [ -d "/var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks" ]; then
    fail "Legacy stock KPackage diversion still present in /var/lib/windows-modern/backup/plasmoids/"
else
    pass "Official KDE org.kde.plasma.icontasks KPackage not diverted"
fi

if [ -f "$LAYOUT_FILE" ]; then
    if grep -q "plugin=${APP_ID}" "$LAYOUT_FILE" 2>/dev/null; then
        pass "Panel layout includes ${APP_ID}"
    else
        fail "${APP_ID} not in panel layout"
    fi
    if grep -q "plugin=metadata" "$LAYOUT_FILE" 2>/dev/null; then
        fail "Corrupted plugin=metadata entry in layout — will cause loading error"
    else
        pass "No corrupted plugin=metadata"
    fi
fi

if [ -f "$SO_PATH" ] && command -v nm &>/dev/null; then
    if nm -DC "$SO_PATH" 2>/dev/null | grep -q "FloatingToolTipArea"; then
        pass "Plugin is the Windows Modern fork"
    else
        fail "Plugin at $SO_PATH is not the Windows Modern fork"
    fi
fi

errors=$(journalctl --user -u plasma-plasmashell.service --since "1 minute ago" --no-pager 2>/dev/null \
    | grep -c "error.*${APP_ID}\|Cannot load.*${APP_ID}\|undefined symbol.*${APP_ID}" || true)
if [ "${errors:-0}" -eq 0 ]; then
    pass "No recent loading errors in plasmashell"
else
    fail "$errors recent loading errors in plasmashell"
fi

echo ""
if [ "$FAILED" -ne 0 ]; then
    echo "To fix issues: windows-11-kde-theme apply  (or ./install.sh icontasks)"
    exit 1
fi
echo "Icon Tasks OK."
