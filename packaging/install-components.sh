#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Consolidated in-process component installers for ./install.sh.
# Sourced once by install.sh after install-lib.sh — eliminates 16 redundant
# subshell forks and repeated install-lib.sh initializations during ./install.sh all.

_wm_install_qml_applet() {
    local id="$1" label="$2"
    local src="$SRC_DIR/plasma/applets/$id"
    [ -d "$src" ] || { warn "$label not found — skipping."; return 1; }
    info "Installing $label applet..."
    ensure_dir "$APPLETS_DIR"
    rm -rf "${APPLETS_DIR:?}/$id"
    cp -r "$src" "$APPLETS_DIR/"
    info "$label installed."
    is_batch && return 0
    command -v kbuildsycoca6 &>/dev/null && kbuildsycoca6 2>/dev/null || true
    if pgrep -x plasmashell >/dev/null 2>&1; then
        restart_plasmashell
    else
        warn "Plasma Shell not running — $label will load on next session."
    fi
}

_wm_install_cpp_applet() {
    local comp="$1" id="$2" label="$3" old_pattern="$4" extra_sed="${5:-}"
    local dir="$SRC_DIR/plasma/applets/$id"
    [ -f "$dir/CMakeLists.txt" ] || { warn "$label source not found — skipping."; return 1; }
    info "Installing $label (C++)..."
    if ! install_native_cpp_plugin "$comp" "$id" plasma/applets; then
        err "$label build failed — missing build dependencies or compiler."
        return 1
    fi
    rm -rf "$HOME/.local/share/plasma/plasmoids/$id" 2>/dev/null || true
    if [ "$comp" = icontasks ]; then
        rm -rf "$HOME/.local/share/plasma/plasmoids/org.kde.plasma.icontasks" 2>/dev/null || true
        rm -f "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" \
              "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so" 2>/dev/null || true
    fi
    if [ "$UID" -ne 0 ]; then
        local layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
        if [ -f "$layout_file" ]; then
            ! is_batch && stop_plasmashell
            if [ -n "$extra_sed" ]; then
                sed -i -e "s/^plugin=${old_pattern}\$/plugin=${id}/" -e "$extra_sed" "$layout_file"
            else
                sed -i -e "s/^plugin=${old_pattern}\$/plugin=${id}/" "$layout_file"
            fi
            ! is_batch && restart_plasmashell
        fi
    fi
    step "$label installed ($id)"
}

wm_install_deps() {
    if ! command -v python3 &>/dev/null; then
        warn "python3 not found — attempting bootstrap install first..."
        install_packages python3 || { err "python3 could not be installed."; return 1; }
    fi
    local runtime_pkgs=() build_pkgs=()
    mapfile -t runtime_pkgs < <(python3 -I "$SRC_DIR/scripts/distro-map.py" print-deps --section runtime 2>/dev/null || true)
    mapfile -t build_pkgs < <(python3 -I "$SRC_DIR/scripts/distro-map.py" print-deps --section build 2>/dev/null || true)
    if [ "${#runtime_pkgs[@]}" -eq 0 ]; then
        warn "Unknown package manager or distro: install Kvantum, Python 3 (Pillow, FontTools, PyGObject), and KF6/Plasma6/KWin6 C++ build headers."
        return 0
    fi
    if prebuilt_available; then
        info "Dependencies (runtime only; verified prebuilt C++ plugins matched)..."
        install_packages "${runtime_pkgs[@]}" || { err "Required runtime dependencies could not be installed."; return 1; }
    else
        info "Dependencies (runtime + C++ plugin build headers)..."
        install_packages "${runtime_pkgs[@]}" "${build_pkgs[@]}" || { err "Required runtime or build dependencies could not be installed."; return 1; }
    fi
}

wm_install_showdesk()     { _wm_install_qml_applet org.kde.windowsmodern.showdesktop "Show Desktop"; }
wm_install_digitalclock() { _wm_install_qml_applet org.kde.windowsmodern.digitalclock "Digital Clock (Windows Modern)"; }

