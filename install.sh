#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  Windows 11 Theme for KDE Plasma — unified installer
#
#  Usage:  ./install.sh              Interactive menu (default = Everything)
#          ./install.sh all          Install everything (asks Light/Dark)
#          ./install.sh all --dark   ...non-interactive, Dark
#          ./install.sh all --light  ...non-interactive, Light
#          ./install.sh <component>  Install one component (applies immediately)
#          ./install.sh --help       Show usage
#
#  Components are installed by scripts/install-<name>.sh
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# NixOS uses a complete reversible test install, not the old preview.
if grep -Eq '^ID="?nixos"?$' /etc/os-release 2>/dev/null; then
    case "${1:-menu}" in
        --light|--dark|--with-konsole|--with-dolphin|--full|--clean) exec bash "$SCRIPT_DIR/install-nixos.sh" menu "$@" ;;
        *) exec bash "$SCRIPT_DIR/install-nixos.sh" "$@" ;;
    esac
fi
# shellcheck source=scripts/install-lib.sh
source "$SCRIPT_DIR/scripts/install-lib.sh"
# shellcheck source=scripts/install-components.sh
source "$SCRIPT_DIR/scripts/install-components.sh"
# shellcheck source=scripts/config-backup.sh
source "$SCRIPT_DIR/scripts/config-backup.sh"

# ── Install component by name (non-fatal on failure) ────────────────
# Components that failed, reported at the end instead of a plain "Done.".
FAILED_COMPONENTS=()
WM_TRANSLATIONS_INSTALLED=0

# One private download cache for this invocation and all child installers.
WM_PREBUILT_CACHE="$(mktemp -d)"
export WM_PREBUILT_CACHE
trap 'rm -rf -- "$WM_PREBUILT_CACHE"' EXIT

install_component() {
    local name="$1"
    local fn="wm_install_${name}"
    local script="$SCRIPT_DIR/scripts/install-${name}.sh"
    if declare -F "$fn" >/dev/null || [ -x "$script" ]; then
        # Install the applet-domain catalogs before any applet reloads.
        if [ "$name" != deps ] && [ "$WM_TRANSLATIONS_INSTALLED" -eq 0 ]; then
            if ! python3 -I "$SRC_DIR/scripts/install-translations.py"; then
                err "Windows 11 translations could not be installed."
                FAILED_COMPONENTS+=(translations)
                return 1
            fi
            WM_TRANSLATIONS_INSTALLED=1
        fi
        local ok=0
        if declare -F "$fn" >/dev/null; then
            ( set -e; "$fn" ) || ok=$?
        else
            bash "$script" || ok=$?
        fi
        if [ "$ok" -ne 0 ]; then
            FAILED_COMPONENTS+=("$name")
            err "Component '$name' failed — continuing with remaining components."
            err "If this is a C++ applet (systray/icontasks), install build deps and re-run:"
            err "  ./install.sh $name"
        fi
    else
        FAILED_COMPONENTS+=("$name")
        err "Unknown component: $name"
        return 1
    fi
}

