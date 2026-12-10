#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Switch appearance only. Never apply a global theme or reset a layout here.
set -euo pipefail
theme_id=org.kde.windowsmodern.dark
legacy_light=org.kde.windowsmodern.light
config="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
missing="__windows_modern_missing_appearance_key__"
fail() { printf '%s\n' "$*" >&2; exit 1; }
[ "$EUID" -ne 0 ] || fail "Switch appearance as the desktop user, not root."
[ "$#" -ge 1 ] || fail "Specify an appearance operation."
usage="Usage: switch-mode.sh light|dark|--status-json|--migrate|--sync-accent|--manual-accent RGB|--wallpaper-accent IMAGE...|--automatic-accent|--native-accent|--reset-native-accent [--automatic-accent|--manual-accent RGB]|--initialize-accent|--transparency on|off"
case "$1" in
    light|dark|--status-json|--migrate|--sync-accent|--automatic-accent|--native-accent|--initialize-accent) [ "$#" -eq 1 ] || fail "$usage" ;;
    --manual-accent) [ "$#" -eq 2 ] || fail "$usage" ;;
    --transparency) if [ "$#" -ne 2 ] || { [ "$2" != on ] && [ "$2" != off ]; }; then fail "$usage"; fi ;;
    --wallpaper-accent) [ "$#" -ge 2 ] || fail "$usage" ;;
    --reset-native-accent)
        case "$#" in
            1) ;;
            2) [ "$2" = "--automatic-accent" ] || fail "$usage" ;;
            3) [ "$2" = "--manual-accent" ] || fail "$usage" ;;
            *) fail "$usage" ;;
        esac ;;
    *) fail "Unknown appearance mode: $1" ;;
esac
for cmd in kreadconfig6 kwriteconfig6; do
    command -v "$cmd" >/dev/null || fail "Missing command: $cmd"
done

read_key() {
    kreadconfig6 --file "$1" --group "$2" --key "$3" --default "$missing"
}
write_key() {
    local file="$1" group="$2" key="$3" value="$4"
    if [ "$value" = "$missing" ]; then
        kwriteconfig6 --notify --file "$file" --group "$group" --key "$key" --delete
    else
        kwriteconfig6 --notify --file "$file" --group "$group" --key "$key" "$value"
    fi
}
find_data() {
    local relative directory
    local -a dirs
    IFS=: read -r -a dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for directory in "$data" "${dirs[@]}"; do
        [ -n "$directory" ] || continue
        for relative in "$@"; do
            [ -f "$directory/$relative" ] || continue 2
        done
        return 0
    done
    return 1
}
guard_config() {
    local path
    for path in "$@"; do
        if [ -L "$config/$path" ] || [ -L "$(dirname "$config/$path")" ]; then
            fail "Appearance config is externally managed: $path"
        fi
    done
}

active="$(read_key kdeglobals KDE LookAndFeelPackage)"
if [ "$active" = "$missing" ] && [ -f "$config/kdedefaults/package" ]; then
    active="$(cat "$config/kdedefaults/package")"
fi
# A no-op migration must also work during a non-interactive installation.
if [ "$1" = --migrate ] && [ "$active" != "$legacy_light" ]; then
    exit 0
fi
WM_ACCENT_PYTHON=""
accent_python() {
    if [ -n "$WM_ACCENT_PYTHON" ]; then
        printf '%s\n' "$WM_ACCENT_PYTHON"
        return 0
    fi
    local python="${XDG_STATE_HOME:-$HOME/.local/state}/windows-modern-nixos-test/runtime/bin/python3" directory
    local -a dirs
    if [ ! -x "$python" ]; then
        IFS=: read -r -a dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
        for directory in "$data" "${dirs[@]}"; do
            [ -n "$directory" ] || continue
            python="$directory/windows-modern/runtime-bin/python3"
            [ -x "$python" ] && break
        done
    fi
    [ -x "$python" ] || python="$(command -v python3 || true)"
    [ -x "$python" ] || { echo "Python 3 is unavailable for accent synchronization." >&2; return 1; }
    WM_ACCENT_PYTHON="$python"
    printf '%s\n' "$python"
}

