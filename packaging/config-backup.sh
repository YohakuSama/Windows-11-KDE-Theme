#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  config-backup.sh — snapshots of the Plasma settings Windows Modern
#  changes, so they can be put back (issue #7). Sourced by install.sh
#  and uninstall.sh.
#
#  ~/.local/share/windows-modern/backups/<YYYY-MM-DDTHH-MM-SS>/
#      manifest.json       when, why, versions, which files existed
#      config/...          copies, relative to ~/.config
#      data/...            copies, relative to ~/.local/share
#
#  install.sh takes one before it changes anything; a snapshot equal to
#  the previous one is dropped. The first one ever is kept for good, plus
#  the newest five. Restoring takes a snapshot of the current state first,
#  so a restore can itself be undone.
# ───────────────────────────────────────────────────────────────────

WM_BACKUPS="${WM_BACKUPS:-$HOME/.local/share/windows-modern/backups}"
WM_BACKUP_KEEP=5

# Everything the installer or plasma-apply-lookandfeel may write.
WM_BACKUP_CONFIG=(
    kdeglobals kdedefaults kwinrc kscreenlockerrc plasmarc plasmashellrc kcmicons kxkbrc systemsettingsrc
    plasma-org.kde.plasma.desktop-appletsrc kcminputrc ksplashrc
    kglobalshortcutsrc Kvantum/kvantum.kvconfig Kvantum/Windows-modern gtk-3.0/settings.ini
    gtk-4.0/settings.ini xsettingsd/xsettingsd.conf mimeapps.list
    plasmanotifyrc plasma_workspace.notifyrc spectaclerc dolphinrc konsolerc konsolestaterc
    fontconfig/conf.d/25-windows-modern-typography.conf
    environment.d/25-windows-modern-typography.conf environment.d/90-windows-modern-plugins.conf
)
WM_BACKUP_DATA=(kxmlgui5/dolphin/dolphinui.rc kxmlgui5/konsole/konsoleui.rc kxmlgui5/konsole/sessionui.rc
    konsole/WindowsModern.profile konsole/WindowsModern-tabs.css
    windows-modern/backup/app-appearance.json
    color-schemes/WindowsModernDark.colors color-schemes/WindowsModernLight.colors
    aurorae/themes/windows-modern-dark-aurorae aurorae/themes/windows-modern-light-aurorae
    plasma/desktoptheme/Windows-modern-dark plasma/desktoptheme/Windows-modern-light
    plasma/shells/org.kde.plasma.desktop applications/windowsmodern-screenshot.desktop)

_wm_config_home() { echo "${XDG_CONFIG_HOME:-$HOME/.config}"; }
_wm_data_home() { echo "${XDG_DATA_HOME:-$HOME/.local/share}"; }

# The live path for a manifest entry ("config/kwinrc"), only for entries on
# the lists above: a damaged manifest can never point a restore elsewhere.
_wm_target() {
    local f
    for f in "${WM_BACKUP_CONFIG[@]}"; do
        [ "$1" = "config/$f" ] && { echo "$(_wm_config_home)/$f"; return 0; }
    done
    for f in "${WM_BACKUP_DATA[@]}"; do
        [ "$1" = "data/$f" ] && { echo "$(_wm_data_home)/$f"; return 0; }
    done
    return 1
}

# Snapshot ids, oldest first.
wm_backup_ids() {
    [ -d "$WM_BACKUPS" ] || return 0
    find "$WM_BACKUPS" -mindepth 1 -maxdepth 1 -type d -name '20*' -printf '%f\n' | sort
}

# One checksum over a snapshot's copies, to spot an unchanged state.
_wm_backup_digest() {
    (cd "$1" && find config data -type f 2>/dev/null | sort | xargs -r -d '\n' sha256sum | sha256sum | cut -d' ' -f1)
}

_wm_json_string() {
    local s="${1//\\/\\\\}"
    s="${s//\"/\\\"}"
    printf '"%s"' "$s"
}

