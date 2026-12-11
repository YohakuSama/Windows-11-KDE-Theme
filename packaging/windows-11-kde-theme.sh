#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# ───────────────────────────────────────────────────────────────────
#  windows-11-kde-theme — Unified user-space configuration & lifecycle CLI
#
#  System files (/usr) are managed by the distro's native package manager.
#  Per-user KDE Plasma settings, writable accent/material overlays, backups,
#  legacy migration, deactivation, and original desktop restoration are
#  managed here — always as the normal desktop user, never as root.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

SELF_PATH="$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || echo "$0")"
SELF_DIR="$(cd "$(dirname "$SELF_PATH")" && pwd)"
SELF_NAME="$(basename "$0")"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
WM_USER_DIR="$DATA_HOME/windows-modern"
WM_RECOVERY_DIR="$WM_USER_DIR/recovery"
WM_STATE_FILE="$WM_USER_DIR/state.json"
NIX_SESSION_LINK="$WM_USER_DIR/nix-package"
NIX_SESSION_SCRIPT="$CONFIG_HOME/plasma-workspace/env/90-windows-modern-nix.sh"
export WM_BACKUPS="${WM_BACKUPS:-$WM_USER_DIR/backups}"

BOLD="\033[1m"; GREEN="\033[32m"; YELLOW="\033[33m"; RED="\033[31m"; CYAN="\033[36m"; RESET="\033[0m"
if [ ! -t 1 ]; then BOLD=""; GREEN=""; YELLOW=""; RED=""; CYAN=""; RESET=""; fi
info() { echo -e "${GREEN}==>${RESET} ${BOLD}$*${RESET}"; }
step() { echo -e "${CYAN}  >>${RESET} $*"; }
warn() { echo -e "${YELLOW}==>${RESET} $*" >&2; }
err()  { echo -e "${RED}==>${RESET} $*" >&2; }

SHARE_ROOT=""
SCRIPTS_DIR=""
INSTALL_SCOPE="recovery"
WM_PACKAGE_VERSION="unknown"