if [ "$1" = --status-json ]; then
    python="$(accent_python)" || exit 1
    exec "$python" -I -B "$(dirname -- "${BASH_SOURCE[0]}")/accent-control.py" --status-json
fi
lock_waited=0
if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "$XDG_RUNTIME_DIR" ]; then
    command -v flock >/dev/null || fail "Missing command: flock"
    exec 9>"$XDG_RUNTIME_DIR/windows-modern-appearance.lock"
    # Fast path: skip re-reading kdeglobals when the lock is immediately free.
    if ! flock -n 9; then
        lock_waited=1
        # Exit 75 denotes a transient conflict; the tray retries it, not a
        # permanent configuration/decoder error.
        if ! flock -w 8 -E 75 9; then
            status=$?
            printf '%s\n' "Unable to acquire the appearance lock." >&2
            exit "$status"
        fi
    fi
elif [ "$1" != --migrate ]; then
    fail "No desktop runtime directory."
fi
# The active package may have changed while waiting for the lock.
if [ "$lock_waited" -eq 1 ]; then
    active="$(read_key kdeglobals KDE LookAndFeelPackage)"
    if [ "$active" = "$missing" ] && [ -f "$config/kdedefaults/package" ]; then
        active="$(cat "$config/kdedefaults/package")"
    fi
fi
if [ "$1" = --migrate ]; then
    # Move only an old Windows Modern Light identity to the shared package.
    # The actual palette, materials, wallpaper and panel layout stay put.
    [ "$active" = "$legacy_light" ] || exit 0
    find_data "plasma/look-and-feel/$theme_id/metadata.json" || fail "Shared theme is not installed."
    guard_config kdeglobals ksplashrc kdedefaults/package kdedefaults/ksplashrc
    if [ "$(read_key ksplashrc KSplash Theme)" = "$legacy_light" ]; then
        write_key ksplashrc KSplash Theme "$theme_id"
    fi
    if [ -f "$config/kdedefaults/ksplashrc" ] &&
       [ "$(read_key "$config/kdedefaults/ksplashrc" KSplash Theme)" = "$legacy_light" ]; then
        write_key "$config/kdedefaults/ksplashrc" KSplash Theme "$theme_id"
    fi
    if [ -f "$config/kdedefaults/package" ] &&
       [ "$(cat "$config/kdedefaults/package")" = "$legacy_light" ]; then
        tmp="$(mktemp "$config/kdedefaults/.wm-package.XXXXXX")"
        printf '%s' "$theme_id" > "$tmp"
        mv -f -- "$tmp" "$config/kdedefaults/package"
    fi
    write_key kdeglobals KDE LookAndFeelPackage "$theme_id"
    exit 0
fi


# In native mode, KDE's effective selection palette is authoritative.
# Do not change native accent settings or externally managed artwork.
sync_mode_accent() {
    local current_mode="$1" selection python result name
    local kvdir="$config/Kvantum/Windows-modern"
    case "$current_mode" in
        dark) name=Windows-modernDark ;;
        light) name=Windows-modern ;;
        *) return 1 ;;
    esac
    # A mode installed only in the system data directories is read-only.
    if [ ! -f "$kvdir/$name.kvconfig" ] && [ ! -f "$kvdir/$name.svg" ]; then
        printf 'skipped\n'
        return 0
    fi
    [ -f "$kvdir/accent-bindings.json" ] || {
        echo "Missing accent bindings; reinstall Windows Modern theme assets." >&2
        return 1
    }
    selection="$(read_key kdeglobals Colors:Selection BackgroundNormal)"
    [ "$selection" != "$missing" ] || { echo "Missing effective KDE selection color." >&2; return 1; }
    python="$(accent_python)" || return 1
    result="$("$python" -I -B "$(dirname -- "${BASH_SOURCE[0]}")/sync-accent.py" "$kvdir" "$current_mode" "$selection")" || return 1
    printf '%s\n' "$result"
}

