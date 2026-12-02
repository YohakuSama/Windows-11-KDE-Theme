#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  install-contextmenu.sh — Windows 11 Desktop Context Menu (C++ ContainmentActions)
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"
prepare_module_sources

dir="$SRC_DIR/plasma/containmentactions/org.kde.windowsmodern.contextmenu"
[ -f "$dir/CMakeLists.txt" ] || { warn "Desktop Context Menu source not found — skipping."; exit 1; }

info "Installing Desktop Context Menu (C++)..."
if ! install_native_cpp_plugin contextmenu org.kde.windowsmodern.contextmenu plasma/containmentactions; then
    warn "Desktop Context Menu build skipped (missing KF6/Plasma dev headers) — keeping stock menu."
    exit 1
fi

if [ "$UID" -ne 0 ] && command -v kwriteconfig6 &>/dev/null; then
    layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    defaults_file="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop/contents/defaults"
    if ! is_batch; then
        stop_plasmashell
    fi
    python3 "$SRC_DIR/scripts/desktop-contextmenu.py" --layout "$layout_file" --defaults "$defaults_file" \
        || warn "Could not bind Desktop right-click to Windows 11 menu; select it in Desktop Folder Settings -> Mouse Actions."
    if ! is_batch; then
        restart_plasmashell
    fi
fi

step "Desktop Context Menu installed"