wm_install_startmenu() {
    local src="$SRC_DIR/plasma/applets/org.kde.windowsmodern.startmenu"
    [ -d "$src" ] || { warn "Start Menu not found — skipping."; return 1; }
    info "Installing Start Menu applet..."
    if command -v kpackagetool6 &>/dev/null; then
        if kpackagetool6 --list --type Plasma/Applet 2>/dev/null | grep -q "org.kde.windowsmodern.startmenu"; then
            step "Upgrading existing package"
            kpackagetool6 --upgrade "$src" --type Plasma/Applet
        else
            step "Installing new package"
            kpackagetool6 --install "$src" --type Plasma/Applet
        fi
    else
        ensure_dir "$APPLETS_DIR"
        rm -rf "$APPLETS_DIR/org.kde.windowsmodern.startmenu"
        cp -r "$src" "$APPLETS_DIR/"
    fi
    info "Start Menu installed."
    is_batch && return 0
    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        warn "Plasma Shell not running — Start Menu will load on next session."
        return 0
    fi
    restart_plasmashell
}

wm_install_taskbarbuttons() {
    local ids=(org.kde.windowsmodern.search org.kde.windowsmodern.taskview) id src
    info "Installing the Search and Task View taskbar buttons..."
    ensure_dir "$APPLETS_DIR"
    for id in "${ids[@]}"; do
        src="$SRC_DIR/plasma/applets/$id"
        [ -d "$src" ] || { err "$id not found."; return 1; }
        rm -rf "${APPLETS_DIR:?}/$id"
        cp -r "$src" "$APPLETS_DIR/"
        step "$id"
    done
    is_batch && return 0
    command -v kbuildsycoca6 &>/dev/null && kbuildsycoca6 2>/dev/null || true
    local appletsrc="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" in_use=0
    for id in "${ids[@]}"; do
        [ -f "$appletsrc" ] && grep -qx "plugin=$id" "$appletsrc" && in_use=1
    done
    [ "$in_use" -eq 1 ] && pgrep -x plasmashell >/dev/null 2>&1 && restart_plasmashell
}

wm_install_systray() {
    _wm_install_cpp_applet systemtray org.kde.windowsmodern.systemtray "System Tray" 'org\.kde\.plasma\.systemtray'
}

wm_install_icontasks() {
    _wm_install_cpp_applet icontasks org.kde.windowsmodern.icontasks "Icon Tasks" \
        'org\.kde\.plasma\.icontasks' '/\[Containments\]\[.*\]\[Applets\]/,/\[/s/^plugin=metadata$/plugin=org.kde.windowsmodern.icontasks/'
}

wm_install_contextmenu() {
    local dir="$SRC_DIR/plasma/containmentactions/org.kde.windowsmodern.contextmenu"
    [ -f "$dir/CMakeLists.txt" ] || { warn "Desktop Context Menu source not found — skipping."; return 1; }
    info "Installing Desktop Context Menu (C++)..."
    if ! install_native_cpp_plugin contextmenu org.kde.windowsmodern.contextmenu plasma/containmentactions; then
        warn "Desktop Context Menu build skipped (missing KF6/Plasma dev headers) — keeping stock menu."
        return 1
    fi
    if [ "$UID" -ne 0 ] && command -v kwriteconfig6 &>/dev/null; then
        local layout_file="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
        local defaults_file="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop/contents/defaults"
        ! is_batch && stop_plasmashell
        python3 "$SRC_DIR/scripts/desktop-contextmenu.py" --layout "$layout_file" --defaults "$defaults_file" \
            || warn "Could not bind Desktop right-click to Windows 11 menu."
        ! is_batch && restart_plasmashell
    fi
    step "Desktop Context Menu installed"
}