# ── Install everything (menu 1 + CLI 'all') ─────────────────────────
# Phase A: atomic pieces (themes, icons, applets, sessionlock)
# Phase B: compose (layout template, look-and-feel files)
# Phase C: apply once (KWin tweaks, theme+layout reset, Kvantum engine, restart)
install_everything() {
    local variant="${1:-}"

    # Resolve variant: flag > interactive prompt > dark default
    if [ -z "$variant" ]; then
        variant="$(ask_theme_variant)"
    fi
    local theme; theme="$(lookfeel_id "$variant")"

    echo ""
    wm_begin_progress
    wm_progress 8 "$(wm_msg prep)"
    info "Installing everything (${variant})..."

    # Batch mode: children install files only — we apply once at the end.
    export WM_BATCH=1 WM_REQUIRE_FULL=1

    # ── Phase A: atomic pieces ──
    install_component deps
    if [ "${#FAILED_COMPONENTS[@]}" -ne 0 ]; then
        unset WM_BATCH WM_REQUIRE_FULL
        err "Required dependencies could not be installed; desktop settings have not been applied."
        wm_end_progress 0
        return 1
    fi
    wm_progress 22 "$(wm_msg themes)"
    info "[1/3] Installing themes, icons, and applets..."
    install_component themes
    install_component icons
    install_component showdesk
    install_component startmenu
    install_component systray
    install_component icontasks
    install_component contextmenu
    install_component digitalclock
    install_component taskbarbuttons   # Add Widgets only, not on the panel
    install_component sessionlock
    install_component alttab

    # ── Phase B: compose (layout references applets; lookfeel references everything) ──
    wm_progress 58 "$(wm_msg compose)"
    info "[2/3] Composing layout and global themes..."
    install_component layout
    install_component lookfeel

    unset WM_BATCH WM_REQUIRE_FULL

    # Never reset a working panel to a layout with missing components.
    if [ "${#FAILED_COMPONENTS[@]}" -ne 0 ]; then
        err "Not applying the new layout: failed components: ${FAILED_COMPONENTS[*]}"
        warn "Files already staged remain installed; restore saved settings with bash ./uninstall.sh --restore."
        restart_plasmashell || true
        wm_end_progress 0
        return 1
    fi

    # ── Phase C: apply once ──
    wm_progress 78 "$(wm_msg apply)"
    info "[3/3] Applying theme (${variant})..."
    post_kwin_borders
    post_kwin_effects
    post_kwin_per_monitor_alt_tab
    post_kwin_alt_tab_switcher
    apply_lookandfeel "$theme" reset
    apply_appearance_mode "$variant"
    # Let the layout script finish writing panels before restarting Plasma.
    sleep 1
    restart_plasmashell
    if [ "$UID" -ne 0 ]; then
        bash "$SRC_DIR/scripts/set-wallpaper.sh" || FAILED_COMPONENTS+=(wallpaper)
        bash "$SRC_DIR/scripts/theme/switch-mode.sh" --initialize-accent || FAILED_COMPONENTS+=(accent)
    fi

    # ── Phase D: behaviour (needs the new panel and a running shell) ──
    wm_progress 92 "$(wm_msg shortcuts)"
    info "Windows shortcuts, fonts, sounds, and apps..."
    install_component shortcuts
    install_component apps
    if [ "$UID" -ne 0 ]; then
        install_component fonts
        install_component sounds
        if [ -f "$SRC_DIR/scripts/windows-11-kde-theme" ]; then
            mkdir -p "$HOME/.local/bin" "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/scripts/theme" \
                     "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/recovery"
            install -Dm755 "$SRC_DIR/scripts/windows-11-kde-theme" "$HOME/.local/bin/windows-11-kde-theme"
            install -Dm755 "$SRC_DIR/scripts/windows-11-kde-theme" "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/recovery/restore-desktop.sh"
            python3 -I "$SRC_DIR/scripts/distro-map.py" version > "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/VERSION" 2>/dev/null || true
            for _helper in config-backup.sh distro-map.py qt-plugin-dir.sh set-wallpaper.sh check-native-icon-import.py check-native-wallpaper.py native-assets-map.json windows-shortcuts.py desktop-contextmenu.py app-appearance.py keyboard-labels.py; do
                [ -f "$SRC_DIR/scripts/$_helper" ] && cp -fL "$SRC_DIR/scripts/$_helper" "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/scripts/$_helper"
            done
            for _rhelper in config-backup.sh windows-shortcuts.py desktop-contextmenu.py app-appearance.py; do
                [ -f "$SRC_DIR/scripts/$_rhelper" ] && cp -fL "$SRC_DIR/scripts/$_rhelper" "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/recovery/$_rhelper"
            done
            cp -fL "$SRC_DIR/scripts/theme/"* "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/scripts/theme/" 2>/dev/null || true
        fi
    fi
    if [ "${#FAILED_COMPONENTS[@]}" -ne 0 ]; then
        err "Installation incomplete: ${FAILED_COMPONENTS[*]}"
        wm_end_progress 0
        return 1
    fi
    wm_end_progress 1

    echo ""
    info "Done! For the authentic Win11 look, enable floating:"
    echo -e "  ${BOLD}Right-click the panel → Show Panel Configuration →${RESET}"
    echo -e "  ${BOLD}Floating → Applets Only${RESET}"
    echo -e "  (Plasma's scripting API can't set this automatically.)"
    echo ""
    info "Press ${BOLD}Meta+L${RESET} to test the lock screen."
}

# ── Install all applets as a batch (menu 6) ─────────────────────────
install_all_applets() {
    export WM_BATCH=1
    info "Installing all applets..."
    install_component showdesk
    install_component startmenu
    install_component systray
    install_component icontasks
    install_component contextmenu
    install_component digitalclock
    install_component taskbarbuttons
    unset WM_BATCH
    restart_plasmashell
}