sync_renderer_accent() {
    local current_mode="$1" action="$2" python result
    shift 2
    if { [ "$action" = sync ] || [ "$action" = reapply ]; } &&
       [ "$(read_key kdeglobals WindowsModernAccent Palette)" = "$missing" ]; then
        sync_mode_accent "$current_mode"
        return $?
    fi
    guard_config kdeglobals
    python="$(accent_python)" || return 1
    result="$("$python" -I -B "$(dirname -- "${BASH_SOURCE[0]}")/accent-control.py" "$current_mode" "$action" -- "$@")" || return $?
    case "$result" in
        native) sync_mode_accent "$current_mode" ;;
        changed|unchanged) printf '%s\n' "$result" ;;
        *) echo "Unexpected accent synchronization result." >&2; return 1 ;;
    esac
}

WM_CACHED_SCHEME=""
WM_CACHED_STYLE=""
sync_accent() {
    local action="$1" current_scheme current_style current_theme current_mode result kvantum_style=false
    shift
    current_scheme="${WM_CACHED_SCHEME:-$(read_key kdeglobals General ColorScheme)}"
    current_style="${WM_CACHED_STYLE:-$(read_key kdeglobals KDE widgetStyle)}"
    case "$current_scheme" in
        WindowsModernDark) current_mode=dark ;;
        WindowsModernLight) current_mode=light ;;
        *)
            [ "$action" = sync ] && return 0
            fail "Select a Windows Modern appearance mode first." ;;
    esac
    case "${current_style,,}" in
        kvantum|kvantum-dark)
            kvantum_style=true
            current_theme="$(read_key Kvantum/kvantum.kvconfig General theme)"
            if [ "$current_theme" != Windows-modern ]; then
                [ "$action" = sync ] && return 0
                fail "Select the Windows Modern Kvantum theme first."
            fi
            case "$current_mode:${current_style,,}" in
                dark:kvantum-dark|light:kvantum) ;;
                *)
                    [ "$action" = sync ] && return 0
                    fail "Select a Windows Modern appearance mode first." ;;
            esac ;;
    esac
    result="$(sync_renderer_accent "$current_mode" "$action" "$@")" || return $?
    if [ "$result" = changed ]; then
        if [ "$kvantum_style" = true ]; then
            # Stock plasma-integration skips same-name QStyle recreation.
            # The version-matched Kvantum build consumes the committed receipt.
            busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 2 0 || true
        fi
        printf '%s\n' "Accent assets updated."
    fi
}

sync_material() {
    local current_scheme current_style current_mode python result kvantum_style=false
    current_scheme="${WM_CACHED_SCHEME:-$(read_key kdeglobals General ColorScheme)}"
    current_style="${WM_CACHED_STYLE:-$(read_key kdeglobals KDE widgetStyle)}"
    case "$current_scheme" in
        WindowsModernDark) current_mode=dark ;;
        WindowsModernLight) current_mode=light ;;
        *) return 0 ;;
    esac
    case "${current_style,,}" in
        kvantum|kvantum-dark)
            kvantum_style=true
            case "$current_mode:${current_style,,}" in
                dark:kvantum-dark|light:kvantum) ;;
                *) return 0 ;;
            esac ;;
    esac
    # Off is independent of the accent mode; avoid launching the decoder.
    [ ! -e "$data/windows-modern/transparency-off" ] &&
        [ ! -L "$data/windows-modern/transparency-off" ] &&
        [ ! -e "$HOME/.local/share/windows-modern/transparency-off" ] &&
        [ ! -L "$HOME/.local/share/windows-modern/transparency-off" ] || return 0
    python="$(accent_python)" || return 1
    result="$("$python" -I -B "$(dirname -- "${BASH_SOURCE[0]}")/window-frames.py" --sync-live "$current_mode")" || return $?
    case "$result" in
        changed)
            # Do not restart KWin or applications. Same-mode reload is best effort.
            busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null || true
            if [ "$kvantum_style" = true ]; then
                busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 2 0 || true
            fi
            printf '%s\n' "Window material assets updated; open applications may need reopening." ;;
        unchanged|retained|skipped) ;;
        *) echo "Unexpected window material synchronization result." >&2; return 1 ;;
    esac
}