discover_runtime() {
    if [ -n "${WM_RUNTIME_SHARE:-}" ] && [ -d "${WM_RUNTIME_SHARE}/windows-modern" ]; then
        SHARE_ROOT="$WM_RUNTIME_SHARE"
        SCRIPTS_DIR="$SHARE_ROOT/windows-modern/scripts"
        case "$SHARE_ROOT" in
            /nix/store/*|/run/current-system/*) INSTALL_SCOPE="nix" ;;
            *) INSTALL_SCOPE="system" ;;
        esac
    else
        local prefix_share
        prefix_share="$(cd "$SELF_DIR/.." 2>/dev/null && pwd)/share"
        if [ -f "$prefix_share/windows-modern/VERSION" ]; then
            SHARE_ROOT="$prefix_share"
            SCRIPTS_DIR="$SHARE_ROOT/windows-modern/scripts"
            case "$SHARE_ROOT" in
                "$HOME"/*|"$DATA_HOME"*) INSTALL_SCOPE="user" ;;
                /nix/store/*|/run/current-system/*) INSTALL_SCOPE="nix" ;;
                *) INSTALL_SCOPE="system" ;;
            esac
        elif [ -f "/usr/share/windows-modern/VERSION" ]; then
            SHARE_ROOT="/usr/share"
            SCRIPTS_DIR="/usr/share/windows-modern/scripts"
            INSTALL_SCOPE="system"
        elif [ -f "/run/current-system/sw/share/windows-modern/scripts/config-backup.sh" ]; then
            SHARE_ROOT="/run/current-system/sw/share"
            SCRIPTS_DIR="/run/current-system/sw/share/windows-modern/scripts"
            INSTALL_SCOPE="nix"
        elif [ -f "$DATA_HOME/windows-modern/VERSION" ]; then
            SHARE_ROOT="$DATA_HOME"
            SCRIPTS_DIR="$DATA_HOME/windows-modern/scripts"
            INSTALL_SCOPE="user"
        elif [ -f "$SELF_DIR/config-backup.sh" ] && [ -f "$SELF_DIR/distro-map.py" ]; then
            # Running directly from repo/ZIP scripts/ directory
            SHARE_ROOT="$DATA_HOME"
            SCRIPTS_DIR="$SELF_DIR"
            INSTALL_SCOPE="repo"
        elif [ -f "$WM_RECOVERY_DIR/config-backup.sh" ]; then
            SHARE_ROOT=""
            SCRIPTS_DIR="$WM_RECOVERY_DIR"
            INSTALL_SCOPE="recovery"
        elif [ -f "$SELF_DIR/config-backup.sh" ]; then
            SHARE_ROOT=""
            SCRIPTS_DIR="$SELF_DIR"
            INSTALL_SCOPE="recovery"
        fi
    fi

    if [ -n "$SHARE_ROOT" ] && [ -f "$SHARE_ROOT/windows-modern/VERSION" ]; then
        WM_PACKAGE_VERSION="$(tr -d '[:space:]' < "$SHARE_ROOT/windows-modern/VERSION")"
    elif [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/distro-map.py" ]; then
        WM_PACKAGE_VERSION="$(python3 -I "$SCRIPTS_DIR/distro-map.py" version 2>/dev/null || echo "unknown")"
    fi
    export WM_PACKAGE_VERSION
}

require_non_root() {
    if [ "${EUID:-$(id -u)}" -eq 0 ]; then
        err "Refusing to modify user desktop configuration as root."
        err "Run '$SELF_NAME $*' as your normal desktop user (without sudo/pkexec)."
        exit 1
    fi
}

require_installed_share() {
    if [ -z "$SHARE_ROOT" ] || [ ! -d "$SHARE_ROOT/plasma/look-and-feel/org.kde.windowsmodern.dark" ]; then
        err "Windows 11 KDE Theme package assets were not found."
        err "Install the 'windows-11-kde-theme' package first (or use '$SELF_NAME restore' to recover a backup)."
        exit 1
    fi
}

# The Nix suite is immutable; only the package's verified custom plugin
# directory is added to the desktop environment. Restore removes our exact
# path entries rather than replacing the user's entire session environment.
load_nix_session_helper() {
    local helper="$1"
    WM_NIX_SESSION_FUNCTIONS_ONLY=1
    # shellcheck disable=SC1090
    source "$helper"
    unset WM_NIX_SESSION_FUNCTIONS_ONLY
}

preflight_nix_session() {
    [ -f "$SHARE_ROOT/windows-modern/nix-runtime" ] || return 0
    if [ -e "${XDG_STATE_HOME:-$HOME/.local/state}/windows-modern-nixos-test/owned-state" ]; then
        err "Restore the active imperative NixOS test state first (windows-11-kde-theme restore)."
        return 1
    fi
    if { [ -e "$NIX_SESSION_SCRIPT" ] || [ -L "$NIX_SESSION_SCRIPT" ]; } &&
       { [ -L "$NIX_SESSION_SCRIPT" ] || ! grep -Fqx '# Windows Modern Nix session environment (managed)' "$NIX_SESSION_SCRIPT"; }; then
        err "Existing unmanaged session script: $NIX_SESSION_SCRIPT"
        return 1
    fi
    if [ -e "$NIX_SESSION_LINK" ] && [ ! -L "$NIX_SESSION_LINK" ]; then
        err "Existing unmanaged Nix runtime directory: $NIX_SESSION_LINK"
        return 1
    fi
    load_nix_session_helper "$SHARE_ROOT/windows-modern/session-env.sh"
    if ! wm_nix_compatible "$SHARE_ROOT"; then
        err "Theme package Plasma/KWin does not match the current NixOS system. Rebuild the package with the running system's nixpkgs revision."
        return 1
    fi
    local pid core service
    core="$(sed -n 's/^qt_core=//p' "$SHARE_ROOT/windows-modern/nix-runtime")"
    core="$(readlink -f "$core")"
    for service in org.kde.plasmashell org.kde.KWin; do
        pid="$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$service" 2>/dev/null | awk '{print $2}')" || return 1
        if [ -z "$pid" ] || [ "$pid" = 0 ] || [ ! -r "/proc/$pid/maps" ] ||
           [ -z "$core" ] || ! grep -Fq " $core" "/proc/$pid/maps"; then
            err "Running $service Qt does not match the theme package. Log out and back in after a system update."
            return 1
        fi
    done
}

sync_nix_session_environment() {
    local action="$1"
    # Use the user manager's own environment, not the calling terminal's
    # possibly different search paths. Parse only these values, never eval.
    (
        local manager key value
        manager="$(systemctl --user show-environment)" || exit 1
        for key in QT_PLUGIN_PATH XDG_DATA_DIRS; do
            value="$(printf '%s\n' "$manager" | python3 -c 'import shlex,sys
key=sys.argv[1]+"="
for line in sys.stdin:
    if line.startswith(key):
        value=line.rstrip("\n").split("=",1)[1]
        words=shlex.split(value)
        print(words[0] if len(words)==1 else value)
        break' "$key")" || exit 1
            printf -v "$key" '%s' "$value"
            export "$key"
        done
        wm_nix_session_environment "$action"
        for key in QT_PLUGIN_PATH XDG_DATA_DIRS; do
            if [ -n "${!key:-}" ]; then
                systemctl --user set-environment "$key=${!key}" || exit 1
            else
                systemctl --user unset-environment "$key" || exit 1
            fi
        done
    ) || return 1
    wm_nix_session_environment "$action"
}

stage_nix_session() {
    [ -f "$SHARE_ROOT/windows-modern/nix-runtime" ] || return 0
    load_nix_session_helper "$SHARE_ROOT/windows-modern/session-env.sh"
    mkdir -p "$WM_USER_DIR" "$(dirname "$NIX_SESSION_SCRIPT")"
    ln -sfn "$SHARE_ROOT" "$NIX_SESSION_LINK"
    install -m644 "$SHARE_ROOT/windows-modern/session-env.sh" "$NIX_SESSION_SCRIPT"
    if [ -d "$NIX_SESSION_LINK/fonts/windows-modern-26h2" ]; then
        mkdir -p "$DATA_HOME/fonts"
        ln -sfn "$NIX_SESSION_LINK/fonts/windows-modern-26h2" "$DATA_HOME/fonts/windows-modern-26h2"
    fi
    sync_nix_session_environment apply
}

remove_nix_session() {
    [ -f "$NIX_SESSION_SCRIPT" ] && [ ! -L "$NIX_SESSION_SCRIPT" ] &&
        grep -Fqx '# Windows Modern Nix session environment (managed)' "$NIX_SESSION_SCRIPT" || return 0
    load_nix_session_helper "$NIX_SESSION_SCRIPT"
    sync_nix_session_environment remove
    if [ "$(readlink "$DATA_HOME/fonts/windows-modern-26h2" 2>/dev/null || true)" = "$NIX_SESSION_LINK/fonts/windows-modern-26h2" ]; then
        rm -f "$DATA_HOME/fonts/windows-modern-26h2"
    fi
    [ ! -L "$NIX_SESSION_LINK" ] || rm -f "$NIX_SESSION_LINK"
    rm -f "$NIX_SESSION_SCRIPT"
}

load_backup_lib() {
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/config-backup.sh" ]; then
        # shellcheck disable=SC1091
        source "$SCRIPTS_DIR/config-backup.sh"
    else
        err "Backup helper config-backup.sh is unavailable."
        exit 1
    fi
}

kwin_running() {
    command -v busctl >/dev/null 2>&1 && busctl --user status org.kde.KWin >/dev/null 2>&1
}

plasmashell_running() {
    command -v busctl >/dev/null 2>&1 && busctl --user status org.kde.plasmashell >/dev/null 2>&1
}

kglobalaccel_running() {
    command -v busctl >/dev/null 2>&1 && busctl --user status org.kde.kglobalaccel >/dev/null 2>&1
}

stop_plasmashell_safe() {
    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        systemctl --user stop plasma-plasmashell.service 2>/dev/null || true
    elif command -v kquitapp6 >/dev/null 2>&1 && plasmashell_running; then
        kquitapp6 plasmashell 2>/dev/null || true
    fi
}

start_plasmashell_safe() {
    if command -v systemctl >/dev/null 2>&1 && systemctl --user cat plasma-plasmashell.service >/dev/null 2>&1; then
        if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
            systemctl --user start plasma-plasmashell.service 2>/dev/null || true
        fi
    fi
}

reconfigure_kwin_safe() {
    if kwin_running; then
        busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 || true
    elif command -v dbus-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null 2>&1 || true
    fi
}

load_kwin_theme_plugins() {
    local force_reload="${1:-0}"
    if ! kwin_running && ! { command -v dbus-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; }; then
        return 0
    fi
    local sys_qt="" cso cid="" corners_enabled="true"
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/distro-map.py" ]; then
        sys_qt="$(python3 -I "$SCRIPTS_DIR/distro-map.py" qt-plugin-dir --mode system 2>/dev/null || true)"
    fi
    for cso in \
        "$HOME/.local/lib/qt-6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
        "$HOME/.local/lib/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
        "$HOME/.local/lib64/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
        ${sys_qt:+"$sys_qt/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so}; do
        if [ -s "$cso" ]; then
            cid="$(basename "$cso" .so)"
            break
        fi
    done
    [ -n "$cid" ] || cid="kwin_effect_windowsmodern_corners"
    if command -v kreadconfig6 >/dev/null 2>&1; then
        corners_enabled="$(kreadconfig6 --file kwinrc --group Plugins --key "${cid}Enabled" --default true 2>/dev/null || echo true)"
    fi
    if [ "$force_reload" = "1" ]; then
        unload_kwin_theme_plugins
    fi
    reconfigure_kwin_safe
    if [ "$corners_enabled" != "false" ]; then
        if kwin_running; then
            if [ ! -f "$WM_USER_DIR/transparency-off" ]; then
                busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s blur >/dev/null 2>&1 || true
            fi
            busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s "$cid" >/dev/null 2>&1 || true
        elif command -v dbus-send >/dev/null 2>&1; then
            if [ ! -f "$WM_USER_DIR/transparency-off" ]; then
                dbus-send --session --type=method_call --dest=org.kde.KWin /Effects \
                    org.kde.kwin.Effects.loadEffect string:blur >/dev/null 2>&1 || true
            fi
            dbus-send --session --type=method_call --dest=org.kde.KWin /Effects \
                org.kde.kwin.Effects.loadEffect "string:$cid" >/dev/null 2>&1 || true
        fi
    fi
    if kwin_running; then
        busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting start >/dev/null 2>&1 || true
    elif command -v dbus-send >/dev/null 2>&1; then
        dbus-send --session --type=method_call --dest=org.kde.KWin /Scripting \
            org.kde.kwin.Scripting.start >/dev/null 2>&1 || true
    fi
}

unload_kwin_theme_plugins() {
    kwin_running || return 0
    local ks eff
    for ks in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
        busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ks" >/dev/null 2>&1 || true
    done
    for eff in $(busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects loadedEffects 2>/dev/null | grep -oE 'kwin_effect_windowsmodern_corners[_0-9a-f]*' || true) kwin_effect_windowsmodern_corners; do
        [ -n "$eff" ] || continue
        busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects unloadEffect s "$eff" >/dev/null 2>&1 || true
    done
}

strip_corners_plugin_keys() {
    command -v kwriteconfig6 >/dev/null 2>&1 || return 0
    kwriteconfig6 --file kwinrc --group Plugins --key kwin_effect_windowsmodern_cornersEnabled --delete 2>/dev/null || true
    [ -f "$CONFIG_HOME/kwinrc" ] && [ ! -L "$CONFIG_HOME/kwinrc" ] || return 0
    local ckey
    for ckey in $(grep -oE '^kwin_effect_windowsmodern_corners[_0-9a-f]*Enabled' "$CONFIG_HOME/kwinrc" 2>/dev/null || true); do
        kwriteconfig6 --file kwinrc --group Plugins --key "$ckey" --delete 2>/dev/null || true
    done
}

purge_user_caches() {
    rm -f "$CACHE_HOME"/icon-cache.kcache "$CACHE_HOME"/plasma_theme_*.kcache 2>/dev/null || true
    rm -rf "$CACHE_HOME/qmlcache" "$CACHE_HOME/QtProject/qmlcache" \
           "$CACHE_HOME/plasmashell/qmlcache" "$CACHE_HOME/kwin_wayland/qmlcache" \
           "$CACHE_HOME/kscreenlocker_greet/qmlcache" "$CACHE_HOME/systemsettings/qmlcache" 2>/dev/null || true
    if command -v kbuildsycoca6 >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        kbuildsycoca6 >/dev/null 2>&1 || true
    fi
}

stage_recovery_bundle() {
    [ -n "$SCRIPTS_DIR" ] || return 0
    mkdir -p "$WM_RECOVERY_DIR"
    local dst_restore="$WM_RECOVERY_DIR/restore-desktop.sh"
    if [ "$(realpath "$SELF_PATH" 2>/dev/null || echo "$SELF_PATH")" != "$(realpath "$dst_restore" 2>/dev/null || echo "$dst_restore")" ]; then
        cp -f "$SELF_PATH" "$dst_restore"
    fi
    chmod 0755 "$dst_restore"
    local helper src_h dst_h
    for helper in config-backup.sh windows-shortcuts.py desktop-contextmenu.py app-appearance.py; do
        src_h="$SCRIPTS_DIR/$helper"
        dst_h="$WM_RECOVERY_DIR/$helper"
        if [ -f "$src_h" ]; then
            if [ "$(realpath "$src_h" 2>/dev/null || echo "$src_h")" != "$(realpath "$dst_h" 2>/dev/null || echo "$dst_h")" ]; then
                cp -fL "$src_h" "$dst_h"
            fi
            chmod 0755 "$dst_h"
        fi
    done
}

write_typography_config() {
    local fc_dir="$CONFIG_HOME/fontconfig/conf.d"
    local env_dir="$CONFIG_HOME/environment.d"
    mkdir -p "$fc_dir" "$env_dir"
    cat > "$fc_dir/25-windows-modern-typography.conf" <<'FCEOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <match target="pattern">
    <test name="weight" compare="not_eq"><const>regular</const></test>
    <test name="style" compare="eq"><string>Regular</string></test>
    <edit name="style" mode="delete"/>
  </match>
  <match target="pattern">
    <test name="weight" compare="not_eq"><const>regular</const></test>
    <test name="style" compare="eq"><string>Normal</string></test>
    <edit name="style" mode="delete"/>
  </match>
  <match target="pattern">
    <test name="slant" compare="not_eq"><const>roman</const></test>
    <test name="style" compare="eq"><string>Regular</string></test>
    <edit name="style" mode="delete"/>
  </match>
  <match target="pattern">
    <test name="family"><string>Segoe UI</string></test>
    <test name="lang" compare="contains"><string>ja</string></test>
    <edit name="family" mode="append" binding="same">
      <string>Yu Gothic UI</string>
      <string>Noto Sans CJK JP</string>
    </edit>
  </match>
  <match target="pattern">
    <test name="family"><string>Segoe UI</string></test>
    <test name="lang" compare="contains"><string>ko</string></test>
    <edit name="family" mode="append" binding="same">
      <string>Malgun Gothic</string>
      <string>Noto Sans CJK KR</string>
    </edit>
  </match>
  <match target="pattern">
    <test name="family"><string>Segoe UI</string></test>
    <test name="lang" compare="contains"><string>zh-cn</string></test>
    <edit name="family" mode="append" binding="same">
      <string>Microsoft YaHei UI</string>
      <string>Noto Sans CJK SC</string>
    </edit>
  </match>
  <match target="pattern">
    <test name="family"><string>Segoe UI</string></test>
    <test name="lang" compare="contains"><string>zh-tw</string></test>
    <edit name="family" mode="append" binding="same">
      <string>Microsoft JhengHei UI</string>
      <string>Noto Sans CJK TC</string>
    </edit>
  </match>
</fontconfig>
FCEOF
    printf 'QT_NO_SYNTHESIZED_BOLD=1\n' > "$env_dir/25-windows-modern-typography.conf"
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1 || true
    fi
}

stage_lockscreen_overlay() {
    local lock_src="$SHARE_ROOT/plasma/shells/org.kde.windowsmodern.lockscreen/contents/lockscreen"
    [ -d "$lock_src" ] || return 0

    local sys_shell="${WM_SYSTEM_SHELL:-}"
    if [ -z "$sys_shell" ]; then
        IFS=: read -r -a _sdirs <<< "/run/current-system/sw/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
        local d
        for d in "${_sdirs[@]}"; do
            [ -n "$d" ] || continue
            if [ -f "$d/plasma/shells/org.kde.plasma.desktop/metadata.json" ] &&
               [ -d "$d/plasma/shells/org.kde.plasma.desktop/contents" ]; then
                sys_shell="$(realpath "$d/plasma/shells/org.kde.plasma.desktop")"
                break
            fi
        done
    fi
    if [ -z "$sys_shell" ] || [ ! -d "$sys_shell/contents" ]; then
        warn "Stock Plasma desktop shell not found; skipping Meta+L lockscreen overlay."
        return 0
    fi

    local user_shells="$DATA_HOME/plasma/shells"
    local overlay="$user_shells/org.kde.plasma.desktop"
    local staging="$user_shells/.org.kde.plasma.desktop.staging.$$"
    rm -rf "$staging"
    mkdir -p "$staging/contents"
    cp -f "$sys_shell/metadata.json" "$staging/metadata.json"

    local item base
    for item in "$sys_shell/contents/"*; do
        [ -e "$item" ] || continue
        base="$(basename "$item")"
        case "$base" in
            lockscreen) continue ;;
            logout) cp -rL "$item" "$staging/contents/$base" ;;
            *) ln -s "$item" "$staging/contents/$base" ;;
        esac
    done
    cp -rL "$lock_src" "$staging/contents/lockscreen"
    chmod -R u+w "$staging/contents/lockscreen"
    local std_file
    for std_file in qmldir config.xml; do
        if [ -f "$sys_shell/contents/lockscreen/$std_file" ] && [ ! -f "$staging/contents/lockscreen/$std_file" ]; then
            cp -f "$sys_shell/contents/lockscreen/$std_file" "$staging/contents/lockscreen/$std_file"
        fi
    done

    rm -rf "$overlay"
    mv "$staging" "$overlay"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file kscreenlockerrc --group Greeter --key Theme --delete 2>/dev/null || true
    fi
}

stage_mutable_appearance_copies() {
    mkdir -p "$CONFIG_HOME/Kvantum" \
             "$DATA_HOME/color-schemes" \
             "$DATA_HOME/aurorae/themes" \
             "$DATA_HOME/plasma/desktoptheme" \
             "$DATA_HOME/applications" \
             "$WM_USER_DIR"

    if [ "$SHARE_ROOT" != "$DATA_HOME" ]; then
        rm -rf "$CONFIG_HOME/Kvantum/Windows-modern"
        cp -rL "$SHARE_ROOT/Kvantum/Windows-modern" "$CONFIG_HOME/Kvantum/Windows-modern"
        chmod -R u+w "$CONFIG_HOME/Kvantum/Windows-modern"

        local cs
        for cs in WindowsModernDark.colors WindowsModernLight.colors; do
            cp -fL "$SHARE_ROOT/color-schemes/$cs" "$DATA_HOME/color-schemes/$cs"
            chmod 0644 "$DATA_HOME/color-schemes/$cs"
        done

        local flavor
        for flavor in dark light; do
            rm -rf "$DATA_HOME/aurorae/themes/windows-modern-$flavor-aurorae"
            cp -rL "$SHARE_ROOT/aurorae/themes/windows-modern-$flavor-aurorae" \
                   "$DATA_HOME/aurorae/themes/windows-modern-$flavor-aurorae"
            chmod -R u+w "$DATA_HOME/aurorae/themes/windows-modern-$flavor-aurorae"

            rm -rf "$DATA_HOME/plasma/desktoptheme/Windows-modern-$flavor"
            cp -rL "$SHARE_ROOT/plasma/desktoptheme/Windows-modern-$flavor" \
                   "$DATA_HOME/plasma/desktoptheme/Windows-modern-$flavor"
            chmod -R u+w "$DATA_HOME/plasma/desktoptheme/Windows-modern-$flavor"
        done
    fi

    if [ -f "$SHARE_ROOT/windows-modern/config/applications/windowsmodern-screenshot.desktop" ]; then
        cp -fL "$SHARE_ROOT/windows-modern/config/applications/windowsmodern-screenshot.desktop" \
               "$DATA_HOME/applications/windowsmodern-screenshot.desktop"
        chmod 0644 "$DATA_HOME/applications/windowsmodern-screenshot.desktop"
    fi

    stage_lockscreen_overlay
    write_typography_config
    stage_recovery_bundle
}

migrate_panel_applet_ids() {
    local direction="${1:-to-modern}"
    local appletsrc="$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
    [ -f "$appletsrc" ] || return 0

    if [ "$direction" = "to-modern" ]; then
        sed -i \
            -e 's/^plugin=org\.kde\.plasma\.icontasks$/plugin=org.kde.windowsmodern.icontasks/' \
            -e 's/^plugin=org\.kde\.plasma\.systemtray$/plugin=org.kde.windowsmodern.systemtray/' \
            -e 's/^plugin=org\.kde\.plasma\.digitalclock$/plugin=org.kde.windowsmodern.digitalclock/' \
            -e '/\[Containments\]\[.*\]\[Applets\]/,/\[/s/^plugin=metadata$/plugin=org.kde.windowsmodern.icontasks/' \
            "$appletsrc"
    elif [ "$direction" = "to-stock" ]; then
        sed -i \
            -e 's/^plugin=org\.kde\.windowsmodern\.icontasks$/plugin=org.kde.plasma.icontasks/' \
            -e 's/^plugin=org\.kde\.windowsmodern\.systemtray$/plugin=org.kde.plasma.systemtray/' \
            -e 's/^plugin=org\.kde\.windowsmodern\.digitalclock$/plugin=org.kde.plasma.digitalclock/' \
            -e 's/^plugin=org\.kde\.windowsmodern\.startmenu$/plugin=org.kde.plasma.kickoff/' \
            -e 's/^plugin=org\.kde\.windowsmodern\.showdesktop$/org.kde.plasma.showdesktop/' \
            "$appletsrc"
        sed -i 's/^org\.kde\.plasma\.showdesktop$/plugin=org.kde.plasma.showdesktop/' "$appletsrc"
    fi
}

migrate_legacy_to_system() {
    # Clean up duplicate ~/.local artifacts from legacy script installs so they never shadow
    # upgraded native package files under /usr or /run/current-system/sw.
    if [ "$INSTALL_SCOPE" != "system" ] && [ "$INSTALL_SCOPE" != "nix" ]; then
        # Even in user mode, remove obsolete stock-ID org.kde.plasma.icontasks shadow artifacts.
        rm -f "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" \
              "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" \
              "$HOME/.local/lib/qt-6/plugins/plasma/applets/org.kde.plasma.icontasks.so" 2>/dev/null || true
        rm -rf "$DATA_HOME/plasma/plasmoids/org.kde.plasma.icontasks" 2>/dev/null || true
        return 0
    fi

    # Only retire our own named assets. Independently installed cursors,
    # fonts and generic application configuration are not ours to remove.
    local cleaned=0 p
    local stale_paths=(
        "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
        "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
        "$HOME/.local/lib/qt-6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so"
        "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
        "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
        "$HOME/.local/lib/qt-6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
        "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so"
        "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so"
        "$HOME/.local/lib/qt-6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so"
        "$HOME/.local/lib/qt6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
        "$HOME/.local/lib64/qt6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
        "$HOME/.local/lib/qt-6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
        "$DATA_HOME/plasma/plasmoids/org.kde.plasma.icontasks"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.icontasks"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.systemtray"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.quicksettings"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.digitalclock"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.search"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.showdesktop"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.startmenu"
        "$DATA_HOME/plasma/plasmoids/org.kde.windowsmodern.taskview"
        "$DATA_HOME/plasma/look-and-feel/org.kde.windowsmodern.dark"
        "$DATA_HOME/plasma/look-and-feel/org.kde.windowsmodern.light"
        "$DATA_HOME/plasma/layout-templates/org.kde.windowsmodern.panel"
        "$DATA_HOME/kwin/scripts/org.kde.windowsmodern.osd"
        "$DATA_HOME/kwin/scripts/org.kde.windowsmodern.snapkeys"
        "$DATA_HOME/kwin/scripts/org.kde.windowsmodern.snaplayouts"
        "$DATA_HOME/kwin/tabbox/org.kde.windowsmodern.alttab"
        "$DATA_HOME/icons/windows-modern"
        "$DATA_HOME/icons/windows-modern-light"
        "$DATA_HOME/icons/Windows-Modern-26H2"
        "$DATA_HOME/sounds/windows-modern"
        "$DATA_HOME/sounds/windows-modern-light"
        "$DATA_HOME/fonts/windows-modern-26h2"
        "$DATA_HOME/wallpapers/Windows-modern"
        "$DATA_HOME/wallpapers/Windows-modern-lock"
        "$WM_USER_DIR/native-assets"
        "$WM_USER_DIR/shell-assets"
        "$WM_USER_DIR/cursor-assets"
        "$CONFIG_HOME/environment.d/90-windows-modern-plugins.conf"
        "$CONFIG_HOME/plasma-workspace/env/windows-modern-plugins.sh"
        "$CONFIG_HOME/fontconfig/conf.d/60-windows-modern-segoe.conf"
        "$CONFIG_HOME/fontconfig/conf.d/20-windows-modern-greyscale.conf"
    )
    for p in "${stale_paths[@]}"; do
        if [ -e "$p" ] || [ -L "$p" ]; then
            rm -rf "$p"
            cleaned=$((cleaned + 1))
        fi
    done

    local corners_glob
    for corners_glob in \
        "$HOME/.local/lib/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
        "$HOME/.local/lib64/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
        "$HOME/.local/lib/qt-6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so; do
        if [ -e "$corners_glob" ] || [ -L "$corners_glob" ]; then
            rm -f "$corners_glob"
            cleaned=$((cleaned + 1))
        fi
    done

    if [ "$cleaned" -gt 0 ]; then
        step "Migrated $cleaned legacy user-local script artifact(s) to native package paths"
    fi

    if [ -d "/var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks" ] &&
       [ ! -d "/usr/share/plasma/plasmoids/org.kde.plasma.icontasks" ]; then
        warn "Detected legacy stock KPackage backup at /var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks."
        warn "Restore it once with your package manager (e.g. reinstall plasma-desktop) or move it back as root."
    fi
}

ensure_default_panel_config_offline() {
    local appletsrc="$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
    if [ -f "$appletsrc" ] && grep -q "org\.kde\.windowsmodern" "$appletsrc" 2>/dev/null; then
        migrate_panel_applet_ids to-modern
        return 0
    fi
    mkdir -p "$CONFIG_HOME"
    cat > "$appletsrc" <<'APEOF'
[ActionPlugins][0]
RightButton;NoModifier=org.kde.windowsmodern.contextmenu

[Containments][1]
activityId=default
formfactor=0
immutability=1
lastScreen=0
location=0
plugin=org.kde.plasma.folder
wallpaperplugin=org.kde.image

[Containments][2]
activityId=
formfactor=2
immutability=1
lastScreen=0
location=4
plugin=org.kde.panel
wallpaperplugin=org.kde.image

[Containments][2][Applets][3]
immutability=1
plugin=org.kde.windowsmodern.startmenu

[Containments][2][Applets][4]
immutability=1
plugin=org.kde.windowsmodern.search

[Containments][2][Applets][5]
immutability=1
plugin=org.kde.windowsmodern.taskview

[Containments][2][Applets][6]
immutability=1
plugin=org.kde.windowsmodern.icontasks

[Containments][2][Applets][7]
immutability=1
plugin=org.kde.windowsmodern.systemtray

[Containments][2][Applets][8]
immutability=1
plugin=org.kde.windowsmodern.digitalclock

[Containments][2][Applets][9]
immutability=1
plugin=org.kde.windowsmodern.showdesktop
APEOF
}

apply_transparency_offline() {
    local state="$1"
    local marker="$WM_USER_DIR/transparency-off"
    mkdir -p "$WM_USER_DIR" "$CONFIG_HOME"
    if [ "$state" = "on" ]; then
        rm -f "$marker"
        kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled --type bool true
        kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled --type bool true
        kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 15
        kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 0
        local kv
        for kv in "$CONFIG_HOME/Kvantum/Windows-modern/"*.kvconfig; do
            [ -f "$kv" ] && sed -i -E \
                -e 's/^(blurring|popup_blurring|blur_translucent)=.*/\1=true/' \
                -e 's/^(translucent_windows|transparent_dolphin_view|transparent_pcmanfm_sidepane|transparent_pcmanfm_view)=.*/\1=false/' \
                "$kv"
        done
        local variant dt role sub src_svg dst_svg
        for variant in dark light; do
            dt="$DATA_HOME/plasma/desktoptheme/Windows-modern-$variant"
            [ -d "$dt" ] || continue
            for role in dialogs/background.svg widgets/panel-background.svg widgets/tooltip.svg; do
                for sub in "" translucent/; do
                    dst_svg="$dt/$sub$role"
                    if [ "$SHARE_ROOT" != "$DATA_HOME" ]; then
                        src_svg="$SHARE_ROOT/plasma/desktoptheme/Windows-modern-$variant/$sub$role"
                    else
                        src_svg="$dt/.orig-translucent/$sub$role"
                    fi
                    if [ -f "$src_svg" ] && [ -d "$(dirname "$dst_svg")" ] &&
                       [ "$(realpath "$src_svg" 2>/dev/null || echo "$src_svg")" != "$(realpath "$dst_svg" 2>/dev/null || echo "$dst_svg")" ]; then
                        cp -fL "$src_svg" "$dst_svg"
                    fi
                done
            done
        done
    else
        if [ ! -f "$marker" ]; then
            local prev_blur
            prev_blur="$(kreadconfig6 --file kwinrc --group Plugins --key blurEnabled --type bool --default true 2>/dev/null || echo true)"
            case "$prev_blur" in
                true|false) ;;
                *) prev_blur="true" ;;
            esac
            printf 'blurEnabled=%s\n' "$prev_blur" > "$marker"
        fi
        kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled --type bool false
        kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled --type bool false
        local kv
        for kv in "$CONFIG_HOME/Kvantum/Windows-modern/"*.kvconfig; do
            [ -f "$kv" ] && sed -i -E \
                -e 's/^(blurring|popup_blurring|blur_translucent)=.*/\1=false/' \
                -e 's/^(translucent_windows|transparent_dolphin_view|transparent_pcmanfm_sidepane|transparent_pcmanfm_view)=.*/\1=false/' \
                "$kv"
        done
        local variant dt role sub
        for variant in dark light; do
            dt="$DATA_HOME/plasma/desktoptheme/Windows-modern-$variant"
            [ -d "$dt" ] || continue
            for role in dialogs/background.svg widgets/panel-background.svg widgets/tooltip.svg; do
                for sub in "" translucent/; do
                    if [ -f "$dt/solid/$role" ] && [ -f "$dt/$sub$role" ]; then
                        if [ "$SHARE_ROOT" = "$DATA_HOME" ] && [ ! -f "$dt/.orig-translucent/$sub$role" ]; then
                            mkdir -p "$(dirname "$dt/.orig-translucent/$sub$role")"
                            cp -fL "$dt/$sub$role" "$dt/.orig-translucent/$sub$role"
                        fi
                        cp -f "$dt/solid/$role" "$dt/$sub$role"
                    fi
                done
            done
        done
    fi
}