wm_install_alttab() {
    local src="$SRC_DIR/plasma/windowswitcher/$ALT_TAB_LAYOUT"
    [ -d "$src" ] || { err "Window switcher source not found at $src"; return 1; }
    info "Installing Windows Modern Alt+Tab switcher..."
    ensure_dir "$TABBOX_DIR"
    local updating=false current stale
    [ -d "$TABBOX_DIR/$ALT_TAB_LAYOUT" ] && updating=true
    rm -rf "${TABBOX_DIR:?}/${ALT_TAB_LAYOUT:?}"
    cp -r "$src" "$TABBOX_DIR/"
    step "Installed to $TABBOX_DIR/$ALT_TAB_LAYOUT"
    current="$(kreadconfig6 --file kwinrc --group TabBox --key LayoutName 2>/dev/null || true)"
    for stale in "$TABBOX_DIR/$ALT_TAB_LAYOUT".e2e*; do
        [ -d "$stale" ] && [ "$(basename "$stale")" != "$current" ] && rm -rf "$stale"
    done
    is_batch && return 0
    post_kwin_alt_tab_switcher
    info "Done. Press Alt+Tab to try it."
    [ "$updating" = true ] && warn "Updated an existing install: if Alt+Tab still shows the old version, log out and back in."
}

wm_install_layout() {
    local src="$SRC_DIR/plasma/layout-templates/org.kde.windowsmodern.panel"
    [ -d "$src" ] || { err "Panel layout not found."; return 1; }
    info "Installing panel layout template..."
    ensure_dir "$LAYOUT_DIR"
    rm -rf "$LAYOUT_DIR/org.kde.windowsmodern.panel"
    cp -r "$src" "$LAYOUT_DIR/"
    command -v kbuildsycoca6 &>/dev/null && kbuildsycoca6 2>/dev/null || true
    info "Panel layout installed."
    if [ "$UID" -ne 0 ] && command -v kwriteconfig6 &>/dev/null; then
        python3 "$SRC_DIR/scripts/keyboard-labels.py" || warn "Could not set keyboard layout labels."
    fi
}

wm_install_lookfeel() {
    info "Installing the Windows 11 global theme..."
    ensure_dir "$LOOKFEEL_DIR"
    local appearance_stage; appearance_stage="$(mktemp -d)"
    if ! python3 "$SRC_DIR/scripts/theme/appearance-packages.py" "$appearance_stage" --component lookfeel; then
        rm -rf "$appearance_stage"; return 1
    fi
    rm -rf "$LOOKFEEL_DIR/org.kde.windowsmodern.dark" "$LOOKFEEL_DIR/org.kde.windowsmodern.light"
    cp -r "$appearance_stage/org.kde.windowsmodern.dark" "$LOOKFEEL_DIR/"
    rm -rf "$appearance_stage"
    [ "$UID" -ne 0 ] && bash "$SRC_DIR/scripts/theme/switch-mode.sh" --migrate
    refresh_lookfeel_preview_cache "$LOOKFEEL_DIR/org.kde.windowsmodern.dark"
    install_cursor_theme || return 1
    ! is_batch && [ "$UID" -ne 0 ] && command -v kbuildsycoca6 &>/dev/null && { kbuildsycoca6 2>/dev/null || true; }
    info "Global themes installed."
    is_batch && return 0
    if [ "$UID" -eq 0 ] || ! command -v plasma-apply-lookandfeel &>/dev/null || ! is_interactive; then
        info "Theme files are in place. Apply org.kde.windowsmodern.dark via System Settings or plasma-apply-lookandfeel."
        return 0
    fi
    local variant theme
    variant="$(ask_theme_variant)"
    theme="$(lookfeel_id "$variant")"
    apply_lookandfeel "$theme" reset native
    apply_appearance_mode "$variant"
    sleep 1
    restart_plasmashell
    bash "$SRC_DIR/scripts/set-wallpaper.sh" || return 1
}