# ── Interactive menu (grouped + sequential) ───────────────────────
# User-space preview: no system plugin, package-manager, shell override,
# shortcut replacement, greeter or layout reset.
install_preview() {
    if [ "$UID" -eq 0 ]; then
        err "Run preview as your desktop user, without sudo."
        return 1
    fi
    local variant="${1:-}"
    [ -n "$variant" ] || variant="$(ask_theme_variant)"
    export WM_BATCH=1
    local name
    for name in themes icons showdesk startmenu digitalclock taskbarbuttons alttab lookfeel sounds fonts; do
        install_component "$name"
    done
    unset WM_BATCH
    if [ "${#FAILED_COMPONENTS[@]}" -ne 0 ]; then
        err "Preview staging failed: ${FAILED_COMPONENTS[*]}; global theme not applied."
        return 1
    fi
    # Deliberately omit --resetLayout; keep the user's existing panel.
    apply_lookandfeel "$(lookfeel_id "$variant")" "" native
    apply_appearance_mode "$variant"
    restart_plasmashell
    bash "$SRC_DIR/scripts/set-wallpaper.sh" || FAILED_COMPONENTS+=(wallpaper)
    info "Preview installed. Add Windows 11 Start, Search, Task View and Digital Clock through Add Widgets."
    warn "Existing tray and task manager remain in place; custom C++ plugins and login/lock overlay are outside preview."
}

menu() {
    echo ""
    echo -e "${BOLD}${BLUE}╔══════════════════════════════════════════════════╗${RESET}"
    echo -e "${BOLD}${BLUE}║  Windows 11 Theme for KDE Plasma — Installer     ║${RESET}"
    echo -e "${BOLD}${BLUE}╚══════════════════════════════════════════════════╝${RESET}"
    echo ""
    echo -e "  ${BOLD}Appearance${RESET}"
    echo -e "    ${BOLD}1${RESET})  Everything (themes + icons + applets + layout + shortcuts + apps)"
    echo -e "    ${BOLD}2${RESET})  Themes (Aurorae, colors, Kvantum, Plasma, wallpapers)"
    echo -e "    ${BOLD}3${RESET})  Icon pack"
    echo -e "    ${BOLD}4${RESET})  Global themes (look-and-feel)"
    echo -e "    ${BOLD}5${RESET})  Panel layout template"
    echo ""
    echo -e "  ${BOLD}Applets${RESET}"
    echo -e "    ${BOLD}6${RESET})  All applets"
    echo -e "    ${BOLD}7${RESET})  Show Desktop"
    echo -e "    ${BOLD}8${RESET})  Start Menu"
    echo -e "    ${BOLD}9${RESET})  System Tray (C++ — requires compiler)"
    echo -e "    ${BOLD}10${RESET}) Icon Tasks taskbar (C++ — requires compiler)"
    echo -e "    ${BOLD}11${RESET}) Digital Clock (QML)"
    echo -e "    ${BOLD}12${RESET}) Search and Task View buttons (optional: added from Add Widgets)"
    echo ""
    echo -e "  ${BOLD}Session${RESET}"
    echo -e "    ${BOLD}13${RESET}) Session lock screen (Meta+L)"
    echo -e "    ${BOLD}14${RESET}) Boot greeter / login screen (PLM — C++ build + system install)"
    echo -e "    ${BOLD}15${RESET}) Alt+Tab window switcher (Windows 11 style)"
    echo ""
    echo -e "  ${BOLD}Behaviour & setup${RESET}"
    echo -e "    ${BOLD}16${RESET}) Windows keyboard shortcuts (Win+Up/Down, Win+Tab, Win+R, Win+A...)"
    echo -e "    ${BOLD}17${RESET}) Apps: Haruna, KWrite, KDE System Monitor, Snipping Tool behaviour"
    echo -e "    ${BOLD}18${RESET}) Dependencies only (Kvantum, Python runtime, C++ build headers)"
    echo -e "    ${BOLD}19${RESET}) Fonts: Windows 11 26H2 Segoe UI & Cascadia Mono"
    echo -e "    ${BOLD}20${RESET}) Desktop right-click context menu (C++ — requires compiler)"
    echo ""
    echo -e "    ${BOLD}0${RESET})  Quit"
    echo ""
    read -r -p "  Choice [1]: " choice
    choice="${choice:-1}"
    echo ""

    case "$choice" in
        1)  install_everything ;;
        2)  install_component themes ;;
        3)  install_component icons ;;
        4)  install_component lookfeel ;;
        5)  install_component layout ;;
        6)  install_all_applets ;;
        7)  install_component showdesk ;;
        8)  install_component startmenu ;;
        9)  install_component systray ;;
        10) install_component icontasks ;;
        11) install_component digitalclock ;;
        12) install_component taskbarbuttons ;;
        13) install_component sessionlock ;;
        14) echo "Boot greeter install requires root for the system-wide step."
            echo "Building patched PLM first (user)..."
            install_component greeter
            echo ""
            echo "Now installing system-wide (needs sudo)..."
            sudo bash "$SCRIPT_DIR/scripts/install-greeter-live.sh" || err "System greeter install failed or was cancelled." ;;
        15) install_component alttab ;;
        16) install_component shortcuts ;;
        17) install_component apps ;;
        18) install_component deps ;;
        19) install_component fonts ;;
        20) install_component contextmenu ;;
        0)  echo "Nothing installed."; exit 0 ;;
        *)  err "Invalid choice."; exit 1 ;;
    esac
}