apply_mode_settings() {
    local mode="$1" activate_sound="${2:-0}"
    local sound_theme="windows-modern"
    [ "$mode" != "light" ] || sound_theme="windows-modern-light"
    local current_sound_theme select_sound=0
    current_sound_theme="$(kreadconfig6 --file kdeglobals --group Sounds --key Theme --default '')"
    if [ "$activate_sound" = 1 ] || { [ "$activate_sound" = repair ] && [ -z "$current_sound_theme" ]; }; then
        select_sound=1
    fi
    local switch_script="$SHARE_ROOT/plasma/look-and-feel/org.kde.windowsmodern.dark/contents/scripts/switch-mode.sh"
    [ -f "$switch_script" ] || switch_script="$SCRIPTS_DIR/theme/switch-mode.sh"

    if kwin_running && [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "${XDG_RUNTIME_DIR:-}" ] && [ -f "$switch_script" ]; then
        if bash "$switch_script" "$mode"; then
            # Full activation selects bundled sounds; an upgrade repairs only
            # a missing selection. Preserve explicitly selected other themes.
            if [ "$select_sound" = 1 ] && [ -f "$SHARE_ROOT/sounds/$sound_theme/index.theme" ]; then
                kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$sound_theme"
                kwriteconfig6 --notify --file kdeglobals --group Sounds --key Enable --type bool true
            fi
            return 0
        fi
    fi

    local scheme style icons kvtheme
    if [ "$mode" = "light" ]; then
        scheme="WindowsModernLight"
        style="kvantum"
        icons="windows-modern-light"
        kvtheme="Windows-modern"
    else
        scheme="WindowsModernDark"
        style="kvantum-dark"
        icons="windows-modern"
        kvtheme="Windows-modern"
    fi

    mkdir -p "$CONFIG_HOME/Kvantum"
    kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "org.kde.windowsmodern.dark"
    kwriteconfig6 --file kdeglobals --group General --key ColorScheme "$scheme"
    kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "$style"
    kwriteconfig6 --file kdeglobals --group Icons --key Theme "$icons"
    kwriteconfig6 --file kcmicons --group Icons --key Theme "$icons"
    if [ -f "$SHARE_ROOT/sounds/$sound_theme/index.theme" ] && { [ "$select_sound" = 1 ] || [ "$current_sound_theme" = windows-modern ] || [ "$current_sound_theme" = windows-modern-light ]; }; then
        kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$sound_theme"
        if [ "$select_sound" = 1 ]; then
            kwriteconfig6 --notify --file kdeglobals --group Sounds --key Enable --type bool true
        fi
    fi
    kwriteconfig6 --file plasmarc --group Theme --key name "Windows-modern-$mode"
    kwriteconfig6 --file Kvantum/kvantum.kvconfig --group General --key theme "$kvtheme"
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__windows-modern-${mode}-aurorae"
    if [ -f "$SCRIPTS_DIR/app-appearance.py" ]; then
        python3 -I "$SCRIPTS_DIR/app-appearance.py" apply >/dev/null 2>&1 || true
    fi
    rm -f "$CACHE_HOME/icon-cache.kcache" "$CACHE_HOME"/plasma_theme_Windows-modern*.kcache 2>/dev/null || true
    if command -v busctl >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 2 0 >/dev/null 2>&1 || true
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 0 0 >/dev/null 2>&1 || true
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 3 0 >/dev/null 2>&1 || true
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 4 0 >/dev/null 2>&1 || true
        local grp
        for grp in 0 1 2 3 4 5; do
            busctl --user emit /KIconLoader org.kde.KIconLoader iconChanged i "$grp" >/dev/null 2>&1 || true
        done
    fi
}

