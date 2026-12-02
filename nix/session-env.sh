#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Windows Modern Nix session environment (managed)
# Sourced by Plasma before its systemd session starts, and by the lifecycle CLI.
# Never expose the complete Qt dependency tree of a Nix package.

wm_nix_without_path() (
    wm_list=$1
    wm_remove=$2
    wm_result=
    while [ -n "$wm_list" ]; do
        wm_part=${wm_list%%:*}
        case "$wm_list" in
            *:*) wm_list=${wm_list#*:} ;;
            *) wm_list= ;;
        esac
        if [ -n "$wm_part" ] && [ "$wm_part" != "$wm_remove" ]; then
            wm_result="$wm_result${wm_result:+:}$wm_part"
        fi
    done
    printf '%s\n' "$wm_result"
)

wm_nix_compatible() (
    wm_root=$1
    wm_marker="$wm_root/windows-modern/nix-runtime"
    [ -r "$wm_marker" ] && [ -d "$wm_root/windows-modern/qt-plugins" ] || exit 1
    for wm_command in plasmashell kwin_wayland; do
        wm_expected="$(sed -n "s/^$wm_command=//p" "$wm_marker")"
        wm_actual="/run/current-system/sw/bin/$wm_command"
        [ -n "$wm_expected" ] && [ -x "$wm_expected" ] && [ -x "$wm_actual" ] || exit 1
        [ "$(readlink -f "$wm_expected")" = "$(readlink -f "$wm_actual")" ] || exit 1
    done
)

wm_nix_session_environment() {
    wm_share="${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/nix-package"
    wm_plugins="$wm_share/windows-modern/qt-plugins"
    QT_PLUGIN_PATH="$(wm_nix_without_path "${QT_PLUGIN_PATH-}" "$wm_plugins")"
    XDG_DATA_DIRS="$(wm_nix_without_path "${XDG_DATA_DIRS-}" "$wm_share")"
    if [ "${1:-apply}" = apply ] && wm_nix_compatible "$wm_share"; then
        QT_PLUGIN_PATH="$wm_plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
        XDG_DATA_DIRS="$wm_share:${XDG_DATA_DIRS:-/run/current-system/sw/share:/usr/local/share:/usr/share}"
    fi
    if [ -n "$QT_PLUGIN_PATH" ]; then export QT_PLUGIN_PATH; else unset QT_PLUGIN_PATH; fi
    if [ -n "$XDG_DATA_DIRS" ]; then export XDG_DATA_DIRS; else unset XDG_DATA_DIRS; fi
    unset wm_share wm_plugins
}

if [ "${WM_NIX_SESSION_FUNCTIONS_ONLY:-0}" != 1 ]; then
    wm_nix_session_environment
fi