wm_install_themes() {
    info "Installing themes..."
    local appearance_stage mode package name stage current_cursor
    appearance_stage="$(mktemp -d)"
    trap 'rm -rf -- "$appearance_stage"' RETURN
    python3 "$SRC_DIR/scripts/theme/appearance-packages.py" "$appearance_stage" --component themes

    step "Window decorations (Aurorae)"
    ensure_dir "$AURORAE_DIR"
    rm -rf "$AURORAE_DIR/Windows-modern"* "$AURORAE_DIR/__aurorae__svg__windows-modern"*
    for mode in dark light; do
        package="windows-modern-$mode-aurorae"
        rm -rf "${AURORAE_DIR:?}/$package"
        cp -r "$appearance_stage/aurorae/$package" "$AURORAE_DIR/"
    done

    if install_native_cpp_plugin roundedcorners kwin_effect_windowsmodern_corners kwin/effects/plugins --hash-so; then
        step "Window rounded corners (KWin compositor effect)"
    elif [ "${WM_REQUIRE_FULL:-0}" -eq 1 ]; then
        err "Rounded corners effect could not be installed."; return 1
    else
        warn "KWin development headers unavailable — keeping Aurorae top corners + shadow fallback."
    fi

    (
        lock_appearance_writes || exit 1
        step "Color schemes & Kvantum themes"
        ensure_dir "$SCHEMES_DIR" "$KVANTUM_DIR"
        rm -f "$SCHEMES_DIR/WindowsModern"*.colors
        cp -- "$appearance_stage/color-schemes/"*.colors "$SCHEMES_DIR/"
        rm -rf "$KVANTUM_DIR/Windows-modern"*
        cp -r "$appearance_stage/Kvantum/Windows-modern" "$KVANTUM_DIR/"
    )
    [ -f "$TRANSPARENCY_OFF_FILE" ] && kvantum_transparency false

    if [ "$UID" -ne 0 ]; then
        if command -v kwriteconfig6 &>/dev/null; then
            kwriteconfig6 --file Kvantum/kvantum.kvconfig --group General --key theme Windows-modern
        else
            ensure_dir "$HOME/.config/Kvantum"
            printf '[General]\ntheme=Windows-modern\n' > "$HOME/.config/Kvantum/kvantum.kvconfig"
        fi
        rm -f "$HOME/.config/kvantum.kvconfig"
    fi

    step "Plasma desktop themes"
    ensure_dir "$PLASMA_DIR"
    for mode in dark light; do
        rm -rf "$PLASMA_DIR/Windows-modern-$mode"
        cp -r "$appearance_stage/desktoptheme/Windows-modern-$mode" "$PLASMA_DIR/"
    done

    install_cursor_theme || return 1
    install_native_shell_assets || return 1

    step "Wallpapers (Windows 11 26H2 Bloom & Lock)"
    ensure_dir "$WALLPAPER_DIR"
    [ -f "$NATIVE_ASSETS_DIR/manifest.json" ] && [ -d "$NATIVE_ASSETS_DIR/wallpapers/Windows-modern" ] || {
        err "Missing verified Windows 11 26H2 wallpaper packages in $NATIVE_ASSETS_DIR."; return 1
    }
    for package in "$NATIVE_ASSETS_DIR/wallpapers/"Windows-modern*; do
        [[ -d "$package" && -f "$package/metadata.json" ]] || continue
        name="$(basename "$package")"
        python3 -I "$SRC_DIR/scripts/check-native-wallpaper.py" "$NATIVE_ASSETS_DIR" "$package" "$name" || return 1
        stage="$(mktemp -d "$WALLPAPER_DIR/.windows-modern-wallpaper.XXXXXX")"
        if ! cp -a "$package" "$stage/new" ||
            ! python3 -I "$SRC_DIR/scripts/check-native-wallpaper.py" "$NATIVE_ASSETS_DIR" "$stage/new" "$name"; then
            rm -rf "$stage"; return 1
        fi
        [ -e "$WALLPAPER_DIR/$name" ] || [ -L "$WALLPAPER_DIR/$name" ] && mv "$WALLPAPER_DIR/$name" "$stage/previous"
        if ! mv "$stage/new" "$WALLPAPER_DIR/$name"; then
            [ -e "$stage/previous" ] && mv "$stage/previous" "$WALLPAPER_DIR/$name"
            rm -rf "$stage"; return 1
        fi
        rm -rf "$stage"
    done
    purge_plasma_svg_and_icon_caches

    if [ "$UID" -ne 0 ]; then
        if [ -f "$TRANSPARENCY_OFF_FILE" ]; then
            apply_window_materials false || warn "Neutral window material update incomplete."
            apply_popup_materials false
        else
            apply_window_materials true || warn "Optional wallpaper tint update incomplete."
        fi
    fi
    info "Themes installed."
    if ! is_batch && [ "$UID" -ne 0 ]; then
        mode=dark
        command -v kreadconfig6 &>/dev/null && [ "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" = WindowsModernLight ] && mode=light
        apply_kvantum_engine "$mode"
        command -v plasma-apply-desktoptheme &>/dev/null && { plasma-apply-desktoptheme "Windows-modern-$mode" 2>/dev/null || true; }
        if cursor_assets_valid "$ICONS_DIR/$NATIVE_CURSOR_THEME" && command -v kwriteconfig6 &>/dev/null; then
            current_cursor="$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme 2>/dev/null || true)"
            case "$current_cursor" in ""|"Bibata-Modern-Ice"|"$NATIVE_CURSOR_THEME")
                kwriteconfig6 --notify --file kcminputrc --group Mouse --key cursorTheme "$NATIVE_CURSOR_THEME" ;;
            esac
        fi
        bash "$SRC_DIR/scripts/set-wallpaper.sh" || return 1
        bash "$SRC_DIR/scripts/theme/switch-mode.sh" --sync-accent || warn "Kvantum accent synchronization incomplete."
    fi
}