# Batch-apply KConfig INI key writes in a single Python process (replaces 30+
# sequential kwriteconfig6/kreadconfig6 forks while preserving comments, section
# layout, localized keys, and atomic replacement).
kcfg_batch() {
    python3 -I - "$CONFIG_HOME" <<'PYEOF'
import os, sys, tempfile
from pathlib import Path

cfg_root = Path(sys.argv[1])
ops_by_file = {}
for raw in sys.stdin:
    line = raw.rstrip("\n")
    if not line:
        continue
    parts = line.split("\t", 4)
    if len(parts) < 4:
        continue
    op, fname, group, key = parts[0], parts[1], parts[2], parts[3]
    val = parts[4] if len(parts) > 4 else ""
    ops_by_file.setdefault(fname, []).append((op, group, key, val))

for fname, ops in ops_by_file.items():
    path = cfg_root / fname
    if path.is_symlink():
        continue
    orig = path.read_text(encoding="utf-8", errors="replace") if path.is_file() else ""
    lines = orig.splitlines(keepends=True)

    def find_section(grp):
        hdr = f"[{grp}]"
        start = None
        for idx, ln in enumerate(lines):
            s = ln.strip()
            if s.startswith("[") and s.endswith("]"):
                if start is not None:
                    return start, idx
                if s == hdr:
                    start = idx
        if start is not None:
            return start, len(lines)
        return None, None

    def get_key(s, e, k):
        prefix = k + "="
        for idx in range(s + 1, e):
            if lines[idx].startswith(prefix):
                return idx, lines[idx][len(prefix):].rstrip("\r\n")
        return None, None

    for op, grp, key, val in ops:
        s, e = find_section(grp)
        if op == "del_prefix":
            if s is None:
                continue
            for idx in range(e - 1, s, -1):
                ln = lines[idx]
                if ln.startswith(key) and "=" in ln and ln.split("=", 1)[0].endswith("Enabled"):
                    del lines[idx]
            continue
        if op == "if_missing":
            if s is not None:
                _, cur = get_key(s, e, key)
                if cur:
                    continue
        elif op == "if_missing_or":
            match_val, new_val = val.split("|", 1)
            if s is not None:
                _, cur = get_key(s, e, key)
                if cur and cur != match_val:
                    continue
            val = new_val
        if s is None:
            if lines and not lines[-1].endswith("\n"):
                lines[-1] += "\n"
            if lines and lines[-1].strip():
                lines.append("\n")
            lines.append(f"[{grp}]\n")
            lines.append(f"{key}={val}\n")
        else:
            idx, _ = get_key(s, e, key)
            if idx is not None:
                lines[idx] = f"{key}={val}\n"
            else:
                insert_at = e
                while insert_at > s + 1 and not lines[insert_at - 1].strip():
                    insert_at -= 1
                lines.insert(insert_at, f"{key}={val}\n")

    new_text = "".join(lines)
    if new_text != orig:
        path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=".wm-kcfg-", dir=str(path.parent))
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as fp:
                fp.write(new_text)
            os.replace(tmp, path)
        except Exception:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
