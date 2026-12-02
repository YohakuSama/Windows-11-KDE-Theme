#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Apply only verified Windows 11 26H2 wallpapers. Never crop or regenerate wallpaper bytes.
set -euo pipefail
script_dir="$(cd "$(dirname "$0")" && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
native="${WM_NATIVE_ASSETS_DIR:-}"
wallpapers="$data/wallpapers"
[ "$EUID" -ne 0 ] || { echo "Apply wallpapers as the desktop user." >&2; exit 1; }
case "${1:-}" in ""|--lock-only) ;; *) echo "Unknown wallpaper option: ${1:-}" >&2; exit 2;; esac

if [ -z "$native" ]; then
    IFS=: read -r -a _wm_dirs <<< "$data:/run/current-system/sw/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for _d in "${_wm_dirs[@]}"; do
        [ -n "$_d" ] || continue
        if [ -f "$_d/windows-modern/native-assets/manifest.json" ]; then
            native="$_d/windows-modern/native-assets"
            break
        fi
    done
    [ -n "$native" ] || native="$data/windows-modern/native-assets"
fi

verify() {
    # resolve_wallpaper_dir is captured with command substitution; keep
    # verification diagnostics off stdout so only the resolved path is returned.
    python3 -I "$script_dir/check-native-wallpaper.py" "$native" "$1" "$2" >&2
}

ensure_native() {
    if python3 -I "$script_dir/check-native-icon-import.py" --check-light "$native" "$script_dir/native-assets-map.json" >/dev/null 2>&1 &&
       verify "$native/wallpapers/Windows-modern" Windows-modern &&
       verify "$native/wallpapers/Windows-modern-lock" Windows-modern-lock; then
        return 0
    fi
    if [ -f "$script_dir/prepare-native-assets.sh" ]; then
        WM_NATIVE_ASSETS_DIR="$native" bash "$script_dir/prepare-native-assets.sh" &&
            verify "$native/wallpapers/Windows-modern" Windows-modern &&
            verify "$native/wallpapers/Windows-modern-lock" Windows-modern-lock
        return $?
    fi
    return 1
}

resolve_wallpaper_dir() {
    local name="$1"
    # Prefer system-installed verified wallpaper directory when available to avoid duplicating 30 MB in $HOME.
    IFS=: read -r -a _sys_dirs <<< "/run/current-system/sw/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for _sd in "${_sys_dirs[@]}"; do
        [ -n "$_sd" ] || continue
        if [ -d "$_sd/wallpapers/$name" ] && verify "$_sd/wallpapers/$name" "$name" >/dev/null 2>&1; then
            printf '%s\n' "$_sd/wallpapers/$name"
            return 0
        fi
    done
    local source="$native/wallpapers/$name" stage destination="$wallpapers/$name"
    verify "$source" "$name" || return 1
    mkdir -p "$wallpapers"
    stage="$(mktemp -d "$wallpapers/.windows-modern-wallpaper.XXXXXX")"
    if ! cp -a "$source" "$stage/new" || ! verify "$stage/new" "$name"; then
        rm -rf "$stage"; return 1
    fi
    if [ -e "$destination" ] || [ -L "$destination" ]; then
        mv "$destination" "$stage/previous" || { rm -rf "$stage"; return 1; }
    fi
    if ! mv "$stage/new" "$destination"; then
        [ ! -e "$stage/previous" ] || mv "$stage/previous" "$destination"
        rm -rf "$stage"; return 1
    fi
    rm -rf "$stage"
    printf '%s\n' "$destination"
}

set_lock() {
    local directory="$1" key
    command -v kwriteconfig6 >/dev/null || { echo "kwriteconfig6 is required." >&2; return 1; }
    for key in Image PreviewImage; do
        kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
            --group org.kde.image --group General --key "$key" "file://$directory/"
    done
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
        --group org.kde.image --group General --key FillMode --type int 2
    kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
}

if [ "${1:-}" = --lock-only ]; then
    ensure_native || exit 1
    lock_dir="$(resolve_wallpaper_dir Windows-modern-lock)" || exit 1
    set_lock "$lock_dir"
    exit $?
fi

ensure_native || {
    echo "Verified Windows 11 26H2 wallpaper package is unavailable." >&2
    exit 1
}
desktop="$(resolve_wallpaper_dir Windows-modern)" || exit 1
lock="$(resolve_wallpaper_dir Windows-modern-lock)" || exit 1
set_lock "$lock"

if command -v plasma-apply-wallpaperimage >/dev/null &&
   command -v busctl >/dev/null &&
   busctl --user status org.kde.plasmashell >/dev/null 2>&1; then
    applied=false
    for _ in 1 2 3 4 5; do
        if plasma-apply-wallpaperimage --fill-mode preserveAspectFit "$desktop"; then
            applied=true; break
        fi
        sleep 1
    done
    [ "$applied" = true ] || { echo "Plasma did not apply the verified wallpaper in fit mode." >&2; exit 1; }
else
    # Pre-login / offline configuration: record wallpaper in desktop appletsrc if present.
    appletsrc="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    if command -v kwriteconfig6 >/dev/null && [ -f "$appletsrc" ]; then
        kwriteconfig6 --file "$appletsrc" --group Containments --group 1 \
            --group Wallpaper --group org.kde.image --group General --key Image "file://$desktop/"
        kwriteconfig6 --file "$appletsrc" --group Containments --group 1 \
            --group Wallpaper --group org.kde.image --group General --key FillMode --type int 1
    fi
fi
echo "Desktop wallpaper fitted; lock wallpaper fills the screen without changing source bytes: $desktop"