publish_kvantum_reload() {
    local python
    [ -f "$config/Kvantum/Windows-modern/accent-bindings.json" ] || return 0
    python="$(accent_python)" || return 1
    "$python" -I -B "$(dirname -- "${BASH_SOURCE[0]}")/sync-accent.py" \
        --publish-kvantum-reload "$config/Kvantum/Windows-modern" >/dev/null
}

sync_appearance() {
    local accent_status=0 material_status=0
    WM_CACHED_SCHEME="$(read_key kdeglobals General ColorScheme)"
    WM_CACHED_STYLE="$(read_key kdeglobals KDE widgetStyle)"
    # They share the appearance lock and Kvantum atlas. Finish both paths
    # even if one fails, then preserve the existing bounded stale retry.
    sync_accent sync || accent_status=$?
    sync_material || material_status=$?
    WM_CACHED_SCHEME=""
    WM_CACHED_STYLE=""
    if [ "$accent_status" -eq 75 ] || [ "$material_status" -eq 75 ]; then return 75; fi
    [ "$accent_status" -eq 0 ] || return "$accent_status"
    [ "$material_status" -eq 0 ] || return "$material_status"
    publish_kvantum_reload
}

# KDE's Colors KCM has already selected the new scheme. Reuse the same
# locked transaction as the explicit mode command, without resetting layout
# or overriding a non-Windows color scheme or custom Plasma desktop style.
previous_gui_scheme=""
if [ "$1" = --sync-accent ] && [ "$active" = "$theme_id" ]; then
    case "$(read_key kdeglobals General ColorScheme):$(read_key plasmarc Theme name)" in
        WindowsModernLight:Windows-modern-dark)
            previous_gui_scheme=WindowsModernDark
            set -- light ;;
        WindowsModernDark:Windows-modern-light)
            previous_gui_scheme=WindowsModernLight
            set -- dark ;;
    esac
fi