PYEOF
}

apply_kde_core_config() {
    local mode="$1" reset_layout="$2" activate_sound="${3:-0}"
    local is_upgrade=0
    [ "$activate_sound" = "repair" ] && is_upgrade=1

    local corners_target="true"
    if [ "$is_upgrade" = 1 ]; then
        local prev_corners
        prev_corners="$(kreadconfig6 --file kwinrc --group Plugins --key kwin_effect_windowsmodern_cornersEnabled 2>/dev/null || true)"
        if [ -z "$prev_corners" ] && [ -f "$CONFIG_HOME/kwinrc" ]; then
            local prev_hashed_key
            prev_hashed_key="$(grep -oE '^kwin_effect_windowsmodern_corners[_0-9a-f]+Enabled' "$CONFIG_HOME/kwinrc" 2>/dev/null | head -n 1 || true)"
            if [ -n "$prev_hashed_key" ]; then
                prev_corners="$(kreadconfig6 --file kwinrc --group Plugins --key "$prev_hashed_key" 2>/dev/null || true)"
            fi
        fi
        [ "$prev_corners" = "false" ] && corners_target="false"
    fi
    local sys_qt=""
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/distro-map.py" ]; then
        sys_qt="$(python3 -I "$SCRIPTS_DIR/distro-map.py" qt-plugin-dir --mode system 2>/dev/null || true)"
    fi
    local op_if="set"
    [ "$is_upgrade" = 1 ] && op_if="if_missing"

    {
        printf 'set\tkdeglobals\tKDE\tLookAndFeelPackage\torg.kde.windowsmodern.dark\n'
        if [ -d "$SHARE_ROOT/fonts/windows-modern-26h2" ] || [ -d "$DATA_HOME/fonts/windows-modern-26h2" ]; then
            printf '%s\tkdeglobals\tGeneral\tfont\tSegoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
            printf '%s\tkdeglobals\tGeneral\tfixed\tCascadia Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
            printf '%s\tkdeglobals\tGeneral\tmenuFont\tSegoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
            printf '%s\tkdeglobals\tGeneral\tsmallestReadableFont\tSegoe UI,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
            printf '%s\tkdeglobals\tGeneral\ttoolBarFont\tSegoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
            printf '%s\tkdeglobals\tWM\tactiveFont\tSegoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular\n' "$op_if"
        fi
        if [ -d "$SHARE_ROOT/icons/Windows-Modern-26H2" ] || [ -d "$DATA_HOME/icons/Windows-Modern-26H2" ]; then
            printf 'set\tkcminputrc\tMouse\tcursorTheme\tWindows-Modern-26H2\n'
            printf '%s\tkcminputrc\tMouse\tcursorSize\t24\n' "$op_if"
        fi
        printf 'if_missing_or\tplasmanotifyrc\tNotifications\tPopupPosition\tCloseToWidget|BottomRight\n'
        printf 'if_missing\tplasmanotifyrc\tNotifications\tShowPopupTimeout\tfalse\n'
        printf 'if_missing\tplasmanotifyrc\tNotifications\tLowPriorityHistory\ttrue\n'
        printf 'set\tkwinrc\torg.kde.kdecoration2\tBorderSize\tNone\n'
        printf 'set\tkwinrc\torg.kde.kdecoration2\tBorderSizeAuto\tfalse\n'
        printf 'del_prefix\tkwinrc\tPlugins\tkwin_effect_windowsmodern_corners\n'
        printf 'set\tkwinrc\tPlugins\tkwin_effect_windowsmodern_cornersEnabled\t%s\n' "$corners_target"
        local cso cid
        for cso in \
            "$HOME/.local/lib/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
            "$HOME/.local/lib64/qt6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
            "$HOME/.local/lib/qt-6/plugins/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so \
            ${sys_qt:+"$sys_qt/kwin/effects/plugins"/kwin_effect_windowsmodern_corners*.so}; do
            [ -f "$cso" ] || continue
            cid="$(basename "$cso" .so)"
            printf 'set\tkwinrc\tPlugins\t%sEnabled\t%s\n' "$cid" "$corners_target"
        done
        printf 'set\tkwinrc\tPlugins\tminimizeallEnabled\ttrue\n'
        local ks
        for ks in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
            printf 'set\tkwinrc\tPlugins\t%sEnabled\ttrue\n' "$ks"
        done
        printf 'set\tkwinrc\tTabBox\tLayoutName\torg.kde.windowsmodern.alttab\n'
        printf 'set\tkwinrc\tTabBox\tMultiScreenMode\t1\n'
        printf 'if_missing\tkwinrc\tPlugins\tslidingpopupsEnabled\ttrue\n'
        printf 'if_missing\tkwinrc\tEffect-slidingpopups\tSlideInTime\t250\n'
        printf 'if_missing\tkwinrc\tEffect-slidingpopups\tSlideOutTime\t167\n'
        printf '%s\tplasma_workspace.notifyrc\tEvent/startkde\tAction\tSound\n' "$op_if"
        printf '%s\tplasma_workspace.notifyrc\tEvent/notification\tAction\tPopup|Sound\n' "$op_if"
        printf '%s\tplasma_workspace.notifyrc\tEvent/notification\tSound\tmessage-new-instant\n' "$op_if"
        printf 'if_missing\tplasma_workspace.notifyrc\tEvent/deviceAdded\tAction\tSound\n'
        printf 'if_missing\tplasma_workspace.notifyrc\tEvent/deviceRemoved\tAction\tSound\n'
    } | kcfg_batch

    if [ "$INSTALL_SCOPE" = "user" ]; then
        mkdir -p "$CONFIG_HOME/environment.d"
        # shellcheck disable=SC2016
        printf 'QT_PLUGIN_PATH=%s/lib/qt6/plugins:${QT_PLUGIN_PATH:-}\n' "${DATA_HOME%/*}" > "$CONFIG_HOME/environment.d/90-windows-modern-plugins.conf"
    fi

    if command -v plasma-apply-lookandfeel >/dev/null 2>&1 &&
       plasmashell_running &&
       [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
        if [ "$reset_layout" = "1" ]; then
            plasma-apply-lookandfeel --resetLayout -a org.kde.windowsmodern.dark >/dev/null 2>&1 || true
        else
            plasma-apply-lookandfeel -a org.kde.windowsmodern.dark >/dev/null 2>&1 || true
        fi
    else
        if [ "$reset_layout" = "1" ] || [ ! -f "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" ]; then
            rm -f "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
            ensure_default_panel_config_offline
        fi
    fi
    migrate_panel_applet_ids to-modern

    if [ -f "$SCRIPTS_DIR/desktop-contextmenu.py" ]; then
        python3 -I "$SCRIPTS_DIR/desktop-contextmenu.py" \
            --layout "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" \
            --defaults "$DATA_HOME/plasma/shells/org.kde.plasma.desktop/contents/defaults" >/dev/null 2>&1 || true
    fi
    if [ -f "$SCRIPTS_DIR/app-appearance.py" ]; then
        # Restore any legacy Dolphin/Konsole XML overrides and keep System Settings on Breeze icons.
        python3 -I "$SCRIPTS_DIR/app-appearance.py" apply || warn "Native application appearance update failed."
    fi

    if [ -f "$WM_USER_DIR/transparency-off" ]; then
        apply_transparency_offline off
    else
        apply_transparency_offline on
    fi

    apply_mode_settings "$mode" "$activate_sound"

    if [ -f "$SCRIPTS_DIR/set-wallpaper.sh" ]; then
        WM_NATIVE_ASSETS_DIR="$SHARE_ROOT/windows-modern/native-assets" \
            bash "$SCRIPTS_DIR/set-wallpaper.sh" >/dev/null 2>&1 || warn "Wallpaper configuration deferred until next Plasma login."
    fi

    local switch_script="$SHARE_ROOT/plasma/look-and-feel/org.kde.windowsmodern.dark/contents/scripts/switch-mode.sh"
    [ -f "$switch_script" ] || switch_script="$SCRIPTS_DIR/theme/switch-mode.sh"
    if kwin_running && [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "${XDG_RUNTIME_DIR:-}" ] && [ -f "$switch_script" ]; then
        bash "$switch_script" --initialize-accent >/dev/null 2>&1 || true
    fi

    # Release competing global bindings and write applet shortcuts while
    # Plasma is stopped, before it reads the panel configuration again.
    if [ -f "$SCRIPTS_DIR/windows-shortcuts.py" ]; then
        if kglobalaccel_running; then
            python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" apply --group shortcuts >/dev/null || warn "Some global shortcuts could not be set."
            python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" apply --group apps >/dev/null || warn "Some application shortcuts could not be set."
        fi
        if [ -f "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" ]; then
            python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" tray-apply >/dev/null || warn "Panel shortcuts could not be set."
        fi
    fi
}

apply_live_shell_shortcuts() {
    # Win+V and Win+R depend on the custom tray's registered runtime actions.
    # Run only after starting the new shell, never during offline staging.
    if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
        return 0
    fi
    if ! kglobalaccel_running || [ ! -f "$SCRIPTS_DIR/windows-shortcuts.py" ]; then
        warn "Shell shortcut registration is unavailable; run '$SELF_NAME upgrade' in the Plasma session."
        return 0
    fi
    python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" clipboard-apply >/dev/null || warn "Win+V shortcut could not be migrated."
    python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" run-apply >/dev/null || warn "Win+R shortcut could not be migrated."
    python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" shell-extras-apply >/dev/null || warn "Win+X/Win+Z shortcuts could not be bound."
}

write_user_state() {
    local active="$1" mode="$2"
    local original_id=""
    original_id="$(wm_backup_original 2>/dev/null || true)"
    local trans="on"
    [ -f "$WM_USER_DIR/transparency-off" ] && trans="off"
    mkdir -p "$WM_USER_DIR"
    python3 - "$WM_STATE_FILE" "$active" "$mode" "$trans" "$WM_PACKAGE_VERSION" "$INSTALL_SCOPE" "$original_id" <<'PY'
import datetime, json, pathlib, sys
path = pathlib.Path(sys.argv[1])
payload = {
    "active": sys.argv[2] == "true",
    "mode": sys.argv[3],
    "transparency": sys.argv[4],
    "package_version": sys.argv[5],
    "install_scope": sys.argv[6],
    "original_backup_id": sys.argv[7] or None,
    "updated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
}
path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
PY
}

current_mode() {
    if command -v kreadconfig6 >/dev/null 2>&1; then
        local cs
        cs="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || true)"
        case "$cs" in
            WindowsModernLight) echo "light"; return 0 ;;
            WindowsModernDark) echo "dark"; return 0 ;;
        esac
    fi
    if [ -f "$WM_STATE_FILE" ]; then
        local m
        m="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("mode","dark"))' "$WM_STATE_FILE" 2>/dev/null || echo dark)"
        [ "$m" = "light" ] && { echo "light"; return 0; }
    fi
    echo "dark"
}