# ── Parse CLI args ───────────────────────────────────────────────
# Extract --light/--dark flags from anywhere in the args.
variant_from_flag=""
args=()
for arg in "$@"; do
    case "$arg" in
        --light) variant_from_flag="light" ;;
        --dark)  variant_from_flag="dark" ;;
        *)       args+=("$arg") ;;
    esac
done
set -- "${args[@]}"

# Generate native packages and component installers before changing any
# desktop configuration. Use this driver for components in a fresh checkout.
case "${1:-menu}" in
    --help|-h|deps) ;;
    *) prepare_module_sources ;;
esac

# Save the settings we may change before anything happens (issue #7):
# ./uninstall.sh --list-backups / --restore puts them back.
case "${1:-menu}" in
    --help|-h|deps) ;;
    *)
        if backup_id="$(snapshot_configs "install.sh ${*:-menu}")" && [ -n "$backup_id" ]; then
            info "Your current Plasma settings are saved as backup $backup_id (./uninstall.sh --list-backups)."
        fi
        ;;
esac

case "${1:-menu}" in
    --help|-h)
        echo "Usage: ./install.sh [component|all] [--light|--dark]"
        echo ""
        echo "  (no args)        Interactive menu (default = Everything)"
        echo "  all              Install everything (asks Light/Dark if interactive)"
        echo "  all --dark       Install everything non-interactively (Dark)"
        echo "  all --light      Install everything non-interactively (Light)"
        echo "  preview          User-space visual preview; preserve the existing panel"
        echo ""
        echo "  Components (install + apply immediately):"
        echo "    themes         Aurorae, colors, Kvantum, Plasma themes, cursors, wallpapers"
        echo "    wallpaper      Restore the imported original Windows 11 Bloom to all desktops"
        echo "    translations   Install the multilingual applet catalogs"
        echo "    icons          Windows 11 26H2 icon pack (Dark + Light)"
        echo "    lookfeel       Windows 11 global theme (unified Light / Dark)"
        echo "    layout         Panel layout template"
        echo "    showdesk       Show Desktop applet"
        echo "    startmenu      Start Menu applet"
        echo "    systray        System Tray (C++ — needs compiler)"
        echo "    icontasks      Icon Tasks taskbar (C++ — needs compiler)"
        echo "    contextmenu    Desktop right-click context menu (C++ — needs compiler)"
        echo "    digitalclock   Digital Clock (QML)"
        echo "    taskbarbuttons Search and Task View buttons (optional; add them from Add Widgets)"
        echo "    applets        All applets (the taskbar buttons are installed, not placed)"
        echo "    sessionlock    Session lock screen (Meta+L)"
        echo "    alttab         Windows 11-style Alt+Tab window switcher"
        echo "    shortcuts      Windows keyboard shortcuts (backs up and replaces some KDE keys)"
        echo "    apps           Haruna, KWrite, KDE System Monitor; video default; Snipping Tool behaviour"
        echo "    deps           Kvantum, Python runtime, and C++ plugin build dependencies"
        echo "    fonts          Windows 11 26H2 Segoe UI, Segoe UI Variable, Cascadia Mono, and Consolas"
        echo "    sounds         Windows 11 26H2 system sound theme (Dark & Light)"
        echo "    transparency   on|off|refresh — Windows' Transparency effects switch (off: solid windows and popups)"
        echo "    greeter        Boot greeter / login screen (PLM build, user test)"
        echo ""
        echo "  Note: 'all' includes the session lock screen, Alt+Tab switcher, shortcuts and apps. The boot greeter is"
        echo "  opt-in (it replaces the system login manager) — use 'greeter'."
        echo ""
        exit 0
        ;;
    menu|"")
        menu
        ;;
    preview)
        install_preview "$variant_from_flag"
        ;;
    applets)
        install_all_applets
        ;;
    all)
        install_everything "$variant_from_flag"
        ;;
    greeter)
        install_component greeter
        ;;
    transparency)
        bash "$SCRIPT_DIR/scripts/install-transparency.sh" "${2:-}" || FAILED_COMPONENTS+=("transparency")
        ;;
    wallpaper)
        bash "$SCRIPT_DIR/scripts/set-wallpaper.sh" "${2:-}" || FAILED_COMPONENTS+=(wallpaper)
        ;;
    translations)
        python3 -I "$SRC_DIR/scripts/install-translations.py" || FAILED_COMPONENTS+=(translations)
        ;;
    *)
        install_component "$1"
        ;;
esac

echo ""
if [ "${#FAILED_COMPONENTS[@]}" -gt 0 ]; then
    err "Done, but these components failed: ${FAILED_COMPONENTS[*]} (see the messages above)."
    exit 1
fi
info "Done."