case "$1" in
    --sync-accent)
        [ "$active" = "$theme_id" ] || exit 0
        sync_appearance
        exit $? ;;
    --reset-native-accent)
        [ "$active" = "$theme_id" ] || fail "Apply the shared Windows Modern global theme first."
        guard_config kdeglobals
        write_key kdeglobals General AccentColor "$missing"
        write_key kdeglobals General accentColorFromWallpaper "$missing"
        shift
        if [ "$#" -eq 0 ]; then
            sync_appearance
            exit $?
        fi
        action="${1#--}"
        action="${action%-accent}"
        shift
        sync_accent "$action" "$@" || exit $?
        publish_kvantum_reload
        exit $? ;;
    --manual-accent|--wallpaper-accent|--automatic-accent|--native-accent|--initialize-accent)
        [ "$active" = "$theme_id" ] || fail "Apply the shared Windows Modern global theme first."
        action="${1#--}"
        action="${action%-accent}"
        shift
        sync_accent "$action" "$@" || exit $?
        publish_kvantum_reload
        exit $? ;;
    --transparency)
        [ "$active" = "$theme_id" ] || fail "Apply the shared Windows Modern global theme first."
        target_transparency="$2"
        marker="$data/windows-modern/transparency-off"
        legacy_marker="$HOME/.local/share/windows-modern/transparency-off"
        if [ "$legacy_marker" != "$marker" ] && { [ -e "$legacy_marker" ] || [ -L "$legacy_marker" ]; }; then
            fail "Legacy transparency marker outside XDG_DATA_HOME; resolve it first."
        fi
        if [ "$target_transparency" = on ] && [ ! -e "$marker" ] && [ ! -L "$marker" ]; then
            kwriteconfig6 --notify --file kwinrc --group Plugins --key blurEnabled true
            kwriteconfig6 --notify --file kwinrc --group Plugins --key contrastEnabled true
            busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null || true
            exit 0
        fi
        guard_config kdeglobals kwinrc Kvantum/kvantum.kvconfig
        python="$(accent_python)" || exit 1
        script_dir="$(dirname -- "${BASH_SOURCE[0]}")"
        popup_source="$script_dir/popup-selectors"
        nixos_stage="${XDG_STATE_HOME:-$HOME/.local/state}/windows-modern-nixos-test/staged-appearance/desktoptheme"
        if [ ! -d "$popup_source" ] && [ -d "$nixos_stage" ]; then
            popup_source="$nixos_stage"
        fi
        tmp_selectors=""
        if [ ! -d "$popup_source" ] && [ -f "$script_dir/appearance-packages.py" ]; then
            tmp_selectors="$(mktemp -d)" || exit 1
            trap 'rm -rf -- "$tmp_selectors"' EXIT
            "$python" -I -B "$script_dir/appearance-packages.py" "$tmp_selectors" --component desktopthemes || exit 1
            popup_source="$tmp_selectors"
        fi
        [ -d "$popup_source" ] || fail "Missing popup frame selectors; reinstall Windows Modern theme assets."
        wf_args=(--apply-local --aurorae-dir "$data/aurorae/themes"
                 --kvantum-dir "$config/Kvantum/Windows-modern"
                 --plasma-dir "$data/plasma/desktoptheme"
                 --popup-source "$popup_source"
                 --transparency "$target_transparency"
                 --transparency-state "$marker")
        if [ "$target_transparency" = on ]; then
            if command -v busctl >/dev/null &&
               busctl --user --timeout=3s introspect org.kde.plasmashell /WindowsModernWallpaper \
                   org.kde.WindowsModern.Wallpaper >/dev/null 2>&1; then
                wf_args+=(--wallpaper-live)
            else
                wf_args+=(--wallpaper-config "$config/plasma-org.kde.plasma.desktop-appletsrc")
            fi
        fi
        "$python" -I -B "$script_dir/window-frames.py" "${wf_args[@]}" || exit 1
        if [ "$target_transparency" = on ]; then
            kwriteconfig6 --notify --file kwinrc --group Plugins --key blurEnabled true
            kwriteconfig6 --notify --file kwinrc --group Plugins --key contrastEnabled true
        else
            kwriteconfig6 --notify --file kwinrc --group Plugins --key contrastEnabled false
        fi
        publish_kvantum_reload
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 0 0 || true
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 2 0 || true
        busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null || true
        exit 0 ;;
esac

[ "$active" = "$theme_id" ] || fail "Apply the shared Windows Modern global theme first."
mode="$1"
case "$mode" in
    light) scheme=WindowsModernLight; style=kvantum; icons=windows-modern-light; kvconfig=Windows-modern.kvconfig ;;
    dark) scheme=WindowsModernDark; style=kvantum-dark; icons=windows-modern; kvconfig=Windows-modernDark.kvconfig ;;
esac
plasma="Windows-modern-$mode"
decoration="__aurorae__svg__windows-modern-$mode-aurorae"
for cmd in plasma-apply-colorscheme plasma-apply-desktoptheme busctl; do
    command -v "$cmd" >/dev/null || fail "Missing command: $cmd"
done
busctl --user status org.kde.KWin >/dev/null || fail "KWin is not running in this session."
guard_config kdeglobals plasmarc kwinrc kcmicons Kvantum/kvantum.kvconfig
for asset in "color-schemes/$scheme.colors" "plasma/desktoptheme/$plasma/metadata.desktop" \
    "icons/$icons/index.theme" "aurorae/themes/windows-modern-$mode-aurorae/metadata.desktop"; do
    find_data "$asset" || fail "Missing installed appearance component: $asset"