remove_user_theme_overlays() {
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/windows-shortcuts.py" ]; then
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" tray-restore >/dev/null || warn "Original panel shortcuts could not be restored."
    fi
    if kglobalaccel_running && [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/windows-shortcuts.py" ]; then
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" restore --group shortcuts >/dev/null 2>&1 || true
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" restore --group apps >/dev/null 2>&1 || true
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" clipboard-release >/dev/null 2>&1 || true
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" run-release >/dev/null 2>&1 || true
        python3 -I "$SCRIPTS_DIR/windows-shortcuts.py" quicklinks-release >/dev/null 2>&1 || true
    fi
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/desktop-contextmenu.py" ] && [ -f "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" ]; then
        python3 -I "$SCRIPTS_DIR/desktop-contextmenu.py" --restore \
            --layout "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" >/dev/null 2>&1 || true
    elif [ -f "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" ] && command -v kwriteconfig6 >/dev/null 2>&1; then
        if [ "$(kreadconfig6 --file "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" --group ActionPlugins --group 0 --key 'RightButton;NoModifier' 2>/dev/null || true)" = "org.kde.windowsmodern.contextmenu" ]; then
            kwriteconfig6 --file "$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" --group ActionPlugins --group 0 --key "RightButton;NoModifier" "org.kde.contextmenu"
        fi
    fi
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/app-appearance.py" ]; then
        python3 -I "$SCRIPTS_DIR/app-appearance.py" restore >/dev/null 2>&1 || true
    fi

    rm -rf "$DATA_HOME/plasma/shells/org.kde.plasma.desktop" \
           "$CONFIG_HOME/Kvantum/Windows-modern" 2>/dev/null || true
    if [ "$SHARE_ROOT" != "$DATA_HOME" ]; then
        rm -rf "$DATA_HOME/plasma/shells/org.kde.windowsmodern.lockscreen" \
               "$DATA_HOME/aurorae/themes/windows-modern-dark-aurorae" \
               "$DATA_HOME/aurorae/themes/windows-modern-light-aurorae" \
               "$DATA_HOME/plasma/desktoptheme/Windows-modern-dark" \
               "$DATA_HOME/plasma/desktoptheme/Windows-modern-light" 2>/dev/null || true
        rm -f "$DATA_HOME/color-schemes/WindowsModernDark.colors" \
              "$DATA_HOME/color-schemes/WindowsModernLight.colors" \
              "$DATA_HOME/applications/windowsmodern-screenshot.desktop" 2>/dev/null || true
    else
        rm -rf "$DATA_HOME/plasma/desktoptheme/Windows-modern-dark/.orig-translucent" \
               "$DATA_HOME/plasma/desktoptheme/Windows-modern-light/.orig-translucent" 2>/dev/null || true
    fi
    rm -f "$CONFIG_HOME/fontconfig/conf.d/25-windows-modern-typography.conf" \
          "$CONFIG_HOME/environment.d/25-windows-modern-typography.conf" \
          "$CONFIG_HOME/environment.d/90-windows-modern-plugins.conf" \
          "$WM_USER_DIR/transparency-off" 2>/dev/null || true
}

cmd_apply() {
    require_non_root apply "$@"
    require_installed_share
    preflight_nix_session
    load_backup_lib

    local mode="" reset_layout=1
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --dark|dark) mode="dark" ;;
            --light|light) mode="light" ;;
            --no-layout-reset|--keep-layout) reset_layout=0 ;;
            --reset-layout) reset_layout=1 ;;
            *) err "Unknown apply option: $1"; exit 2 ;;
        esac
        shift
    done
    if [ -z "$mode" ]; then
        mode="$(current_mode)"
    fi

    info "Activating Windows 11 KDE Theme v${WM_PACKAGE_VERSION} (${mode} mode)..."
    local snap_id orig_before
    orig_before="$(wm_backup_original 2>/dev/null || true)"
    snap_id="$(snapshot_configs "before windows-11-kde-theme apply")"
    if [ -z "$orig_before" ]; then
        step "Original desktop configuration backed up as: $snap_id"
    else
        step "Preserving original desktop backup: $orig_before (incremental snapshot: $snap_id)"
    fi

    stop_plasmashell_safe
    migrate_legacy_to_system
    stage_nix_session
    stage_mutable_appearance_copies
    apply_kde_core_config "$mode" "$reset_layout" 1
    write_user_state true "$mode"
    purge_user_caches
    load_kwin_theme_plugins 1
    start_plasmashell_safe
    apply_live_shell_shortcuts

    info "Windows 11 KDE Theme (${mode}) is active."
    step "Switch mode: KDE System Settings > Colors > Windows 11 Light or Dark"
    [ "$INSTALL_SCOPE" != nix ] || step "Log out and back in to load the matching KWin and Qt plugins."
    step "Restore original desktop: windows-11-kde-theme restore"
}