wm_install_icons() {
    local dark_meta="$SRC_DIR/icons/windows-modern" light_meta="$SRC_DIR/icons/windows-modern-light"
    local theme_dir="$ICONS_DIR/windows-modern" light_dir="$ICONS_DIR/windows-modern-light"
    [ -f "$dark_meta/index.theme" ] && [ -f "$light_meta/index.theme" ] || { err "Icon theme metadata missing"; return 1; }
    ensure_native_assets || return 1
    python3 -I "$SRC_DIR/scripts/check-native-icon-import.py" --check-light \
        "$NATIVE_ASSETS_DIR" "$SRC_DIR/scripts/native-assets-map.json" || return 1
    info "Installing Windows 11 26H2 icon pack (windows-modern + windows-modern-light)..."
    ensure_dir "$ICONS_DIR"
    local stage; stage="$(mktemp -d "$ICONS_DIR/.windows-modern-icons.XXXXXX")"
    trap 'rm -rf -- "$stage"' RETURN
    cp -a "$dark_meta" "$stage/windows-modern"
    cp -a --remove-destination "$NATIVE_ASSETS_DIR/icons/." "$stage/windows-modern/"
    cp -a "$light_meta" "$stage/windows-modern-light"
    cp -a --remove-destination "$NATIVE_ASSETS_DIR/icons-light/." "$stage/windows-modern-light/"
    rm -rf "$theme_dir" "$light_dir"
    mv "$stage/windows-modern" "$theme_dir"
    mv "$stage/windows-modern-light" "$light_dir"
    if [ "$UID" -eq 0 ]; then
        ensure_dir "/usr/share/windows-modern/native-assets"
        cp -f "$NATIVE_ASSETS_DIR/manifest.json" "/usr/share/windows-modern/native-assets/manifest.json"
        rm -rf "/usr/share/windows-modern/native-assets/icons"
        cp -a "$NATIVE_ASSETS_DIR/icons" "/usr/share/windows-modern/native-assets/icons"
    fi
    if command -v gtk-update-icon-cache &>/dev/null; then
        gtk-update-icon-cache -f "$theme_dir" &>/dev/null || true
        gtk-update-icon-cache -f "$light_dir" &>/dev/null || true
    fi
    purge_plasma_svg_and_icon_caches
    info "Icons installed (windows-modern + windows-modern-light)"
    if is_batch || [ "$UID" -eq 0 ] || ! command -v kwriteconfig6 &>/dev/null; then return 0; fi
    local active_theme="windows-modern" group
    command -v kreadconfig6 >/dev/null && [ "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" = WindowsModernLight ] && active_theme="windows-modern-light"
    kwriteconfig6 --file kdeglobals --group Icons --key Theme "$active_theme"
    kwriteconfig6 --file kcmicons --group Icons --key Theme "$active_theme"
    purge_plasma_svg_and_icon_caches
    command -v kbuildsycoca6 &>/dev/null && { kbuildsycoca6 --noincremental &>/dev/null || true; }
    if command -v busctl &>/dev/null; then
        busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 4 0 &>/dev/null || true
        for group in 0 1 2 3 4 5; do
            busctl --user emit /KIconLoader org.kde.KIconLoader iconChanged i "$group" &>/dev/null || true
        done
    fi
}