done
kvdir="$config/Kvantum/Windows-modern"
kvsvg="${kvconfig%.kvconfig}.svg"
if [ -f "$kvdir/$kvconfig" ] || [ -f "$kvdir/$kvsvg" ]; then
    [ -f "$kvdir/$kvconfig" ] && [ -f "$kvdir/$kvsvg" ] || fail "Incomplete user Kvantum mode artwork."
else
    find_data "Kvantum/Windows-modern/$kvconfig" "Kvantum/Windows-modern/$kvsvg" || fail "Missing Kvantum mode artwork."
fi

# Record only the settings owned by this switch, never copy or replace the
# whole live kdeglobals/kwinrc. Reapply the previous scheme on failure.
old_scheme="$(read_key kdeglobals General ColorScheme)"
# On a KCM-initiated switch the old renderer is still active, but KDE has
# already written the destination scheme. Roll back to the matching old one.
[ -z "$previous_gui_scheme" ] || old_scheme="$previous_gui_scheme"
old_plasma="$(read_key plasmarc Theme name)"
files=(kdeglobals kdeglobals kcmicons Kvantum/kvantum.kvconfig kwinrc kwinrc)
groups=(KDE Icons Icons General org.kde.kdecoration2 org.kde.kdecoration2)
keys=(widgetStyle Theme Theme theme library theme)
values=("$style" "$icons" "$icons" Windows-modern org.kde.kwin.aurorae "$decoration")
current_sound_theme="$(read_key kdeglobals Sounds Theme)"
if [ "$current_sound_theme" = "windows-modern" ] || [ "$current_sound_theme" = "windows-modern-light" ]; then
    target_sound_theme="windows-modern"
    if [ "$mode" = "light" ] && find_data "sounds/windows-modern-light/index.theme"; then
        target_sound_theme="windows-modern-light"
    fi
    if find_data "sounds/$target_sound_theme/index.theme"; then
        files+=(kdeglobals)
        groups+=(Sounds)
        keys+=(Theme)
        values+=("$target_sound_theme")
    fi
fi
old_values=()
for i in "${!keys[@]}"; do
    old_values+=("$(read_key "${files[i]}" "${groups[i]}" "${keys[i]}")")
done

