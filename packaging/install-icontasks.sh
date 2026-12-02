#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  install-icontasks.sh — Icon Tasks (org.kde.windowsmodern.icontasks)
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"
prepare_module_sources

dir="$SRC_DIR/plasma/applets/org.kde.windowsmodern.icontasks"
[ -f "$dir/CMakeLists.txt" ] || { warn "Icon Tasks source not found — skipping."; exit 1; }

info "Installing Icon Tasks (C++)..."
if ! install_native_cpp_plugin icontasks org.kde.windowsmodern.icontasks plasma/applets; then
    err "Icon Tasks build failed — missing build dependencies or compiler."
    warn "The panel will use the stock Plasma task manager instead."
    exit 1
fi

rm -rf "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.icontasks" \
       "$HOME/.local/share/plasma/plasmoids/org.kde.plasma.icontasks" 2>/dev/null || true
rm -f "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" \
      "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" 2>/dev/null || true

if [ "$UID" -ne 0 ]; then
    layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    if [ -f "$layout_file" ]; then
        ! is_batch && stop_plasmashell
        sed -i \
            -e 's/^plugin=org\.kde\.plasma\.icontasks$/plugin=org.kde.windowsmodern.icontasks/' \
            -e '/\[Containments\]\[.*\]\[Applets\]/,/\[/s/^plugin=metadata$/plugin=org.kde.windowsmodern.icontasks/' \
            "$layout_file"
        ! is_batch && restart_plasmashell
    fi
fi
step "Icon Tasks installed (org.kde.windowsmodern.icontasks)"