wm_install_shortcuts() {
    [ "$UID" -eq 0 ] && { warn "Shortcuts are per user — skipping as root."; return 0; }
    busctl --user status org.kde.kglobalaccel &>/dev/null || { warn "No Plasma session — run ./install.sh shortcuts after login."; return 0; }
    info "Installing Windows keyboard shortcuts..."
    local pkg id
    for pkg in "$SRC_DIR"/plasma/kwinscripts/*/; do
        id="$(basename "$pkg")"
        step "KWin script: $id"
        kpackagetool6 --type KWin/Script --upgrade "$pkg" &>/dev/null || kpackagetool6 --type KWin/Script --install "$pkg" >/dev/null
        kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" true
    done
    kwriteconfig6 --file kwinrc --group Plugins --key minimizeallEnabled true
    kwin_reconfigure
    sleep 2
    ensure_dir "$HOME/.local/share/applications"
    cp "$SRC_DIR/config/applications/windowsmodern-screenshot.desktop" "$HOME/.local/share/applications/"
    command -v kbuildsycoca6 &>/dev/null && { kbuildsycoca6 2>/dev/null || true; }
    python3 "$SRC_DIR/scripts/windows-shortcuts.py" apply --group shortcuts || warn "Some shortcuts could not be set."
    stop_plasmashell
    python3 "$SRC_DIR/scripts/windows-shortcuts.py" tray-apply || warn "Tray shortcuts not set."
    restart_plasmashell
    python3 "$SRC_DIR/scripts/windows-shortcuts.py" clipboard-apply || warn "Clipboard history shortcut could not be bound."
    python3 "$SRC_DIR/scripts/windows-shortcuts.py" run-apply || warn "Run shortcut could not be migrated."
    python3 "$SRC_DIR/scripts/windows-shortcuts.py" shell-extras-apply || warn "Win+X/Win+Z shortcuts could not be bound."
    info "Windows shortcuts installed."
}

wm_install_apps() {
    [ "$UID" -eq 0 ] && { warn "Apps are set up per user — skipping as root."; return 0; }
    local backup_dir="$HOME/.local/share/windows-modern/backup" haruna_desktop k
    local video_types=()
    ensure_dir "$backup_dir"
    info "Setting up apps..."
    install_packages haruna kwrite || warn "Haruna/KWrite not installed."
    haruna_desktop="$(ls /usr/share/applications/org.kde.haruna.desktop 2>/dev/null || true)"
    if [ -n "$haruna_desktop" ]; then
        [ -f "$backup_dir/mimeapps.list" ] || cp "$HOME/.config/mimeapps.list" "$backup_dir/mimeapps.list" 2>/dev/null || touch "$backup_dir/mimeapps.list.none"
        mapfile -t video_types < <(grep -m1 '^MimeType=' "$haruna_desktop" | cut -d= -f2 | tr ';' '\n' | grep '^video/')
        [ "${#video_types[@]}" -gt 0 ] && xdg-mime default org.kde.haruna.desktop "${video_types[@]}" 2>/dev/null
    fi
    if [ ! -f "$backup_dir/spectaclerc.General" ]; then
        for k in useReleaseToCapture autoSaveImage clipboardGroup; do
            echo "$k=$(kreadconfig6 --file spectaclerc --group General --key "$k")"
        done > "$backup_dir/spectaclerc.General"
    fi
    kwriteconfig6 --file spectaclerc --group General --key useReleaseToCapture true
    kwriteconfig6 --file spectaclerc --group General --key autoSaveImage true
    kwriteconfig6 --file spectaclerc --group General --key clipboardGroup PostScreenshotCopyImage
    python3 "$SRC_DIR/scripts/app-appearance.py" apply-menu || warn "Native application appearance update failed."
    if busctl --user status org.kde.kglobalaccel &>/dev/null; then
        python3 "$SRC_DIR/scripts/windows-shortcuts.py" apply --group apps || warn "Ctrl+Shift+Esc not set."
    fi
    info "Apps set up."
}

wm_install_sounds() {
    [ "$UID" -eq 0 ] && { err "Run the sound theme installer as your desktop user."; return 1; }
    ensure_native_assets || return 1
    local src_dark="$NATIVE_ASSETS_DIR/sounds/windows-modern" src_light="$NATIVE_ASSETS_DIR/sounds/windows-modern-light"
    [ -f "$src_dark/index.theme" ] && [ -f "$src_light/index.theme" ] || { err "Missing 26H2 sound themes."; return 1; }
    local sound_base="${XDG_DATA_HOME:-$HOME/.local/share}/sounds"
    local backup_dir="$HOME/.local/share/windows-modern/backup"
    local notifyrc="${XDG_CONFIG_HOME:-$HOME/.config}/plasma_workspace.notifyrc"
    ensure_dir "$sound_base"
    rm -rf "$sound_base/windows-modern" "$sound_base/windows-modern-light"
    cp -a "$src_dark" "$sound_base/windows-modern"
    cp -a "$src_light" "$sound_base/windows-modern-light"
    if command -v kwriteconfig6 >/dev/null && command -v kreadconfig6 >/dev/null; then
        ensure_dir "$backup_dir"
        [ -f "$backup_dir/sound-theme" ] || kreadconfig6 --file kdeglobals --group Sounds --key Theme --default ocean > "$backup_dir/sound-theme"
        local target="windows-modern"
        [ "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" = "WindowsModernLight" ] && target="windows-modern-light"
        kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$target"
        if [ ! -L "$notifyrc" ]; then
            if [ ! -f "$backup_dir/plasma_workspace.notifyrc" ] && [ ! -f "$backup_dir/plasma_workspace.notifyrc.none" ]; then
                [ -f "$notifyrc" ] && cp -a "$notifyrc" "$backup_dir/plasma_workspace.notifyrc" || : > "$backup_dir/plasma_workspace.notifyrc.none"
            fi
            [ -z "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action)" ] && \
                kwriteconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action Sound
            if [ -z "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action)" ]; then
                kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action "Popup|Sound"
                kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Sound "message-new-instant"
            fi
        fi
    fi
    info "Windows 11 26H2 sound theme installed."
}

wm_install_fonts() {
    [ "$UID" -eq 0 ] && { warn "Fonts are set up per user — skipping as root."; return 0; }
    local backup_dir="$HOME/.local/share/windows-modern/backup"
    local font_dir="$HOME/.local/share/fonts/windows-modern-26h2"
    ensure_dir "$backup_dir" "$font_dir"
    ensure_native_assets || return 1
    [ -d "$NATIVE_ASSETS_DIR/fonts" ] || { err "Missing verified Windows 11 26H2 fonts."; return 1; }
    info "Installing Windows 11 26H2 fonts..."
    rm -rf "$HOME/.local/share/fonts/selawik" "$HOME/.config/fontconfig/conf.d/60-windows-modern-segoe.conf" 2>/dev/null || true
    local f copied=0
    for f in "$NATIVE_ASSETS_DIR/fonts/"*.ttf; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        cp -f "$f" "$font_dir/"
        copied=1
    done
    [ "$copied" -eq 1 ] || { err "No TrueType fonts found."; return 1; }
    fc-cache -f "$font_dir" &>/dev/null || fc-cache -f &>/dev/null || true
    [ -n "$(fc-list "Segoe UI" family 2>/dev/null)" ] || { err "Segoe UI could not be registered with fontconfig."; return 1; }

    _wm_set_font_if_default() {
        local key="$1" value="$2"; shift 2
        local current family d
        current="$(kreadconfig6 --group General --key "$key")"
        family="${current%%,*}"
        [ "$family" = "${value%%,*}" ] && return 0
        for d in "" "$@"; do
            if [ "$family" = "$d" ]; then
                [ -f "$backup_dir/kdeglobals.$key" ] || echo "$current" > "$backup_dir/kdeglobals.$key"
                kwriteconfig6 --notify --group General --key "$key" "$value"
                step "Font ($key): ${value%%,*}"
                return 0
            fi
        done
    }
    _wm_set_font_if_default font "Segoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "Noto Sans" "Cantarell" "DejaVu Sans" "Selawik"
    [ -n "$(fc-list "Cascadia Mono" family 2>/dev/null)" ] && \
        _wm_set_font_if_default fixed "Cascadia Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "Noto Sans Mono" "Hack" "DejaVu Sans Mono" "Monospace" "Liberation Mono"

    ensure_dir "$HOME/.config/fontconfig/conf.d" "$HOME/.config/plasma-workspace/env" "$HOME/.config/environment.d"
    cat > "$HOME/.config/fontconfig/conf.d/25-windows-modern-typography.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <match target="pattern"><test name="weight" compare="not_eq"><const>regular</const></test><test name="style" compare="eq"><string>Regular</string></test><edit name="style" mode="delete"/></match>
  <match target="pattern"><test name="weight" compare="not_eq"><const>regular</const></test><test name="style" compare="eq"><string>Normal</string></test><edit name="style" mode="delete"/></match>
  <match target="pattern"><test name="slant" compare="not_eq"><const>roman</const></test><test name="style" compare="eq"><string>Regular</string></test><edit name="style" mode="delete"/></match>
  <match target="pattern"><test name="family"><string>Segoe UI</string></test><test name="lang" compare="contains"><string>ja</string></test><edit name="family" mode="append" binding="same"><string>Yu Gothic UI</string><string>Noto Sans CJK JP</string></edit></match>
  <match target="pattern"><test name="family"><string>Segoe UI</string></test><test name="lang" compare="contains"><string>ko</string></test><edit name="family" mode="append" binding="same"><string>Malgun Gothic</string><string>Noto Sans CJK KR</string></edit></match>
  <match target="pattern"><test name="family"><string>Segoe UI</string></test><test name="lang" compare="contains"><string>zh-tw</string></test><edit name="family" mode="append" binding="same"><string>Microsoft JhengHei UI</string><string>Noto Sans CJK TC</string></edit></match>
  <match target="pattern"><test name="family"><string>Segoe UI</string></test><test name="lang" compare="contains"><string>zh-hk</string></test><edit name="family" mode="append" binding="same"><string>Microsoft JhengHei UI</string><string>Noto Sans CJK HK</string><string>Noto Sans CJK TC</string></edit></match>
  <match target="pattern"><test name="family"><string>Segoe UI</string></test><edit name="family" mode="append" binding="same"><string>Microsoft YaHei UI</string><string>Microsoft YaHei</string><string>Noto Sans CJK SC</string><string>Noto Sans CJK TC</string><string>Noto Sans CJK JP</string><string>Noto Sans CJK KR</string></edit></match>
  <match target="pattern"><test name="family"><string>Segoe UI Variable</string></test><edit name="family" mode="append" binding="same"><string>Microsoft YaHei UI</string><string>Microsoft YaHei</string><string>Noto Sans CJK SC</string><string>Noto Sans CJK TC</string><string>Noto Sans CJK JP</string><string>Noto Sans CJK KR</string></edit></match>
</fontconfig>
EOF
    printf 'export QT_NO_SYNTHESIZED_BOLD=1\n' > "$HOME/.config/plasma-workspace/env/windows-modern-typography.sh"
    printf 'QT_NO_SYNTHESIZED_BOLD=1\n' > "$HOME/.config/environment.d/90-windows-modern-fonts.conf"
    command -v systemctl &>/dev/null && { systemctl --user set-environment QT_NO_SYNTHESIZED_BOLD=1 &>/dev/null || true; }

    local subpixel; subpixel="$(kreadconfig6 --group General --key XftSubPixel 2>/dev/null || true)"
    if [ -z "$subpixel" ] || [ "$subpixel" = "none" ]; then
        cat > "$HOME/.config/fontconfig/conf.d/20-windows-modern-greyscale.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig><match target="font"><edit name="rgba" mode="assign"><const>none</const></edit><edit name="lcdfilter" mode="assign"><const>lcdnone</const></edit></match></fontconfig>
EOF
        printf 'export QSG_DISTANCEFIELD_ANTIALIASING=gray\n' > "$HOME/.config/plasma-workspace/env/windows-modern-greyscale-text.sh"
    fi
    fc-cache &>/dev/null || true
    info "Fonts set up."
}
