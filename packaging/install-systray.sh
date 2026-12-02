#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  install-systray.sh — System Tray (org.kde.windowsmodern.systemtray)
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"
prepare_module_sources

dir="$SRC_DIR/plasma/applets/org.kde.windowsmodern.systemtray"
[ -f "$dir/CMakeLists.txt" ] || { warn "System Tray source not found — skipping."; exit 1; }

info "Installing System Tray (C++)..."
if ! install_native_cpp_plugin systemtray org.kde.windowsmodern.systemtray plasma/applets; then
    err "System Tray build failed — missing build dependencies or compiler."
    warn "The panel will use the stock Plasma system tray instead."
    exit 1
fi

rm -rf "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.systemtray" 2>/dev/null || true

if [ "$UID" -ne 0 ]; then
    layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    if [ -f "$layout_file" ]; then
        ! is_batch && stop_plasmashell
        sed -i \
            -e 's/^plugin=org\.kde\.plasma\.systemtray$/plugin=org.kde.windowsmodern.systemtray/' \
            "$layout_file"
        ! is_batch && restart_plasmashell
    fi
fi
step "System Tray installed (org.kde.windowsmodern.systemtray)"
