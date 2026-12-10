#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  uninstall.sh — remove Windows 11 Theme for KDE Plasma components
#
#  Usage:  ./uninstall.sh all          Remove everything
#          ./uninstall.sh <component>  Remove one component
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if grep -Eq '^ID="?nixos"?$' /etc/os-release 2>/dev/null; then
    echo "On NixOS, restore via 'windows-11-kde-theme restore' and remove the flake module from your configuration." >&2
    exit 1
fi
# shellcheck source=scripts/install-lib.sh
source "$SCRIPT_DIR/scripts/install-lib.sh"
# shellcheck source=scripts/config-backup.sh
source "$SCRIPT_DIR/scripts/config-backup.sh"

# Steps that needed root and failed (password dialog cancelled, no pkexec):
# a component's "uninstalled" message is only printed when none did.
UNINSTALL_FAILURES=0

# Print a component's success message, or say it is incomplete.
uninstalled_msg() {
    local before="$1" message="$2"
    if [ "$UNINSTALL_FAILURES" -gt "$before" ]; then
        warn "Not fully uninstalled: the steps above that need root failed. Run it again to retry."
    else
        info "$message"
    fi
}

# Remove one or more paths. User-local paths are deleted directly; system
# paths (/usr/*) require pkexec or sudo because regular users cannot write
# them. Globs must be unquoted on the caller side so the shell expands them.
rm_path() {
    local path
    for path in "$@"; do
        [ -e "$path" ] || continue
        if [[ "$path" == "$HOME"/* ]]; then
            rm -rf "$path" 2>/dev/null || true
        else
            if command -v pkexec &>/dev/null; then
                pkexec rm -rf "$path" 2>/dev/null \
                    || { warn "Could not remove system path (pkexec failed): $path"; UNINSTALL_FAILURES=$((UNINSTALL_FAILURES + 1)); }
            elif command -v sudo &>/dev/null; then
                sudo rm -rf "$path" 2>/dev/null \
                    || { warn "Could not remove system path (sudo failed): $path"; UNINSTALL_FAILURES=$((UNINSTALL_FAILURES + 1)); }
            else
                rm -rf "$path" 2>/dev/null \
                    || { warn "Could not remove path: $path"; UNINSTALL_FAILURES=$((UNINSTALL_FAILURES + 1)); }
            fi
        fi
    done
}

# Move a backup made at install time back to its original system location.
# Used for distro-owned files that a Windows Modern fork had to move aside.
restore_backup() {
    local backup="$1" target="$2"
    [ -e "$backup" ] || return 0
    if [ -e "$target" ]; then
        # The package manager already restored the original (e.g. after an
        # update); the backup is redundant.
        rm_path "$backup"
        return 0
    fi
    local mover=""
    if command -v pkexec &>/dev/null; then mover="pkexec"
    elif command -v sudo &>/dev/null; then mover="sudo"
    fi
    if [ -n "$mover" ] && $mover mv -T "$backup" "$target" 2>/dev/null; then
        step "Restored $target"
    else
        warn "Could not restore $target from $backup."
        UNINSTALL_FAILURES=$((UNINSTALL_FAILURES + 1))
        warn "Restore it manually, or reinstall your distro's plasma-desktop package."
    fi
}

detect_systray_so_dir() {
    local plugin_dir
    plugin_dir="$(bash "$SCRIPT_DIR/scripts/qt-plugin-dir.sh" || echo /usr/lib64/qt6/plugins)"
    echo "$plugin_dir/plasma/applets"
}

reset_kwin_borders() {
    if command -v busctl &>/dev/null; then
        for eff in $(busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects loadedEffects 2>/dev/null | grep -oE 'kwin_effect_windowsmodern_corners[_0-9a-f]*' || true) kwin_effect_windowsmodern_corners; do
            busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects unloadEffect s "$eff" >/dev/null 2>&1 || true
        done
    elif command -v dbus-send &>/dev/null; then
        dbus-send --session --type=method_call --dest=org.kde.KWin /Effects \
            org.kde.kwin.Effects.unloadEffect string:kwin_effect_windowsmodern_corners 2>/dev/null || true
    fi
    if command -v kwriteconfig6 &>/dev/null; then
        kwriteconfig6 --file kwinrc --group "Plugins" --key "kwin_effect_windowsmodern_cornersEnabled" --delete 2>/dev/null || true
        if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc" ]; then
            for key in $(grep -oE '^kwin_effect_windowsmodern_corners[_0-9a-f]*Enabled' "${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc" 2>/dev/null || true); do
                kwriteconfig6 --file kwinrc --group "Plugins" --key "$key" --delete 2>/dev/null || true
            done
        fi
        kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSize" "Normal"
        kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSizeAuto" "true"
        kwriteconfig6 --file kwinrc --group "TabBox" --key "MultiScreenMode" "0"
        kwin_reconfigure
    fi
}

uninstall_component() {
    local name="$1" failures_before="$UNINSTALL_FAILURES"
    info "Uninstalling: $name"
    case "$name" in
        themes)
            # Transparency effects off: put back the blur setting from before.
            if [ -f "$HOME/.local/share/windows-modern/transparency-off" ]; then
                previous="$(sed -n 's/^blurEnabled=//p' "$HOME/.local/share/windows-modern/transparency-off")"
                if [ -n "$previous" ]; then
                    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled "$previous"
                else
                    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled --delete
                fi
                rm -f "$HOME/.local/share/windows-modern/transparency-off"
            fi
            if [ -f "$HOME/.local/share/windows-modern/backup/cursor-theme.ours" ]; then
                rm_path "$HOME/.local/share/icons/Win10OS-cursors"
                rm -f "$HOME/.local/share/windows-modern/backup/cursor-theme.ours"
            fi
            if [ -f "$HOME/.local/share/windows-modern/backup/cursor-bibata.ours" ]; then
                rm_path "$ICONS_DIR/Bibata-Modern-Ice"
                rm -f "$HOME/.local/share/windows-modern/backup/cursor-bibata.ours"
            fi
            if [ -f "$HOME/.local/share/windows-modern/backup/cursor-26h2.ours" ]; then
                rm_path "$ICONS_DIR/Windows-Modern-26H2"
                rm -f "$HOME/.local/share/windows-modern/backup/cursor-26h2.ours"
            elif [[ "$ICONS_DIR" == "$HOME"/* ]]; then
                rm_path "$ICONS_DIR/Windows-Modern-26H2"
            fi
            # Aurorae packages are lowercase in the current repo
            rm_path "$AURORAE_DIR/windows-modern"*-aurorae
            rm_path "$AURORAE_DIR/Windows-modern"*-aurorae
            rm_path "$AURORAE_DIR/__aurorae__svg__windows-modern"*
            rm_path "$AURORAE_DIR/__aurorae__svg__Windows-modern"*
            local qt_plug_dir
            qt_plug_dir="$(bash "$SCRIPT_DIR/scripts/qt-plugin-dir.sh" 2>/dev/null || echo /usr/lib64/qt6/plugins)"
            rm_path "$qt_plug_dir/kwin/effects/plugins/kwin_effect_windowsmodern_corners"*.so
            rm_path "$HOME/.local/lib/qt6/plugins/kwin/effects/plugins/kwin_effect_windowsmodern_corners"*.so
            rm_path "$HOME/.local/lib64/qt6/plugins/kwin/effects/plugins/kwin_effect_windowsmodern_corners"*.so
            rm_path "$HOME/.local/lib/qt-6/plugins/kwin/effects/plugins/kwin_effect_windowsmodern_corners"*.so
            # A stored Windows ramp belongs only to these installed schemes.
            # Never modify KDE's native accent preference during removal.
            lock_appearance_writes || return 1
            if [ "$UID" -ne 0 ] && command -v kwriteconfig6 >/dev/null &&
               [ ! -L "${XDG_CONFIG_HOME:-$HOME/.config}" ] &&
               [ ! -L "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" ]; then
                kwriteconfig6 --notify --file kdeglobals --group WindowsModernAccent --key Palette --delete
            fi
            rm_path "$SCHEMES_DIR/WindowsModern"*.colors
            rm_path "$KVANTUM_DIR/Windows-modern"*
            rm_path "$KVANTUM_DIR/windows-modern"*
            exec 8>&-
            rm_path "$PLASMA_DIR/Windows-modern"*
            rm_path "$PLASMA_DIR/windows-modern"*
            rm_path "$WALLPAPER_DIR/Windows-modern"*
            rm_path "$WALLPAPER_DIR/windows-modern"*
            # The lock screen pointed at that wallpaper (set-wallpaper.sh):
            # back to Plasma's default instead of a missing picture.
            if grep -qi "wallpapers/Windows-modern" "$HOME/.config/kscreenlockerrc" 2>/dev/null; then
                for key in Image PreviewImage; do
                    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
                        --group org.kde.image --group General --key "$key" --delete 2>/dev/null || true
                done
            fi
            purge_plasma_svg_and_icon_caches
            reset_kwin_borders
            info "Themes uninstalled."
            ;;
        icons)
            rm_path "$ICONS_DIR/windows-modern"
            rm_path "$ICONS_DIR/windows-modern-light"
            purge_plasma_svg_and_icon_caches
            info "Icons uninstalled."
            ;;
        lookfeel)
            rm_path "$LOOKFEEL_DIR/org.kde.windowsmodern.dark"
            rm_path "$LOOKFEEL_DIR/org.kde.windowsmodern.light"
            info "Global themes uninstalled."
            ;;
        layout)
            rm_path "$LAYOUT_DIR/org.kde.windowsmodern.panel"
            info "Panel layout uninstalled."
            ;;
        showdesk)
            rm_path "$APPLETS_DIR/org.kde.windowsmodern.showdesktop"
            if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i 's/^plugin=org\.kde\.windowsmodern\.showdesktop$/plugin=org.kde.plasma.showdesktop/' \
                    "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true
            fi
            info "Show Desktop uninstalled."
            ;;
        startmenu)
            if busctl --user status org.kde.kglobalaccel &>/dev/null; then
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" quicklinks-release \
                    || warn "Could not release Win+X shortcut."
            fi
            rm_path "$APPLETS_DIR/org.kde.windowsmodern.startmenu"
            if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i 's/^plugin=org\.kde\.windowsmodern\.startmenu$/plugin=org.kde.plasma.kickoff/' \
                    "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true
            fi
            info "Start Menu uninstalled."
            ;;
        systray|systemtray)
            if busctl --user status org.kde.kglobalaccel &>/dev/null; then
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" clipboard-release \
                    || warn "Could not return Win+V to Klipper."
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" run-release \
                    || warn "Could not return Win+R to KRunner."
            fi
            rm_path "$(detect_systray_so_dir)/org.kde.windowsmodern.systemtray.so"
            rm_path "/usr/share/plasma/plasmoids/org.kde.windowsmodern.systemtray"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.systemtray"
            # Stale local .so copies take precedence over the system plugin and
            # can make uninstall+reinstall appear to do nothing.
            rm_path "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so"
            rm_path "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so"
            # Legacy quicksettings plasmoid that was absorbed into the system tray
            rm_path "/usr/share/plasma/plasmoids/org.kde.windowsmodern.quicksettings"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.quicksettings"
            if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i 's/^plugin=org\.kde\.windowsmodern\.systemtray$/plugin=org.kde.plasma.systemtray/' \
                    "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true
            fi
            uninstalled_msg "$failures_before" "System Tray uninstalled. Restart plasmashell to complete."
            ;;
        icontasks)
            # Never delete /usr/share/plasma/plasmoids/org.kde.plasma.icontasks:
            # it belongs to the official plasma-desktop package.
            rm_path "$(detect_systray_so_dir)/org.kde.windowsmodern.icontasks.so"
            # The old fork used KDE's ID; never delete an unidentified system plugin.
            legacy_tasks_so="$(detect_systray_so_dir)/org.kde.plasma.icontasks.so"
            if [ -f "$legacy_tasks_so" ] && grep -aFq requestAppearanceSync "$legacy_tasks_so" &&
               grep -aFq normalizedPanelIcon "$legacy_tasks_so"; then
                rm_path "$legacy_tasks_so"
            fi
            restore_backup "/var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks" \
                           "/usr/share/plasma/plasmoids/org.kde.plasma.icontasks"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.icontasks"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.plasma.icontasks"
            rm_path "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
            rm_path "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
            rm_path "$HOME/.local/lib/qt-6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
            rm_path "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
            rm_path "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
            if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i 's/^plugin=org\.kde\.windowsmodern\.icontasks$/plugin=org.kde.plasma.icontasks/' \
                    "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true
            fi
            uninstalled_msg "$failures_before" "Icon Tasks uninstalled; stock icons-only task manager restored. Restart plasmashell to complete."
            ;;
        contextmenu|desktopmenu)
            qt_plug_dir="$(bash "$SCRIPT_DIR/scripts/qt-plugin-dir.sh" 2>/dev/null || echo /usr/lib64/qt6/plugins)"
            rm_path "$qt_plug_dir/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
            rm_path "$HOME/.local/lib/qt6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
            rm_path "$HOME/.local/lib64/qt6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
            rm_path "$HOME/.local/lib/qt-6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
            if command -v kreadconfig6 &>/dev/null && command -v kwriteconfig6 &>/dev/null; then
                layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
                if [ "$(kreadconfig6 --file "$layout_file" --group ActionPlugins --group 0 --key 'RightButton;NoModifier')" = "org.kde.windowsmodern.contextmenu" ]; then
                    kwriteconfig6 --file "$layout_file" --group ActionPlugins --group 0 --key "RightButton;NoModifier" "org.kde.contextmenu"
                fi
            fi
            uninstalled_msg "$failures_before" "Desktop Context Menu uninstalled; stock desktop menu restored."
            ;;
        digitalclock)
            rm_path "/usr/share/plasma/plasmoids/org.kde.windowsmodern.digitalclock"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.digitalclock"
            if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]; then
                sed -i 's/^plugin=org\.kde\.windowsmodern\.digitalclock$/plugin=org.kde.plasma.digitalclock/' \
                    "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true
            fi
            info "Digital Clock uninstalled. Restart plasmashell to complete."
            ;;
        taskbarbuttons)
            rm_path "/usr/share/plasma/plasmoids/org.kde.windowsmodern.search"
            rm_path "/usr/share/plasma/plasmoids/org.kde.windowsmodern.taskview"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.search"
            rm_path "$HOME/.local/share/plasma/plasmoids/org.kde.windowsmodern.taskview"
            info "Search and Task View buttons uninstalled. Restart plasmashell to remove any from your panel."
            ;;
        sessionlock)
            # kscreenlocker uses the current desktop shell's lockscreen. We
            # themed Meta+L by creating a complete user-level overlay of
            # org.kde.plasma.desktop. Remove the ENTIRE overlay — never leave
            # an incomplete shell behind (it triggers the Qt widget fallback).
            rm_path "$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
            rm_path "$HOME/.local/share/plasma/shells/org.kde.windowsmodern.lockscreen"
            if command -v kwriteconfig6 &>/dev/null; then
                kwriteconfig6 --file kscreenlockerrc --group Greeter --key Theme --delete 2>/dev/null || true
            fi
            if command -v kbuildsycoca6 &>/dev/null; then kbuildsycoca6 2>/dev/null || true; fi
            rm -rf ~/.cache/qmlcache ~/.cache/QtProject/qmlcache \
                   ~/.cache/plasmashell/qmlcache ~/.cache/kwin_wayland/qmlcache \
                   ~/.cache/kscreenlocker_greet/qmlcache ~/.cache/systemsettings/qmlcache 2>/dev/null || true
            info "Session lock screen uninstalled. Breeze restored for Meta+L."
            # install-sessionlock.sh keeps up to two backups of the overlay it
            # replaced. They are never deleted automatically: the oldest may be
            # a custom overlay that existed before Windows Modern.
            local shells_dir="$HOME/.local/share/plasma/shells"
            if compgen -G "$shells_dir/org.kde.plasma.desktop.bak.*" >/dev/null; then
                step "Previous overlay backups kept in $shells_dir (org.kde.plasma.desktop.bak.*)."
                step "Delete them if you don't need them, or rename one back to restore it."
            fi
            ;;
        alttab)
            rm_path "$TABBOX_DIR/$ALT_TAB_LAYOUT"
            rm_path "/usr/share/kwin/tabbox/$ALT_TAB_LAYOUT"
            # Only reset the switcher if it is still ours; leave a layout the
            # user picked themselves alone.
            if command -v kreadconfig6 &>/dev/null && \
               [ "$(kreadconfig6 --file kwinrc --group TabBox --key LayoutName)" = "$ALT_TAB_LAYOUT" ]; then
                kwriteconfig6 --file kwinrc --group TabBox --key LayoutName --delete
                kwin_reconfigure
            fi
            info "Alt+Tab switcher uninstalled. KWin's default switcher restored."
            ;;
        greeter)
            # Revert any applied PLM patches and remove the user-level theme.
            PLM_DIR="$SRC_DIR/third_party/plasma-login-manager"
            PATCH_DIR="$SRC_DIR/plasma/look-and-feel/org.kde.windowsmodern.dark/patches"
            # Rollback must not require regenerating the source checkout.
            if [ -f "$SRC_DIR/core/source-map.json" ]; then
                PATCH_DIR="$SRC_DIR/platform/plasma/login/patches"
            fi
            if [ -d "${PLM_DIR}" ]; then
                # shellcheck disable=SC2043  # one patch today; the list may grow
                for p in main-cpp.patch; do
                    if [ -f "${PATCH_DIR}/${p}" ]; then
                        if patch -d "${PLM_DIR}" -p1 -R --dry-run -s -f < "${PATCH_DIR}/${p}" 2>/dev/null; then
                            patch -d "${PLM_DIR}" -p1 -R < "${PATCH_DIR}/${p}" 2>/dev/null || true
                        fi
                    fi
                done
            fi
            rm_path "$HOME/.local/share/plasma/look-and-feel/org.kde.windowsmodern.dark/contents/lockscreen"
            info "Boot greeter (user) uninstalled. Patches reverted, theme removed."
            warn "To restore the SYSTEM greeter binary, run:  sudo bash scripts/uninstall-greeter-system.sh"
            ;;
        greetersystem)
            bash "$SRC_DIR/scripts/uninstall-greeter-system.sh"
            ;;
        shortcuts)
            if busctl --user status org.kde.kglobalaccel &>/dev/null; then
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" restore --group shortcuts || true
                stop_plasmashell
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" tray-restore || true
                restart_plasmashell
            else
                warn "No Plasma session — log in and run ./uninstall.sh shortcuts to restore the keys."
            fi
            # Use the owned package IDs, even in a fresh unprepared checkout.
            # Uninstall must not depend on the existence of generated files.
            for id in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys \
                      org.kde.windowsmodern.snaplayouts; do
                kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" --delete
                kpackagetool6 --type KWin/Script --remove "$id" &>/dev/null || true
                rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts/$id"
            done
            kwriteconfig6 --file kwinrc --group Plugins --key minimizeallEnabled --delete
            kwin_reconfigure
            rm_path "$HOME/.local/share/applications/windowsmodern-screenshot.desktop"
            info "Windows shortcuts removed; your previous keys are back."
            ;;
        sounds)
            backup_dir="$HOME/.local/share/windows-modern/backup"
            sound_backup="$backup_dir/sound-theme"
            if [ -f "$sound_backup" ] && command -v kwriteconfig6 &>/dev/null; then
                kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$(cat "$sound_backup")"
                rm -f "$sound_backup"
            fi
            if [ -f "$backup_dir/sound-enable" ] && command -v kwriteconfig6 &>/dev/null; then
                kwriteconfig6 --notify --file kdeglobals --group Sounds --key Enable --type bool "$(cat "$backup_dir/sound-enable")"
                rm -f "$backup_dir/sound-enable"
            fi
            if [ -f "$backup_dir/plasma_workspace.notifyrc" ]; then
                mv -f "$backup_dir/plasma_workspace.notifyrc" "${XDG_CONFIG_HOME:-$HOME/.config}/plasma_workspace.notifyrc"
            elif [ -f "$backup_dir/plasma_workspace.notifyrc.none" ]; then
                rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma_workspace.notifyrc" "$backup_dir/plasma_workspace.notifyrc.none"
            fi
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/windows-modern"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/windows-modern-light"
            info "Sound theme restored; local imported assets are retained."
            ;;
        fonts)
            backup_dir="$HOME/.local/share/windows-modern/backup"
            for key in font fixed; do
                [ -f "$backup_dir/kdeglobals.$key" ] || continue
                old="$(cat "$backup_dir/kdeglobals.$key")"
                if [ -n "$old" ]; then
                    kwriteconfig6 --notify --group General --key "$key" "$old"
                else
                    kwriteconfig6 --notify --group General --key "$key" --delete
                fi
                rm -f "$backup_dir/kdeglobals.$key"
            done
            rm_path "$HOME/.config/fontconfig/conf.d/60-windows-modern-segoe.conf"
            rm_path "$HOME/.config/fontconfig/conf.d/25-windows-modern-typography.conf"
            rm_path "$HOME/.config/fontconfig/conf.d/20-windows-modern-greyscale.conf"
            rm_path "$HOME/.config/plasma-workspace/env/windows-modern-typography.sh"
            rm_path "$HOME/.config/plasma-workspace/env/windows-modern-greyscale-text.sh"
            rm_path "$HOME/.config/environment.d/90-windows-modern-fonts.conf"
            if command -v systemctl &>/dev/null; then
                systemctl --user unset-environment QT_NO_SYNTHESIZED_BOLD &>/dev/null || true
            fi
            rm_path "$HOME/.local/share/fonts/selawik"
            rm_path "$HOME/.local/share/fonts/windows-modern-26h2"
            fc-cache &>/dev/null || true
            info "Fonts restored. Cascadia Mono stays installed (remove it with your package manager)."
            ;;
        apps)
            backup_dir="$HOME/.local/share/windows-modern/backup"
            if [ -f "$backup_dir/spectaclerc.General" ]; then
                while IFS='=' read -r k v; do
                    if [ -n "$v" ]; then
                        kwriteconfig6 --file spectaclerc --group General --key "$k" "$v"
                    else
                        kwriteconfig6 --file spectaclerc --group General --key "$k" --delete
                    fi
                done < "$backup_dir/spectaclerc.General"
                rm -f "$backup_dir/spectaclerc.General"
            fi
            if [ -f "$backup_dir/mimeapps.list" ]; then
                mv "$backup_dir/mimeapps.list" "$HOME/.config/mimeapps.list"
            elif [ -f "$backup_dir/mimeapps.list.none" ]; then
                rm -f "$HOME/.config/mimeapps.list" "$backup_dir/mimeapps.list.none"
            fi
            python3 "$SRC_DIR/scripts/app-appearance.py" restore
            ui="$HOME/.local/share/kxmlgui5/dolphin/dolphinui.rc"
            if [ -f "$backup_dir/dolphinui.rc.ours" ]; then
                # Older releases owned the unmodified Up-button-only XML.
                # Leave any layout the user edited after installation intact.
                if [ -f "$ui" ] && [ "$(git hash-object "$ui" 2>/dev/null || true)" = "5dfeecc37067f7c8a7bcbc0aa229f7b0e36728c2" ]; then
                    rm_path "$ui"
                fi
                rm -f "$backup_dir/dolphinui.rc.ours"
            fi
            if busctl --user status org.kde.kglobalaccel &>/dev/null; then
                python3 "$SRC_DIR/scripts/windows-shortcuts.py" restore --group apps || true
            fi
            info "App defaults restored. Haruna and KWrite stay installed;"
            info "remove them with your package manager if you want."
            ;;
        all)
            for c in shortcuts apps sounds fonts themes icons lookfeel layout showdesk startmenu systray icontasks contextmenu digitalclock taskbarbuttons sessionlock alttab greeter; do
                uninstall_component "$c"
            done
            rm_path "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-workspace/env/windows-modern-plugins.sh"
            rm_path "${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-windows-modern-plugins.conf"
            rm_path "${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/25-windows-modern-typography.conf"
            rm_path "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/25-windows-modern-typography.conf"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/Kvantum/Windows-modern"*
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/Kvantum/windows-modern"*
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}"/locale/*/LC_MESSAGES/*windowsmodern*.mo
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/fonts/windows-modern-26h2"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/scripts"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/native-assets"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/shell-assets"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/cursors"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/config"
            rm_path "${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/VERSION"
            rm_path "$HOME/.local/bin/windows-11-kde-theme"
            reset_kwin_borders
            offer_original_settings
            ;;
        *)
            err "Unknown component: $name"
            echo "Available: themes, icons, lookfeel, layout, showdesk, startmenu, systray, icontasks, contextmenu, digitalclock, taskbarbuttons, sessionlock, alttab, shortcuts, apps, sounds, fonts, greeter, greetersystem, all"
            exit 1
            ;;
    esac
}

restore_full_snapshot_with_session() {
    local snap_id undo
    snap_id="$(wm_restore_id "${1:-}")" || return 1
    # Capture the current shortcuts before releasing any Windows bindings.
    undo="$(snapshot_configs "before restoring $snap_id" "$snap_id")" || return 1
    if busctl --user status org.kde.kglobalaccel &>/dev/null && [ -f "$SRC_DIR/scripts/windows-shortcuts.py" ]; then
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" restore --group shortcuts 2>/dev/null || true
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" restore --group apps 2>/dev/null || true
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" clipboard-release 2>/dev/null || true
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" run-release 2>/dev/null || true
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" quicklinks-release 2>/dev/null || true
    fi
    restore_backup_snapshot "$snap_id" "$undo" || return $?
    if busctl --user status org.kde.KWin &>/dev/null; then
        for ks in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
            busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ks" &>/dev/null || true
        done
        for eff in $(busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects loadedEffects 2>/dev/null | grep -oE 'kwin_effect_windowsmodern_corners[_0-9a-f]*' || true) kwin_effect_windowsmodern_corners; do
            [ -n "$eff" ] && busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects unloadEffect s "$eff" &>/dev/null || true
        done
        kwin_reconfigure
    fi
}

# After a full uninstall: put back the Plasma settings from before
# Windows Modern, if a snapshot of them exists (asks first).
offer_original_settings() {
    local original
    original="$(wm_backup_original)" || return 0
    if is_interactive; then
        local answer
        read -r -p "Put back your Plasma settings from $original (before the Windows 11 theme was installed)? [Y/n] " answer
        case "$answer" in
            [nN]*) info "Kept. Later: ./uninstall.sh --restore" ;;
            *) restore_full_snapshot_with_session "$original" ;;
        esac
    else
        info "Your Plasma settings from before installation are saved: ./uninstall.sh --restore"
    fi
}

case "${1:-}" in
    --list-backups)
        list_backups
        exit 0
        ;;
    --restore)
        restore_full_snapshot_with_session "${2:-}"
        exit $?
        ;;
    --help|-h|"")
        echo "Usage: ./uninstall.sh [component]"
        echo "  (no args)  Show help"
        echo "  all        Uninstall everything (then offers your settings from before Windows Modern)"
        echo "  --list-backups   Saved Plasma settings (one is taken whenever install.sh runs)"
        echo "  --restore [ID]   Put saved settings back (default: from before Windows Modern)"
        echo "  themes     Themes (Aurorae, colors, Kvantum, Plasma, wallpapers)"
        echo "  icons      Icon pack"
        echo "  lookfeel   Global themes"
        echo "  layout     Panel layout template"
        echo "  showdesk   Show Desktop applet"
        echo "  startmenu  Start Menu applet"
    echo "  systray    System Tray"
    echo "  icontasks  Icon Tasks taskbar"
    echo "  contextmenu Desktop right-click context menu"
    echo "  digitalclock Digital Clock"
    echo "  taskbarbuttons Search and Task View buttons"
    echo "  sessionlock Session lock screen (Meta+L)"
    echo "  alttab     Alt+Tab window switcher"
    echo "  shortcuts  Windows keyboard shortcuts (previous keys restored)"
    echo "  apps       App defaults (video player, Snipping Tool, Ctrl+Shift+Esc)"
    echo "  fonts      Previous UI and monospace fonts back"
    echo "  sounds     Previous system sound theme back"
    echo "  greeter    Boot greeter (user theme + revert patches)"
    echo "  greetersystem Restore system greeter binary (needs sudo)"
    echo "  all        Uninstall everything"
    exit 0
    ;;
    *)
        uninstall_component "$1"
        ;;
esac