cmd_upgrade() {
    require_non_root upgrade "$@"
    require_installed_share
    preflight_nix_session
    load_backup_lib

    local orig_before mode
    orig_before="$(wm_backup_original 2>/dev/null || true)"
    mode="$(current_mode)"
    info "Refreshing user theme state for Windows 11 KDE Theme v${WM_PACKAGE_VERSION} (${mode} mode)..."

    if [ -z "$orig_before" ]; then
        snapshot_configs "before windows-11-kde-theme upgrade" >/dev/null
    else
        step "Original pre-theme backup preserved untouched: $orig_before"
    fi

    stop_plasmashell_safe
    migrate_legacy_to_system
    stage_nix_session
    stage_mutable_appearance_copies
    apply_kde_core_config "$mode" 0 repair
    write_user_state true "$mode"
    purge_user_caches
    load_kwin_theme_plugins 1

    start_plasmashell_safe
    apply_live_shell_shortcuts
    info "User configuration synchronized with package v${WM_PACKAGE_VERSION}."
    [ "$INSTALL_SCOPE" != nix ] || step "Log out and back in to reload native Qt and KWin plugins."
}

cmd_mode() {
    require_non_root mode "$@"
    require_installed_share
    local target="${1:-}"
    case "$target" in
        dark|light) ;;
        *) err "Usage: windows-11-kde-theme mode <dark|light>"; exit 2 ;;
    esac
    apply_mode_settings "$target"
    load_backup_lib
    write_user_state true "$target"
    load_kwin_theme_plugins 0
    info "Switched appearance mode to ${target}."
}

cmd_transparency() {
    require_non_root transparency "$@"
    require_installed_share
    local state="${1:-}"
    case "$state" in
        on|off) ;;
        *) err "Usage: windows-11-kde-theme transparency <on|off>"; exit 2 ;;
    esac
    local switch_script="$SHARE_ROOT/plasma/look-and-feel/org.kde.windowsmodern.dark/contents/scripts/switch-mode.sh"
    [ -f "$switch_script" ] || switch_script="$SCRIPTS_DIR/theme/switch-mode.sh"
    if kwin_running && [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "${XDG_RUNTIME_DIR:-}" ] && [ -f "$switch_script" ]; then
        bash "$switch_script" --transparency "$state"
    else
        apply_transparency_offline "$state"
        reconfigure_kwin_safe
    fi
    load_backup_lib
    write_user_state true "$(current_mode)"
    info "Transparency effects: ${state}."
}