# Were Windows Modern settings already in place? (then this is not a
# "before Windows Modern" snapshot, even if it is the first one)
_wm_already_applied() {
    grep -qs "windowsmodern\|WindowsModern\|Windows-modern" \
        "$(_wm_config_home)/kdeglobals" "$(_wm_config_home)/kdedefaults/kdeglobals" \
        "$(_wm_config_home)/plasma-org.kde.plasma.desktop-appletsrc"
}

# snapshot_configs REASON [PROTECTED_ID] — prints the snapshot id (or the unchanged one).
snapshot_configs() {
    local reason="${1:-}" protected_id="${2:-}" id dir prev first=true already=false
    [ "${UID:-$(id -u)}" -eq 0 ] && return 0
    mkdir -p "$WM_BACKUPS" || return 1
    [ -n "$(wm_backup_ids)" ] && first=false
    _wm_already_applied && already=true
    id="$(date +%Y-%m-%dT%H-%M-%S)"
    while [ -e "$WM_BACKUPS/$id" ]; do sleep 1; id="$(date +%Y-%m-%dT%H-%M-%S)"; done
    dir="$WM_BACKUPS/$id"
    mkdir -p "$dir/config" "$dir/data" || return 1

    local present=() absent=() f
    for f in "${WM_BACKUP_CONFIG[@]}"; do
        if [ -e "$(_wm_config_home)/$f" ]; then
            if ! (cd "$(_wm_config_home)" && cp -a --parents "$f" "$dir/config/"); then
                rm -rf "$dir"
                return 1
            fi
            present+=("config/$f")
        else
            absent+=("config/$f")
        fi
    done
    for f in "${WM_BACKUP_DATA[@]}"; do
        if [ -e "$(_wm_data_home)/$f" ]; then
            if ! (cd "$(_wm_data_home)" && cp -a --parents "$f" "$dir/data/"); then
                rm -rf "$dir"
                return 1
            fi
            present+=("data/$f")
        else
            absent+=("data/$f")
        fi
    done

    prev="$(wm_backup_ids | grep -vx "$id" | tail -1)" || true   # none yet: grep fails
    if [ -n "$prev" ] && [ "$(_wm_backup_digest "$dir")" = "$(_wm_backup_digest "$WM_BACKUPS/$prev")" ]; then
        rm -rf "$dir"
        echo "$prev"
        return 0
    fi

    local version plasma list_present list_absent
    if [ -n "${WM_PACKAGE_VERSION:-}" ]; then
        version="$WM_PACKAGE_VERSION"
    elif [ -f "/usr/share/windows-modern/VERSION" ]; then
        version="$(tr -d '[:space:]' < /usr/share/windows-modern/VERSION)"
    else
        version="$(git -C "${SRC_DIR:-.}" describe --tags --always 2>/dev/null || echo unknown)"
    fi
    plasma="$(plasmashell --version 2>/dev/null | awk '{print $2}')"
    list_present="$(for f in "${present[@]}"; do _wm_json_string "$f"; echo; done | paste -sd, -)"
    list_absent="$(for f in "${absent[@]}"; do _wm_json_string "$f"; echo; done | paste -sd, -)"
    cat > "$dir/manifest.json" <<EOF || { rm -rf "$dir"; return 1; }
{
  "id": $(_wm_json_string "$id"),
  "created": $(_wm_json_string "$(date --iso-8601=seconds)"),
  "reason": $(_wm_json_string "$reason"),
  "windowsModern": $(_wm_json_string "$version"),
  "plasma": $(_wm_json_string "${plasma:-unknown}"),
  "first": $first,
  "windowsModernAlreadyApplied": $already,
  "files": [$list_present],
  "absent": [$list_absent]
}
EOF
    chmod -R a-w "$dir/config" "$dir/data" 2>/dev/null || true
    _wm_prune_backups "$protected_id"
    echo "$id"
}