notify_appearance() {
    # Flush KIconLoader's shared-memory cache and broadcast SETTINGS_STYLE (2)
    # BEFORE SETTINGS_PALETTE (0) and SETTINGS_ICONS (4) so Kvantum updates its
    # QStyle standardPalette() first, then running Qt/KDE apps refresh QGuiApplication::palette()
    # and QIconLoader::updateSystemTheme() with the newly written Icons/Theme on disk.
    rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/icon-cache.kcache" \
          "${XDG_CACHE_HOME:-$HOME/.cache}"/plasma_theme_Windows-modern*.kcache 2>/dev/null || true
    busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 2 0 || return 1
    busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 0 0 || return 1
    busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 3 0 || return 1
    busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 4 0 || return 1
    local group
    for group in 0 1 2 3 4 5; do
        busctl --user emit /KIconLoader org.kde.KIconLoader iconChanged i "$group" || return 1
    done
    busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null
    if [ "$(read_key kwinrc Plugins kwin_effect_windowsmodern_cornersEnabled)" != "false" ]; then
        busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s kwin_effect_windowsmodern_corners >/dev/null 2>&1 || true
    fi
}
sync_mode_state_and_apps() {
    local target_mode="$1" python app_helper="" state_file="$data/windows-modern/state.json" cand
    python="$(accent_python 2>/dev/null || true)"
    [ -n "$python" ] || return 0
    for cand in "$(dirname -- "${BASH_SOURCE[0]}")/../app-appearance.py" \
                "$data/windows-modern/scripts/app-appearance.py" \
                "/usr/local/share/windows-modern/scripts/app-appearance.py" \
                "/usr/share/windows-modern/scripts/app-appearance.py"; do
        if [ -f "$cand" ]; then
            app_helper="$cand"
            break
        fi
    done
    "$python" -I -c '
import json, runpy, sys
from pathlib import Path
helper, state_path, mode = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
if helper:
    try:
        sys.argv = [helper, "apply"]
        runpy.run_path(helper, run_name="__main__")
    except SystemExit:
        pass
    except Exception:
        pass
if state_path.is_file() and not state_path.is_symlink():
    try:
        d = json.loads(state_path.read_text(encoding="utf-8"))
        if isinstance(d, dict) and d.get("mode") != mode:
            d["mode"] = mode
            tmp = state_path.with_suffix(".tmp")
            tmp.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")
            tmp.replace(state_path)
    except Exception:
        pass
' "$app_helper" "$state_file" "$target_mode" >/dev/null 2>&1 || true
}
apply_mode() {
    # Write widgetStyle + Icons/Theme BEFORE plasma-apply-colorscheme so
    # KDEPlasmaPlatformTheme6 sees the new Icons/Theme on disk during
    # QIconLoader::updateSystemTheme(), then stage the destination accent
    # AFTER General/ColorScheme is active so active_mode(mode) succeeds.
    local i
    for i in "${!keys[@]}"; do
        [ "${old_values[i]}" != "${values[i]}" ] || continue
        write_key "${files[i]}" "${groups[i]}" "${keys[i]}" "${values[i]}" || return 1
    done
    if [ -z "$previous_gui_scheme" ]; then
        plasma-apply-colorscheme "$scheme" || return 1
    fi
    sync_renderer_accent "$mode" reapply >/dev/null || return 1
    [ "$old_plasma" = "$plasma" ] || plasma-apply-desktoptheme "$plasma" || return 1
    sync_mode_state_and_apps "$mode"
    notify_appearance
}
if ! apply_mode; then
    echo "Appearance switch failed; attempting to restore previous appearance settings." >&2
    restored=true
    if [ "$old_scheme" != "$missing" ]; then
        plasma-apply-colorscheme "$old_scheme" || restored=false
    else
        write_key kdeglobals General ColorScheme "$missing" || true
        restored=false
    fi
    if [ "$old_plasma" != "$missing" ]; then
        plasma-apply-desktoptheme "$old_plasma" || restored=false
    else
        write_key plasmarc Theme name "$missing" || true
        restored=false
    fi
    # Restore the previous renderer's accent before restoring widgetStyle,
    # for the same reason that the normal switch stages its destination.
    case "$old_scheme:${old_values[0],,}:${old_values[3]}" in
        WindowsModernDark:kvantum-dark:Windows-modern)
            sync_renderer_accent dark reapply >/dev/null || restored=false ;;
        WindowsModernLight:kvantum:Windows-modern)
            sync_renderer_accent light reapply >/dev/null || restored=false ;;
        WindowsModernDark:kvantum:*|WindowsModernDark:kvantum-dark:*|WindowsModernLight:kvantum:*|WindowsModernLight:kvantum-dark:*) ;;
        WindowsModernDark:*)
            sync_renderer_accent dark reapply >/dev/null || restored=false ;;
        WindowsModernLight:*)
            sync_renderer_accent light reapply >/dev/null || restored=false ;;
    esac
    for i in "${!keys[@]}"; do
        write_key "${files[i]}" "${groups[i]}" "${keys[i]}" "${old_values[i]}" || restored=false
    done
    notify_appearance || restored=false
    [ "$restored" = true ] || echo "Some appearance settings could not be restored; reselect the desired mode." >&2
    exit 1
fi
# The tray also observes subsequent native image-load notifications.
# Request a refresh once now in case the image stayed the same.
sync_appearance || echo "Appearance switched; accent or material refresh incomplete." >&2
printf 'Windows Modern appearance: %s\n' "$mode"