cmd_deactivate() {
    require_non_root deactivate "$@"
    load_backup_lib
    info "Deactivating Windows 11 KDE Theme and switching to stock KDE Breeze..."

    stop_plasmashell_safe
    remove_user_theme_overlays
    remove_nix_session
    migrate_panel_applet_ids to-stock

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "org.kde.breeze.desktop"
        kwriteconfig6 --file kdeglobals --group General --key ColorScheme "BreezeLight"
        kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "Breeze"
        kwriteconfig6 --file kdeglobals --group Icons --key Theme "breeze"
        kwriteconfig6 --file kcmicons --group Icons --key Theme "breeze"
        kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "ocean"
        if [ "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action 2>/dev/null || true)" = "Sound" ]; then
            kwriteconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action --delete 2>/dev/null || true
        fi
        if [ "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action 2>/dev/null || true)" = "Popup|Sound" ]; then
            kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action --delete 2>/dev/null || true
            kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Sound --delete 2>/dev/null || true
        fi
        local dev_ev
        for dev_ev in deviceAdded deviceRemoved; do
            if [ "$(kreadconfig6 --file plasma_workspace.notifyrc --group "Event/$dev_ev" --key Action 2>/dev/null || true)" = "Sound" ]; then
                kwriteconfig6 --file plasma_workspace.notifyrc --group "Event/$dev_ev" --key Action --delete 2>/dev/null || true
            fi
        done
        kwriteconfig6 --file kdeglobals --group WindowsModernAccent --key Palette --delete 2>/dev/null || true
        local fkey fval
        for fkey in font fixed menuFont smallestReadableFont toolBarFont; do
            fval="$(kreadconfig6 --file kdeglobals --group General --key "$fkey" 2>/dev/null || true)"
            case "$fval" in
                "Segoe UI,"*|"Cascadia Mono,"*) kwriteconfig6 --file kdeglobals --group General --key "$fkey" --delete 2>/dev/null || true ;;
            esac
        done
        fval="$(kreadconfig6 --file kdeglobals --group WM --key activeFont 2>/dev/null || true)"
        case "$fval" in
            "Segoe UI,"*) kwriteconfig6 --file kdeglobals --group WM --key activeFont --delete 2>/dev/null || true ;;
        esac
        kwriteconfig6 --file plasmarc --group Theme --key name "default"
        kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "breeze_cursors"
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.decoration"
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "Breeze"
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize "Normal"
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto --type bool true
        strip_corners_plugin_keys
        local ks
        for ks in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
            kwriteconfig6 --file kwinrc --group Plugins --key "${ks}Enabled" --delete 2>/dev/null || true
        done
        kwriteconfig6 --file kwinrc --group TabBox --key LayoutName --delete 2>/dev/null || true
        kwriteconfig6 --file kwinrc --group TabBox --key MultiScreenMode "0"
        if [ "$(kreadconfig6 --file kwinrc --group Effect-slidingpopups --key SlideInTime 2>/dev/null || true)" = "250" ]; then
            kwriteconfig6 --file kwinrc --group Effect-slidingpopups --key SlideInTime --delete 2>/dev/null || true
        fi
        if [ "$(kreadconfig6 --file kwinrc --group Effect-slidingpopups --key SlideOutTime 2>/dev/null || true)" = "167" ]; then
            kwriteconfig6 --file kwinrc --group Effect-slidingpopups --key SlideOutTime --delete 2>/dev/null || true
        fi
        kwriteconfig6 --file kscreenlockerrc --group Greeter --key Theme --delete 2>/dev/null || true
        local key
        for key in Image PreviewImage; do
            kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
                --group org.kde.image --group General --key "$key" --delete 2>/dev/null || true
        done
    fi

    write_user_state false "$(current_mode)"
    purge_user_caches
    unload_kwin_theme_plugins
    reconfigure_kwin_safe
    start_plasmashell_safe

    info "Windows 11 KDE Theme deactivated (saved backups remain available via '$SELF_NAME restore')."
}

cmd_restore() {
    require_non_root restore "$@"
    load_backup_lib
    local target_id undo
    target_id="$(wm_restore_id "${1:-}")" || return 1
    info "Restoring saved KDE Plasma configuration..."
    stop_plasmashell_safe
    trap 'start_plasmashell_safe' EXIT
    undo="$(snapshot_configs "before restoring $target_id" "$target_id")" || return 1
    remove_user_theme_overlays
    remove_nix_session
    restore_backup_snapshot "$target_id" "$undo"
    write_user_state false "dark"
    purge_user_caches
    unload_kwin_theme_plugins
    reconfigure_kwin_safe
    start_plasmashell_safe
    trap - EXIT
    info "Original KDE Plasma desktop configuration restored."
}

cmd_status() {
    local json_mode=0
    [ "${1:-}" = "--json" ] && json_mode=1

    local qt_plug=""
    if [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/distro-map.py" ]; then
        qt_plug="$(python3 -I "$SCRIPTS_DIR/distro-map.py" qt-plugin-dir --mode "$([ "$INSTALL_SCOPE" = "user" ] && echo user || echo system)" 2>/dev/null || true)"
    fi
    local orig_id=""
    if [ "${EUID:-$(id -u)}" -ne 0 ] && [ -n "$SCRIPTS_DIR" ] && [ -f "$SCRIPTS_DIR/config-backup.sh" ]; then
        # shellcheck disable=SC1091
        source "$SCRIPTS_DIR/config-backup.sh"
        orig_id="$(wm_backup_original 2>/dev/null || true)"
    fi
    local active_lnf=""
    if [ "${EUID:-$(id -u)}" -ne 0 ] && command -v kreadconfig6 >/dev/null 2>&1; then
        active_lnf="$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null || true)"
    fi
    local is_active="false"
    [ "$active_lnf" = "org.kde.windowsmodern.dark" ] && is_active="true"
    local mode_now="dark"
    [ "${EUID:-$(id -u)}" -ne 0 ] && mode_now="$(current_mode)"
    local trans_now="on"
    [ -f "$WM_USER_DIR/transparency-off" ] && trans_now="off"

    if [ "$json_mode" -eq 1 ]; then
        python3 - "$WM_PACKAGE_VERSION" "$INSTALL_SCOPE" "${SHARE_ROOT:-}" "$qt_plug" "$is_active" "$mode_now" "$trans_now" "$orig_id" <<'PY'
import json, sys
print(json.dumps({
    "package": "windows-11-kde-theme",
    "version": sys.argv[1],
    "install_scope": sys.argv[2],
    "share_root": sys.argv[3] or None,
    "qt_plugin_dir": sys.argv[4] or None,
    "active": sys.argv[5] == "true",
    "mode": sys.argv[6],
    "transparency": sys.argv[7],
    "original_backup_id": sys.argv[8] or None,
}, indent=2))
PY
        return 0
    fi

    echo "Package:         windows-11-kde-theme (${WM_PACKAGE_VERSION})"
    echo "Install scope:   ${INSTALL_SCOPE}${SHARE_ROOT:+ ($SHARE_ROOT)}"
    [ -n "$qt_plug" ] && echo "Qt6 plugin dir:  ${qt_plug}"
    if [ "${EUID:-$(id -u)}" -ne 0 ]; then
        echo "Theme active:    ${is_active}"
        echo "Appearance mode: ${mode_now}"
        echo "Transparency:    ${trans_now}"
        echo "Original backup: ${orig_id:-none}"
    fi
}

usage() {
    cat <<EOF
Usage: $SELF_NAME <command> [options]

Commands:
  apply [--dark|--light] [--no-layout-reset]   Back up original config and activate Windows 11 theme
  upgrade                                      Refresh user overlays after a package upgrade (keeps layout & backup)
  mode <dark|light>                            Switch between Windows 11 Dark and Light modes
  transparency <on|off>                        Enable or disable GPU Mica/Acrylic transparency effects
  deactivate                                   Switch desktop settings back to stock KDE Breeze
  restore [BACKUP_ID]                          Restore original pre-Windows-11 desktop configuration
  backups                                      List saved desktop configuration snapshots
  migrate-legacy                               Clean up stale ~/.local artifacts from legacy script installs
  status [--json]                              Show installed package version, plugin path, and user state
  --version                                    Print package version
  --help                                       Show this help
EOF
}

discover_runtime
# Recovery may be invoked directly after removing the profile package.
# Resolve the existing runtime before restore removes the session link.
if [ -x "$NIX_SESSION_LINK/windows-modern/runtime-bin/python3" ]; then
    recovery_runtime="$(readlink -f "$NIX_SESSION_LINK/windows-modern/runtime-bin")"
    export PATH="$recovery_runtime:$PATH"
fi

# When invoked via ~/.local/share/windows-modern/recovery/restore-desktop.sh with no args, default to restore.
cmd="${1:-}"
if [ -z "$cmd" ] && [ "$SELF_NAME" = "restore-desktop.sh" ]; then
    cmd="restore"
else
    [ "$#" -gt 0 ] && shift || true
fi

case "$cmd" in
    apply|activate)
        cmd_apply "$@"
        ;;
    upgrade)
        cmd_upgrade "$@"
        ;;
    mode)
        cmd_mode "$@"
        ;;
    transparency)
        cmd_transparency "$@"
        ;;
    deactivate)
        cmd_deactivate "$@"
        ;;
    restore|--restore)
        cmd_restore "$@"
        ;;
    backups|--list-backups)
        require_non_root backups "$@"
        load_backup_lib
        list_backups
        ;;
    migrate-legacy)
        require_non_root migrate-legacy "$@"
        migrate_legacy_to_system
        ;;
    status)
        cmd_status "$@"
        ;;
    --version|-V|version)
        echo "$WM_PACKAGE_VERSION"
        ;;
    --help|-h|help|"")
        usage
        ;;
    *)
        err "Unknown command: $cmd"
        usage >&2
        exit 2
        ;;
esac