# Keep the first snapshot ever and the newest WM_BACKUP_KEEP.
_wm_prune_backups() {
    local ids=() i protected_id="${1:-}"
    mapfile -t ids < <(wm_backup_ids)
    [ "${#ids[@]}" -gt $((WM_BACKUP_KEEP + 1)) ] || return 0
    for ((i = 1; i < ${#ids[@]} - WM_BACKUP_KEEP; i++)); do
        [ "${ids[$i]}" != "$protected_id" ] || continue
        chmod -R u+w "$WM_BACKUPS/${ids[$i]}" 2>/dev/null || true
        rm -rf "${WM_BACKUPS:?}/${ids[$i]}"
    done
}

_wm_manifest_value() {   # FILE KEY → true/false/string (no nesting needed)
    sed -n "s/^  \"$2\": \"\{0,1\}\([^\",]*\)\"\{0,1\},\{0,1\}$/\1/p" "$1" | head -1
}

# The snapshot taken before Windows Modern ever changed anything, if any.
wm_backup_original() {
    local first
    first="$(wm_backup_ids | head -1)"
    [ -n "$first" ] || return 1
    [ "$(_wm_manifest_value "$WM_BACKUPS/$first/manifest.json" windowsModernAlreadyApplied)" = "false" ] || return 1
    echo "$first"
}

list_backups() {
    local id m original
    original="$(wm_backup_original || true)"
    if [ -z "$(wm_backup_ids)" ]; then
        echo "No backups yet ($WM_BACKUPS)."
        return 0
    fi
    echo "Backups in $WM_BACKUPS (oldest first):"
    for id in $(wm_backup_ids); do
        m="$WM_BACKUPS/$id/manifest.json"
        printf '  %s  %s%s\n' "$id" "$(_wm_manifest_value "$m" reason)" \
            "$([ "$id" = "$original" ] && echo '  [before Windows Modern]')"
    done
}

# Read the same validated restore plan both before cleanup and before copying.
# Older manifests may omit keys added to the allowlists later.
_wm_restore_plan() {
    local dir="$WM_BACKUPS/$1" f
    local -a allowed=()
    for f in "${WM_BACKUP_CONFIG[@]}"; do allowed+=("config/$f"); done
    for f in "${WM_BACKUP_DATA[@]}"; do allowed+=("data/$f"); done
    python3 -I - "$dir" "${allowed[@]}" <<'PY_MANIFEST'
import json
import sys
from pathlib import Path

directory = Path(sys.argv[1])
allowed = set(sys.argv[2:])
try:
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("manifest must be an object")
    seen = set()
    plan = []
    for key in ("files", "absent"):
        entries = manifest.get(key)
        if not isinstance(entries, list):
            raise ValueError(f"{key} must be a list")
        for entry in entries:
            if not isinstance(entry, str) or entry not in allowed:
                raise ValueError(f"unsupported entry in {key}: {entry!r}")
            if entry in seen:
                raise ValueError(f"duplicate entry: {entry}")
            seen.add(entry)
            if key == "files" and not (directory / entry).exists():
                raise ValueError(f"missing backup file: {entry}")
            plan.append(f"{key}\t{entry}")
except (OSError, ValueError) as error:
    sys.exit(f"Invalid backup {directory.name}: {error}")
print("\n".join(plan))
PY_MANIFEST
}

# Resolve the requested snapshot without changing the live desktop.
_wm_resolve_restore_id() {
    local id="${1:-}"
    if [ -z "$id" ]; then
        id="$(wm_backup_original)" || { echo "No snapshot from before Windows Modern; pick one: ./uninstall.sh --list-backups" >&2; return 1; }
    fi
    if [[ ! "$id" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}-[0-9]{2}-[0-9]{2}$ ]] ||
       [ ! -f "$WM_BACKUPS/$id/manifest.json" ]; then
        echo "No such backup: $id" >&2
        return 1
    fi
    printf '%s\n' "$id"
}

# Entry points that stop Plasma or clean overlays must preflight first.
wm_restore_id() {
    local id
    id="$(_wm_resolve_restore_id "${1:-}")" || return 1
    _wm_restore_plan "$id" >/dev/null || return 1
    printf '%s\n' "$id"
}

# restore_backup_snapshot [ID] [UNDO_ID] — default: the original snapshot.
restore_backup_snapshot() {
    local id dir f kind plan undo="${2:-}"
    id="$(_wm_resolve_restore_id "${1:-}")" || return 1
    dir="$WM_BACKUPS/$id"
    plan="$(_wm_restore_plan "$id")" || return 1

    if [ -z "$undo" ]; then
        undo="$(snapshot_configs "before restoring $id" "$id")" || return 1
    fi
    echo "Current settings saved as $undo (restore it to undo)."

    # Older snapshots contain kdeglobals but not the now-mutable scheme
    # files. Release the current Windows ramp before replacing its state,
    # otherwise a later theme activation can load a stale custom scheme.
    if ! grep -Fxq $'files\tdata/color-schemes/WindowsModernDark.colors' <<< "$plan" &&
       ! grep -Fxq $'absent\tdata/color-schemes/WindowsModernDark.colors' <<< "$plan" &&
       command -v kreadconfig6 >/dev/null &&
       [ -n "$(kreadconfig6 --file kdeglobals --group WindowsModernAccent --key Palette)" ]; then
        local switch
        switch="$(dirname -- "${BASH_SOURCE[0]}")/theme/switch-mode.sh"
        [ -f "$switch" ] || switch="/usr/share/plasma/look-and-feel/org.kde.windowsmodern.dark/contents/scripts/switch-mode.sh"
        if [ -f "$switch" ]; then
            if ! bash "$switch" --native-accent; then
                echo "Cannot restore an older snapshot while the Windows accent ramp is active." >&2
                return 1
            fi
        elif command -v kwriteconfig6 >/dev/null; then
            kwriteconfig6 --notify --file kdeglobals --group WindowsModernAccent --key Palette --delete 2>/dev/null || true
        fi
    fi

    # Plasma rewrites its panel files when it quits: stop it first.
    local shell_unit=false
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        if ! systemctl --user stop plasma-plasmashell.service; then
            echo "Cannot stop Plasma; restore aborted." >&2
            return 1
        fi
        shell_unit=true
    fi

    local target stage restore_failed=false
    while IFS=$'\t' read -r kind f; do
        [ -n "$f" ] || continue
        if ! target="$(_wm_target "$f")"; then
            restore_failed=true
            break
        fi
        if [ "$kind" = files ]; then
            # Copy first, on the destination filesystem, so a failed copy
            # cannot delete the existing configuration.
            if ! mkdir -p "$(dirname "$target")" ||
               ! stage="$(mktemp -d "$(dirname "$target")/.wm-restore.XXXXXXXX")"; then
                restore_failed=true
                break
            fi
            if ! cp -a "$dir/$f" "$stage/payload" ||
               ! chmod -R u+w "$stage/payload" ||
               ! rm -rf "$target" ||
               ! mv -- "$stage/payload" "$target"; then
                chmod -R u+w "$stage" 2>/dev/null || true
                rm -rf "$stage" || true
                restore_failed=true
                break
            fi
            rmdir "$stage" || true
        else
            # Files absent in the target are recoverable from the undo snapshot.
            if ! rm -rf "$target"; then
                restore_failed=true
                break
            fi
        fi
    done <<< "$plan"

    if [ "$shell_unit" = true ] && ! systemctl --user start plasma-plasmashell.service; then
        restore_failed=true
    fi
    if [ "$restore_failed" = true ]; then
        echo "Restore of $id did not complete; undo snapshot: $undo" >&2
        return 1
    fi
    if command -v kreadconfig6 >/dev/null 2>&1 && command -v kwriteconfig6 >/dev/null 2>&1; then
        restored_sound_theme="$(kreadconfig6 --file kdeglobals --group Sounds --key Theme --default ocean 2>/dev/null || echo ocean)"
        kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$restored_sound_theme" 2>/dev/null || true
    fi
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
    echo "Restored $id. Log out and back in to finish (shortcuts, fonts, GTK apps)."
}
