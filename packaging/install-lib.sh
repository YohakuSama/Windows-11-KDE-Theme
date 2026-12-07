#!/usr/bin/env bash
# This is a library: its colors and *_DIR paths are used by the scripts that
# source it, so "assigned but unused" does not apply.
# shellcheck disable=SC2034
# ───────────────────────────────────────────────────────────────────
#  Shared library — sourced by all install-*.sh scripts
#
#  Provides install paths, logging, and reusable apply/reload helpers.
#  WM_BATCH=1 in the environment tells component scripts to install
#  files only — skip prompts, apply, and plasmashell restarts — because
#  the parent 'all' driver applies everything once at the end.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

# Only import the owner's local resources in their own session, never from
# an arbitrary user's directory during a system-wide root install.
NATIVE_ASSETS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/native-assets"
CURSOR_ASSETS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/cursor-assets"
SHELL_ASSETS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/windows-modern/shell-assets"

# Always resolve to this file's own location so SRC_DIR is correct no
# matter which script sources us (install.sh, uninstall.sh, or a
# component script invoked directly).
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

BOLD="\033[1m"; GREEN="\033[32m"; BLUE="\033[34m"; YELLOW="\033[33m"; RED="\033[31m"; CYAN="\033[36m"; RESET="\033[0m"
info()  { echo -e "${GREEN}==>${RESET} ${BOLD}$*${RESET}"; }
warn()  { echo -e "${YELLOW}==>${RESET} $*"; }
err()   { echo -e "${RED}==>${RESET} $*"; }
step()  { echo -e "${CYAN}  >>${RESET} $*"; }

wm_detect_lang() {
    local raw="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
    raw="${raw,,}"
    raw="${raw//-/_}"
    case "$raw" in
        zh_tw*|zh_hk*|zh_mo*|zh_hant*) echo "zh_TW" ;;
        zh*) echo "zh_CN" ;;
        ja*) echo "ja" ;;
        ko*) echo "ko" ;;
        de*) echo "de" ;;
        fr*) echo "fr" ;;
        es*) echo "es" ;;
        ru*) echo "ru" ;;
        pt*) echo "pt_BR" ;;
        it*) echo "it" ;;
        *)   echo "en" ;;
    esac
}

WM_UI_LANG="$(wm_detect_lang)"
WM_PROGRESS_ACTIVE=0
WM_INSTALL_LOG=""

wm_msg() {
    local key="$1"
    case "${WM_UI_LANG}:${key}" in
        zh_CN:prep) echo "准备源码与翻译目录..." ;;
        zh_CN:themes) echo "安装主题、图标与桌面小组件..." ;;
        zh_CN:compose) echo "合成任务栏布局与全局主题..." ;;
        zh_CN:apply) echo "应用外观、材质与壁纸配置..." ;;
        zh_CN:shortcuts) echo "配置 Windows 快捷键与默认应用..." ;;
        zh_CN:done) echo "安装完成" ;;
        zh_CN:log_at) echo "详细日志已保存至：" ;;
        zh_TW:prep) echo "準備原始碼與翻譯目錄..." ;;
        zh_TW:themes) echo "安裝佈景主題、圖示與桌面小工具..." ;;
        zh_TW:compose) echo "合成工作列版面配置與全域主題..." ;;
        zh_TW:apply) echo "套用外觀、材質與桌布設定..." ;;
        zh_TW:shortcuts) echo "設定 Windows 快速鍵與預設應用程式..." ;;
        zh_TW:done) echo "安裝完成" ;;
        zh_TW:log_at) echo "詳細記錄檔已儲存至：" ;;
        ja:prep) echo "ソースと翻訳カタログを準備しています..." ;;
        ja:themes) echo "テーマ、アイコン、ウィジェットをインストールしています..." ;;
        ja:compose) echo "タスク バーのレイアウトと全体テーマを構成しています..." ;;
        ja:apply) echo "外観、マテリアル、壁紙を適用しています..." ;;
        ja:shortcuts) echo "Windows ショートカットを設定しています..." ;;
        ja:done) echo "インストールが完了しました" ;;
        ja:log_at) echo "詳細ログの保存先: " ;;
        ko:prep) echo "소스 및 번역 카탈로그를 준비하는 중..." ;;
        ko:themes) echo "테마, 아이콘 및 위젯을 설치하는 중..." ;;
        ko:compose) echo "작업 표시줄 레이아웃 및 전체 테마를 구성하는 중..." ;;
        ko:apply) echo "모양, 재질 및 배경 화면을 적용하는 중..." ;;
        ko:shortcuts) echo "Windows 바로 가기 키를 설정하는 중..." ;;
        ko:done) echo "설치가 완료되었습니다" ;;
        ko:log_at) echo "상세 로그 위치: " ;;
        de:*) case "$key" in prep) echo "Quellen und Übersetzungen werden vorbereitet..." ;; themes) echo "Designs, Symbole und Widgets werden installiert..." ;; compose) echo "Taskleistenlayout wird zusammengestellt..." ;; apply) echo "Darstellung und Materialien werden angewendet..." ;; shortcuts) echo "Windows-Tastenkombinationen werden eingerichtet..." ;; done) echo "Installation abgeschlossen" ;; log_at) echo "Protokolldatei: " ;; esac ;;
        fr:*) case "$key" in prep) echo "Préparation des sources et traductions..." ;; themes) echo "Installation des thèmes, icônes et widgets..." ;; compose) echo "Composition de la barre des tâches..." ;; apply) echo "Application de l’apparence et des matériaux..." ;; shortcuts) echo "Configuration des raccourcis Windows..." ;; done) echo "Installation terminée" ;; log_at) echo "Journal enregistré dans : " ;; esac ;;
        es:*) case "$key" in prep) echo "Preparando código y traducciones..." ;; themes) echo "Instalando temas, iconos y widgets..." ;; compose) echo "Componiendo diseño de la barra de tareas..." ;; apply) echo "Aplicando apariencia y materiales..." ;; shortcuts) echo "Configurando métodos abreviados de Windows..." ;; done) echo "Instalación completada" ;; log_at) echo "Registro guardado en: " ;; esac ;;
        ru:*) case "$key" in prep) echo "Подготовка ресурсов и переводов..." ;; themes) echo "Установка тем, значков и виджетов..." ;; compose) echo "Сборка макета панели задач..." ;; apply) echo "Применение оформления и материалов..." ;; shortcuts) echo "Настройка сочетаний клавиш Windows..." ;; done) echo "Установка завершена" ;; log_at) echo "Подробный журнал: " ;; esac ;;
        pt_BR:*) case "$key" in prep) echo "Preparando recursos e traduções..." ;; themes) echo "Instalando temas, ícones e widgets..." ;; compose) echo "Montando layout da barra de tarefas..." ;; apply) echo "Aplicando aparência e materiais..." ;; shortcuts) echo "Configurando atalhos do Windows..." ;; done) echo "Instalação concluída" ;; log_at) echo "Log salvo em: " ;; esac ;;
        it:*) case "$key" in prep) echo "Preparazione risorse e traduzioni..." ;; themes) echo "Installazione di temi, icone e widget..." ;; compose) echo "Composizione barra delle applicazioni..." ;; apply) echo "Applicazione di aspetto e materiali..." ;; shortcuts) echo "Configurazione scelte rapide di Windows..." ;; done) echo "Installazione completata" ;; log_at) echo "Registro salvato in: " ;; esac ;;
        *)
            case "$key" in
                prep) echo "Preparing sources and translation catalogs..." ;;
                themes) echo "Installing themes, icons, and desktop applets..." ;;
                compose) echo "Composing taskbar layout and global themes..." ;;
                apply) echo "Applying appearance, materials, and wallpaper..." ;;
                shortcuts) echo "Configuring Windows shortcuts and apps..." ;;
                done) echo "Installation complete" ;;
                log_at) echo "Detailed log saved to: " ;;
            esac ;;
    esac
}

wm_select_log_path() {
    local base="${TMPDIR:-/tmp}"
    local preferred="$base/windows-modern-install.log"
    if [ ! -e "$preferred" ] && [ ! -L "$preferred" ]; then
        if (umask 077 && : > "$preferred") 2>/dev/null; then
            echo "$preferred"
            return 0
        fi
    elif [ ! -L "$preferred" ] && [ -O "$preferred" ] && [ -w "$preferred" ]; then
        : > "$preferred"
        echo "$preferred"
        return 0
    fi
    local fallback="$base/windows-modern-install-${EUID:-0}.log"
    (umask 077 && : > "$fallback")
    echo "$fallback"
}

wm_begin_progress() {
    [ -t 1 ] && [ "${WM_VERBOSE:-0}" != "1" ] || return 0
    [ "$WM_PROGRESS_ACTIVE" -eq 0 ] || return 0
    WM_INSTALL_LOG="$(wm_select_log_path)"
    exec 3>&1 4>&2
    exec >>"$WM_INSTALL_LOG" 2>&1
    WM_PROGRESS_ACTIVE=1
}

wm_progress() {
    local pct="$1" label="$2"
    if [ "$WM_PROGRESS_ACTIVE" -eq 1 ]; then
        local width=24 filled empty bar="" pad="" i
        filled=$(( pct * width / 100 ))
        empty=$(( width - filled ))
        for (( i = 0; i < filled; i++ )); do bar+="█"; done
        for (( i = 0; i < empty; i++ )); do pad+="░"; done
        printf '\r\033[K  \033[36m[%s%s]\033[0m %3d%%  %s' "$bar" "$pad" "$pct" "$label" >&3
    fi
}

wm_end_progress() {
    local ok="${1:-1}"
    [ "$WM_PROGRESS_ACTIVE" -eq 1 ] || return 0
    if [ "$ok" -eq 1 ]; then
        wm_progress 100 "$(wm_msg "done")"
        printf '\n  \033[32m✓\033[0m %s%s\n' "$(wm_msg log_at)" "$WM_INSTALL_LOG" >&3
    else
        printf '\n  \033[31m✗\033[0m %s%s\n' "$(wm_msg log_at)" "$WM_INSTALL_LOG" >&4
        tail -n 12 "$WM_INSTALL_LOG" >&4 2>/dev/null || true
    fi
    exec 1>&3 2>&4 3>&- 4>&-
    WM_PROGRESS_ACTIVE=0
}

# Source checkouts no longer track every native package file. Installed
# archives already contain the complete native payload and need no generator.
prepare_module_sources() {
    [ -f "$SRC_DIR/core/source-map.json" ] || return 0
    if [ "$EUID" -eq 0 ]; then
        # Never create root-owned build output in a user's source checkout.
        if ! python3 -I "$SRC_DIR/scripts/materialize-modules.py" --check; then
            err "Prepare the source checkout as your desktop user before using sudo."
            return 1
        fi
    else
        python3 -I "$SRC_DIR/scripts/materialize-modules.py" --prepare
    fi
}

# ── Detect install target ──────────────────────────────────────────

if [ "$UID" -eq 0 ]; then
    AURORAE_DIR="/usr/share/aurorae/themes"
    SCHEMES_DIR="/usr/share/color-schemes"
    PLASMA_DIR="/usr/share/plasma/desktoptheme"
    LAYOUT_DIR="/usr/share/plasma/layout-templates"
    LOOKFEEL_DIR="/usr/share/plasma/look-and-feel"
    KVANTUM_DIR="/usr/share/Kvantum"
    WALLPAPER_DIR="/usr/share/wallpapers"
    ICONS_DIR="/usr/share/icons"
    APPLETS_DIR="/usr/share/plasma/plasmoids"
    TABBOX_DIR="/usr/share/kwin/tabbox"
else
    AURORAE_DIR="$HOME/.local/share/aurorae/themes"
    SCHEMES_DIR="$HOME/.local/share/color-schemes"
    PLASMA_DIR="$HOME/.local/share/plasma/desktoptheme"
    LAYOUT_DIR="$HOME/.local/share/plasma/layout-templates"
    LOOKFEEL_DIR="$HOME/.local/share/plasma/look-and-feel"
    KVANTUM_DIR="$HOME/.config/Kvantum"
    WALLPAPER_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/wallpapers"
    ICONS_DIR="$HOME/.local/share/icons"
    APPLETS_DIR="$HOME/.local/share/plasma/plasmoids"
    TABBOX_DIR="$HOME/.local/share/kwin/tabbox"
fi

ensure_dir() {
    mkdir -p "$1" 2>/dev/null || { err "Cannot create $1 — try running as root (sudo)"; exit 1; }
}

# Export user-local Qt 6 plugin directories into Plasma's session environment so
# kwin_wayland and plasmashell on Arch/Fedora/Debian/Ubuntu/openSUSE discover
# user-installed KWin effects and Plasma containmentactions without touching /usr.
ensure_user_qt_plugin_env() {
    [ "$UID" -ne 0 ] || return 0
    local env_dir="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-workspace/env"
    local sysd_env_dir="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
    mkdir -p "$env_dir" "$sysd_env_dir"
    cat > "$env_dir/windows-modern-plugins.sh" <<'EOF'
# Managed by Windows 11 Theme for KDE Plasma (removed by ./uninstall.sh)
for _wm_p in "$HOME/.local/lib/qt6/plugins" "$HOME/.local/lib64/qt6/plugins" "$HOME/.local/lib/qt-6/plugins"; do
    if [ -d "$_wm_p" ]; then
        case ":${QT_PLUGIN_PATH:-}:" in
            *":$_wm_p:"*) ;;
            *) QT_PLUGIN_PATH="${_wm_p}${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" ;;
        esac
    fi
done
export QT_PLUGIN_PATH
unset _wm_p
EOF
    # shellcheck disable=SC2016
    printf 'QT_PLUGIN_PATH=%s/.local/lib/qt6/plugins:${QT_PLUGIN_PATH:-}\n' "$HOME" > "$sysd_env_dir/90-windows-modern-plugins.conf"
    if command -v systemctl &>/dev/null; then
        systemctl --user set-environment "QT_PLUGIN_PATH=$HOME/.local/lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" 2>/dev/null || true
    fi
}

# Build (or fetch prebuilt) and stage a native C++ plugin via unified stage-install.py.
# Usage: install_native_cpp_plugin <component> <plugin_id> <subdir> [--hash-so]
install_native_cpp_plugin() {
    local component="$1" plugin_id="$2" subdir="$3" hash_so="${4:-}"
    prepare_module_sources || return 1
    local tmp_stage
    tmp_stage="$(mktemp -d)" || return 1
    local built_so="$tmp_stage/$plugin_id.so"
    if ! fetch_prebuilt_plugin "$plugin_id" "$built_so"; then
        if ! command -v cmake &>/dev/null; then
            rm -rf -- "$tmp_stage"
            err "cmake not found; cannot build $component."
            return 1
        fi
        if ! python3 -I "$SRC_DIR/scripts/stage-install.py" build-plugin "$component" \
                --source-dir "$SRC_DIR" \
                --build-dir "$tmp_stage/build" \
                --output "$built_so"; then
            rm -rf -- "$tmp_stage"
            return 1
        fi
    fi

    local base_plug_dir dst_dir dst_name="$plugin_id.so"
    if [ "$UID" -eq 0 ]; then
        base_plug_dir="$(bash "$SRC_DIR/scripts/qt-plugin-dir.sh" 2>/dev/null || echo /usr/lib64/qt6/plugins)"
    else
        base_plug_dir="$HOME/.local/lib/qt6/plugins"
        if [ -d "$HOME/.local/lib/qt-6/plugins" ] && [ ! -d "$HOME/.local/lib/qt6/plugins" ]; then
            base_plug_dir="$HOME/.local/lib/qt-6/plugins"
        fi
    fi
    dst_dir="$base_plug_dir/$subdir"
    if ! mkdir -p "$dst_dir"; then
        rm -rf -- "$tmp_stage"
        return 1
    fi
    if [ "$hash_so" = "--hash-so" ]; then
        local h16
        h16="$(sha256sum "$built_so" | cut -c1-16)" || { rm -rf -- "$tmp_stage"; return 1; }
        dst_name="${plugin_id}_${h16}.so"
    fi
    if ! install -Dm755 "$built_so" "$dst_dir/$dst_name"; then
        rm -rf -- "$tmp_stage"
        return 1
    fi
    if [ "$hash_so" = "--hash-so" ]; then
        local old_so
        for old_so in "$dst_dir/${plugin_id}"*.so; do
            [ "$old_so" = "$dst_dir/$dst_name" ] || rm -f -- "$old_so" || { rm -rf -- "$tmp_stage"; return 1; }
        done
    fi
    rm -rf -- "$tmp_stage"
    ensure_user_qt_plugin_env
}

# ── Reusable helpers ───────────────────────────────────────────────

# True when running on a terminal (safe to prompt).
is_interactive() { [ -t 0 ]; }

# True when the parent 'all' driver is in charge — component scripts
# should then install files only and stay silent.
is_batch() { [ "${WM_BATCH:-0}" = "1" ]; }

# Wait up to ~5 s for the plasmashell process to disappear.
_wait_plasmashell_exit() {
    local i
    for i in {1..25}; do
        pgrep -x plasmashell >/dev/null 2>&1 || return 0
        sleep 0.2
    done
    return 1
}

# Return the name of the available KDE launcher (kstart6 or kstart).
_kstart_cmd() {
    if command -v kstart6 &>/dev/null; then
        echo "kstart6"
    elif command -v kstart &>/dev/null; then
        echo "kstart"
    else
        echo ""
    fi
}

# Restart Plasma Shell for the running user session (no-op if not running).
restart_plasmashell() {
    # Only when running inside a graphical session (never from a TTY or root).
    [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || return 0
    if command -v systemctl &>/dev/null && systemctl --user cat plasma-plasmashell.service &>/dev/null; then
        # restart also *starts* the shell when it is stopped — the C++ applet
        # installers stop it in batch mode and leave the start to us.
        info "Restarting Plasma Shell..."
        systemctl --user restart plasma-plasmashell.service
        return 0
    fi
    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        info "Starting Plasma Shell..."
        local kstart
        kstart="$(_kstart_cmd)"
        if [ -n "$kstart" ]; then $kstart plasmashell >/dev/null 2>&1; else (setsid plasmashell >/dev/null 2>&1 &); fi
        return 0
    fi
    info "Restarting Plasma Shell..."

    # Graceful quit first, fall back to killall.
    if command -v kquitapp6 &>/dev/null; then
        kquitapp6 plasmashell 2>/dev/null || true
    else
        killall plasmashell 2>/dev/null || true
    fi

    if ! _wait_plasmashell_exit; then
        warn "Plasma Shell did not stop gracefully; forcing..."
        killall -9 plasmashell 2>/dev/null || true
        sleep 0.5
    fi

    # Let the session bus release the old plasma-shell name before restarting.
    sleep 0.5

    local kstart
    kstart="$(_kstart_cmd)"
    if [ -n "$kstart" ]; then
        $kstart plasmashell >/dev/null 2>&1
    else
        warn "kstart not found; launching plasmashell directly..."
        plasmashell >/dev/null 2>&1 &
    fi

    # Verify the shell actually came back; retry once if it didn't.
    sleep 1
    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        warn "Plasma Shell did not restart; trying once more..."
        if [ -n "$kstart" ]; then
            $kstart plasmashell >/dev/null 2>&1
        else
            plasmashell >/dev/null 2>&1 &
        fi
        sleep 2
    fi

    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        err "Plasma Shell could not be restarted."
        err "Run manually:  killall plasmashell && kstart plasmashell"
        return 1
    fi

    # Give the layout script time to finish rebuilding panels before we return.
    sleep 1
}

# ── Native Windows 11 26H2 assets (cursors, shell artwork, cache flush) ──
# shellcheck source=scripts/cursor-assets.sh
source "$SRC_DIR/scripts/cursor-assets.sh"

ensure_native_assets() {
    if [ "$UID" -eq 0 ]; then
        local bundled="$SRC_DIR/native-assets"
        if [ -f "$bundled/core/manifest.json" ] &&
           python3 -I "$SRC_DIR/scripts/check-native-icon-import.py" --check-light "$bundled/core" "$SRC_DIR/scripts/native-assets-map.json" >/dev/null &&
           python3 -I "$SRC_DIR/scripts/check-native-wallpaper.py" "$bundled/core" "$bundled/core/wallpapers/Windows-modern" Windows-modern >/dev/null &&
           python3 -I "$SRC_DIR/scripts/check-native-wallpaper.py" "$bundled/core" "$bundled/core/wallpapers/Windows-modern-lock" Windows-modern-lock >/dev/null &&
           cursor_assets_valid "$bundled/cursors/$NATIVE_CURSOR_THEME" &&
           python3 -I "$SRC_DIR/scripts/import-cursor-assets.py" --verify-source "$bundled/cursors" >/dev/null &&
           python3 -I "$SRC_DIR/scripts/import-shell-assets.py" --verify "$bundled/shell-assets" >/dev/null; then
            NATIVE_ASSETS_DIR="$bundled/core"
            CURSOR_ASSETS_DIR="$bundled/cursors"
            SHELL_ASSETS_DIR="$bundled/shell-assets"
            return 0
        fi
        err "Missing verified bundled ./native-assets for system-wide root installation."
        return 1
    fi
    WM_NATIVE_ASSETS_DIR="$NATIVE_ASSETS_DIR" \
    WM_CURSOR_ASSETS_DIR="$CURSOR_ASSETS_DIR" \
    WM_SHELL_ASSETS_DIR="$SHELL_ASSETS_DIR" \
        bash "$SRC_DIR/scripts/prepare-native-assets.sh" || return 1
}

purge_plasma_svg_and_icon_caches() {
    [ "$UID" -ne 0 ] || return 0
    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
    rm -f "$cache_dir/icon-cache.kcache" \
          "$cache_dir"/plasma_theme_Windows-modern*.kcache \
          "$cache_dir"/plasma-svgelements-Windows-modern* 2>/dev/null || true
}

install_cursor_theme() {
    ensure_native_assets || return 1
    local dst="$ICONS_DIR/$NATIVE_CURSOR_THEME"
    local marker="$HOME/.local/share/windows-modern/backup/cursor-26h2.ours"
    local legacy_bibata_marker="$HOME/.local/share/windows-modern/backup/cursor-bibata.ours"
    if [ "$UID" -ne 0 ] && [ -f "$legacy_bibata_marker" ]; then
        rm -rf "$ICONS_DIR/Bibata-Modern-Ice" 2>/dev/null || true
        rm -f "$legacy_bibata_marker"
    fi
    if [ "$UID" -ne 0 ] && { [ -e "$dst" ] || [ -L "$dst" ]; } && [ ! -f "$marker" ]; then
        warn "Existing $NATIVE_CURSOR_THEME directory is user-managed; keeping it untouched."
        return 0
    fi
    step "Cursor theme: $NATIVE_CURSOR_THEME (Windows 11 26H2 XCursor)"
    ensure_dir "$ICONS_DIR"
    local stage
    stage="$(mktemp -d "$ICONS_DIR/.windows-modern-cursor.XXXXXX")" || return 1
    if cp -a "$CURSOR_ASSETS_DIR" "$stage/bundle" &&
       python3 -I "$SRC_DIR/scripts/import-cursor-assets.py" --repair-symlinks "$stage/bundle" >/dev/null &&
       mv "$stage/bundle/$NATIVE_CURSOR_THEME" "$stage/new" &&
       cursor_assets_valid "$stage/new"; then
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            mv "$dst" "$stage/previous" || { rm -rf "$stage"; return 1; }
        fi
        if mv "$stage/new" "$dst"; then
            if [ "$UID" -ne 0 ]; then
                ensure_dir "$HOME/.local/share/windows-modern/backup"
                touch "$marker"
            fi
            rm -rf "$stage"
            return 0
        elif [ -e "$stage/previous" ]; then
            mv "$stage/previous" "$dst" || true
        fi
    fi
    rm -rf "$stage"
    err "Failed to deploy $NATIVE_CURSOR_THEME cursor theme."
    return 1
}

install_native_shell_assets() {
    ensure_native_assets || return 1
    local target_dir="$SHELL_ASSETS_DIR"
    if [ "$UID" -eq 0 ]; then
        target_dir="/usr/share/windows-modern/shell-assets"
    fi
    if [ "$(cd "$SHELL_ASSETS_DIR" && pwd -P)" != "$(mkdir -p "$target_dir" && cd "$target_dir" && pwd -P)" ]; then
        local parent stage
        parent="$(dirname "$target_dir")"
        ensure_dir "$parent"
        stage="$(mktemp -d "$parent/.wm-shell-assets.XXXXXX")" || return 1
        if cp -a "$SHELL_ASSETS_DIR" "$stage/new" &&
           python3 -I "$SRC_DIR/scripts/import-shell-assets.py" --verify "$stage/new" >/dev/null; then
            [ ! -e "$target_dir" ] && [ ! -L "$target_dir" ] || mv "$target_dir" "$stage/previous" || { rm -rf "$stage"; return 1; }
            if ! mv "$stage/new" "$target_dir"; then
                [ ! -e "$stage/previous" ] || mv "$stage/previous" "$target_dir" || true
                rm -rf "$stage"
                return 1
            fi
        else
            rm -rf "$stage"
            return 1
        fi
        rm -rf "$stage"
    fi
    python3 -I "$SRC_DIR/scripts/import-shell-assets.py" --verify "$target_dir" >/dev/null
}

refresh_lookfeel_preview_cache() {
    local pkg_dir="${1:-$LOOKFEEL_DIR/org.kde.windowsmodern.dark}"
    [ -d "$pkg_dir" ] || return 0
    local f
    for f in "$pkg_dir/metadata.json" "$pkg_dir/metadata.desktop" "$pkg_dir/contents/previews"/*; do
        [ -f "$f" ] && touch -c "$f" 2>/dev/null || true
    done
    [ "$UID" -ne 0 ] || return 0
    local cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/thumbnails"
    if [ -d "$cache_root" ] && command -v python3 &>/dev/null; then
        python3 -I - "$pkg_dir" "$cache_root" <<'PY' || true
import hashlib
import sys
from pathlib import Path

pkg = Path(sys.argv[1])
thumbs = Path(sys.argv[2])
targets = set()
for base in {pkg / "contents/previews", (pkg / "contents/previews").resolve()}:
    for name in ("preview.png", "fullscreenpreview.jpg", "splash.png"):
        targets.add(hashlib.md5((base / name).as_uri().encode("utf-8")).hexdigest() + ".png")
for sub in ("normal", "large", "x-large", "xx-large", "fail"):
    folder = thumbs / sub
    if folder.is_dir():
        for entry in targets:
            candidate = folder / entry
            if candidate.is_file():
                candidate.unlink(missing_ok=True)
PY
    fi
}

# ── Prebuilt C++ plugins ───────────────────────────────────────────
# Releases carry the System Tray and Icon Tasks plugins built per distro,
# Plasma and Qt version (scripts/package-plugins.sh, CI). A plugin only
# works with the exact versions it was built against, and only matches the
# source when this checkout *is* that release, so both are checked; in any
# other case the applets are built from source.
#
# Testing: WM_PREBUILT_URL=<URL of a folder with the assets, file:// works>
# selects a different download location, but still requires the exact source revision.
PREBUILT_REPO_URL="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/download"

# e.g. fedora45-plasma6.8.3-kwin6.8.3-qt6.12.0-x86_64; empty when unknown.
plugin_platform_key() {
    if command -v python3 &>/dev/null && [ -f "$SRC_DIR/scripts/distro-map.py" ]; then
        python3 -I "$SRC_DIR/scripts/distro-map.py" platform-key 2>/dev/null || true
        return 0
    fi
    command -v rpm &>/dev/null || return 0
    local id ver plasma qt
    id="$(. /etc/os-release && echo "${ID:-}")"; ver="$(. /etc/os-release && echo "${VERSION_ID:-}")"
    plasma="$(rpm -q --qf '%{VERSION}' plasma-workspace-libs 2>/dev/null)" || return 0
    qt="$(rpm -q --qf '%{VERSION}' qt6-qtbase 2>/dev/null)" || return 0
    [ -n "$id" ] && [ -n "$ver" ] && echo "${id}${ver}-plasma${plasma}-qt${qt}-$(uname -m)"
}

# A version string in an exported source archive is not a source identity.
source_revision() {
    local revision root
    if [ -f "$SRC_DIR/INTEGRATION-BUILD" ]; then
        revision="$(cat "$SRC_DIR/INTEGRATION-BUILD")"
    else
        root="$(git -C "$SRC_DIR" rev-parse --show-toplevel 2>/dev/null)" || return 1
        [ "$root" = "$SRC_DIR" ] || return 1
        [ -z "$(git -C "$SRC_DIR" status --porcelain --untracked-files=no)" ] || return 1
        revision="$(git -C "$SRC_DIR" rev-parse HEAD)" || return 1
    fi
    [[ "$revision" =~ ^[0-9a-f]{40}$ ]] || return 1
    printf '%s\n' "$revision"
}

# Only a clean, exactly tagged checkout may select a remote release.
release_tag() {
    [ ! -f "$SRC_DIR/INTEGRATION-BUILD" ] || return 0
    source_revision >/dev/null || return 0
    git -C "$SRC_DIR" describe --exact-match --tags --match 'v[0-9]*' HEAD 2>/dev/null || true
}

# Matching local integration plugins take precedence over release downloads.
prebuilt_base() {
    local tag
    if [ -n "${WM_PREBUILT_URL:-}" ]; then
        printf '%s\n' "$WM_PREBUILT_URL"
    elif [ -f "$SRC_DIR/INTEGRATION-BUILD" ] && [ -f "$SRC_DIR/prebuilt/SHA256SUMS" ]; then
        printf '%s\n' "$SRC_DIR/prebuilt"
    else
        tag="$(release_tag)"; [ -n "$tag" ] || return 1
        printf '%s\n' "$PREBUILT_REPO_URL/$tag"
    fi
}

# Prepare all four required plugins together, before deciding whether build
# dependencies can be omitted. The parent installer owns the private cache.
prepare_prebuilt_plugins() {
    local dir="$1" key base file member checksum revision packed_revision
    [ -d "$dir" ] && [ ! -L "$dir" ] && [ -O "$dir" ] || return 1
    if [ -f "$dir/ready" ]; then
        return 0
    fi
    [ ! -f "$dir/unavailable" ] || return 1
    touch "$dir/unavailable" || return 1
    revision="$(source_revision)" || return 1
    key="$(plugin_platform_key)"; [ -n "$key" ] || return 1
    base="$(prebuilt_base)" || return 1
    file="windows-modern-plugins-${key}.tar.gz"
    if [ -d "${base#file://}" ]; then
        cp "${base#file://}/$file" "${base#file://}/SHA256SUMS" "$dir/" || return 1
    else
        curl -sfL -o "$dir/$file" "$base/$file" &&
            curl -sfL -o "$dir/SHA256SUMS" "$base/SHA256SUMS" || return 1
    fi
    checksum="$(awk -v file="$file" '$2 == file {print $1}' "$dir/SHA256SUMS")"
    [[ "$checksum" =~ ^[0-9a-fA-F]{64}$ ]] || return 1
    if ! (cd "$dir" && printf '%s  %s\n' "$checksum" "$file" | sha256sum -c --status); then
        warn "Prebuilt $file does not match its checksum — building from source instead."
        return 1
    fi
    packed_revision="$(tar -xOzf "$dir/$file" SOURCE-REVISION 2>/dev/null)" || return 1
    if [ "$packed_revision" != "$revision" ]; then
        warn "Prebuilt plugin source revision differs — building from source instead."
        return 1
    fi
    for member in org.kde.windowsmodern.systemtray.so org.kde.windowsmodern.icontasks.so org.kde.windowsmodern.contextmenu.so kwin_effect_windowsmodern_corners.so; do
        # Extract to a known regular file, never honor archive paths or links.
        if ! tar -xOzf "$dir/$file" "$member" > "$dir/$member" 2>/dev/null; then
            tar -xOzf "$dir/$file" "./$member" > "$dir/$member" 2>/dev/null || return 1
        fi
        [ -s "$dir/$member" ] || return 1
    done
    rm -f -- "$dir/$file" "$dir/SHA256SUMS"
    touch "$dir/ready"
}

prebuilt_available() (
    local dir="${WM_PREBUILT_CACHE:-}"
    if [ -z "$dir" ]; then
        dir="$(mktemp -d)" || return 1
        trap 'rm -rf -- "$dir"' EXIT
    fi
    prepare_prebuilt_plugins "$dir"
)

fetch_prebuilt_plugin() (
    local applet="$1" dest="$2" dir="${WM_PREBUILT_CACHE:-}"
    case "$applet" in
        org.kde.windowsmodern.systemtray|org.kde.windowsmodern.icontasks|org.kde.windowsmodern.contextmenu|kwin_effect_windowsmodern_corners) ;;
        *) return 1 ;;
    esac
    if [ -z "$dir" ]; then
        dir="$(mktemp -d)" || return 1
        trap 'rm -rf -- "$dir"' EXIT
    fi
    prepare_prebuilt_plugins "$dir" || return 1
    mkdir -p "$(dirname "$dest")" || return 1
    cp "$dir/$applet.so" "$dest" || return 1
    step "Using the verified prebuilt plugin: $applet"
)

# Stop Plasma Shell (for config it rewrites on exit). restart_plasmashell
# starts it again.
stop_plasmashell() {
    if command -v systemctl &>/dev/null && systemctl --user cat plasma-plasmashell.service &>/dev/null; then
        systemctl --user stop plasma-plasmashell.service
    elif command -v kquitapp6 &>/dev/null; then
        kquitapp6 plasmashell 2>/dev/null || true
    fi
    _wait_plasmashell_exit || killall plasmashell 2>/dev/null || true
}

# Install distro packages that are missing, with one password prompt.
# Usage: install_packages <package>...   (same names on Fedora/Debian/Arch/openSUSE)
install_packages() {
    local missing=() p
    for p in "$@"; do
        if command -v rpm &>/dev/null && rpm -q "$p" &>/dev/null; then continue; fi
        if command -v dpkg-query &>/dev/null && grep -q "ok installed" <<< "$(dpkg-query -W -f='${Status}' "$p" 2>/dev/null)"; then continue; fi
        if command -v pacman &>/dev/null && pacman -Q "$p" &>/dev/null; then continue; fi
        missing+=("$p")
    done
    [ "${#missing[@]}" -eq 0 ] && { step "Already installed: $*"; return 0; }
    local cmd
    if command -v dnf &>/dev/null; then cmd="dnf install -y --skip-unavailable"
    elif command -v apt-get &>/dev/null; then cmd="apt-get install -y"
    elif command -v pacman &>/dev/null; then cmd="pacman -S --needed --noconfirm"
    elif command -v zypper &>/dev/null; then cmd="zypper --non-interactive install"
    else
        warn "No supported package manager; install yourself: ${missing[*]}"
        return 1
    fi
    step "Installing ${missing[*]} (password prompt)..."
    # shellcheck disable=SC2086  # $cmd is a command line on purpose
    pkexec $cmd "${missing[@]}"
}

# Apply a global theme. Usage: apply_lookandfeel <theme-id> [reset]
# 'reset' adds --resetLayout so the desktop layout is rebuilt from the theme.
apply_lookandfeel() {
    local id="$1"
    local reset_flag=""
    [ "${2:-}" = "reset" ] && reset_flag="--resetLayout"
    if [ "$UID" -eq 0 ]; then
        warn "Running as root — apply the theme manually from a user session."
        return 0
    fi
    if ! command -v plasma-apply-lookandfeel &>/dev/null; then
        warn "plasma-apply-lookandfeel not found — apply manually in System Settings."
        return 0
    fi
    info "Applying $id ${reset_flag:+with layout reset}..."
    plasma-apply-lookandfeel -a "$id" $reset_flag
    if cursor_assets_valid "$ICONS_DIR/$NATIVE_CURSOR_THEME" && command -v kwriteconfig6 >/dev/null; then
        kwriteconfig6 --notify --file kcminputrc --group Mouse --key cursorTheme "$NATIVE_CURSOR_THEME"
    fi
    # Preview and standalone look-and-feel installation may lack the
    # wallpaper bridge. Retain their native default without overriding
    # an explicit accent selection. Full install initializes Windows mode.
    if [ "${3:-}" = native ] &&
       command -v kreadconfig6 >/dev/null && command -v kwriteconfig6 >/dev/null &&
       [ -z "$(kreadconfig6 --file kdeglobals --group WindowsModernAccent --key Palette)" ] &&
       [ -z "$(kreadconfig6 --file kdeglobals --group General --key accentColorFromWallpaper)" ] &&
       [ -z "$(kreadconfig6 --file kdeglobals --group General --key AccentColor)" ]; then
        kwriteconfig6 --notify --file kdeglobals --group General --key accentColorFromWallpaper --type bool true
    fi
    # Apply the wallpaper only after the caller has completed layout reset
    # and restarted Plasma. Otherwise the new desktop may overwrite it.
}

# Set the Application Style (widgetStyle) so Kvantum actually renders.
# Variant 'dark' uses kvantum-dark, 'light' uses kvantum.
apply_kvantum_engine() {
    local variant="${1:-dark}"
    if [ "$UID" -eq 0 ]; then return 0; fi
    command -v kwriteconfig6 &>/dev/null || return 0
    local style="kvantum"
    [ "$variant" = "dark" ] && style="kvantum-dark"
    step "Setting Application Style → $style"
    kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "$style"
}

# Apply only appearance modes after the shared global theme has been selected.
apply_appearance_mode() {
    [ "$UID" -ne 0 ] || return 0
    bash "$SRC_DIR/scripts/theme/switch-mode.sh" "$1"
}

# Ask the running KWin to reload kwinrc. dbus-send defaults to sending a
# *signal*, which KWin ignores, so --type=method_call is required.
# Transparency effects (install-transparency.sh): this file exists while
# they are off, holding the blur setting to restore.
TRANSPARENCY_OFF_FILE="$HOME/.local/share/windows-modern/transparency-off"

# Serialize local color-scheme, popup and Kvantum writes with switch-mode.sh.
# Nested helpers inherit the parent's open lock descriptor in a subshell.
# System-wide installation does not modify the user's appearance files.
_wm_appearance_lock_held=false
lock_appearance_writes() {
    [ "$_wm_appearance_lock_held" = false ] || return 0
    [ "$UID" -ne 0 ] && [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "$XDG_RUNTIME_DIR" ] || return 0
    command -v flock >/dev/null || { warn "Missing flock for appearance changes."; return 1; }
    exec 8>"$XDG_RUNTIME_DIR/windows-modern-appearance.lock" || return 1
    flock -w 8 8 || { warn "An appearance change is already running."; return 1; }
    _wm_appearance_lock_held=true
}

# Long-lived application windows stay opaque in both modes. KWin supplies
# live blur/noise only to the existing translucent popup surfaces.
kvantum_transparency() (
    lock_appearance_writes || return 1
    local value="$1" f
    for f in "$KVANTUM_DIR"/Windows-modern/*.kvconfig; do
        [ -f "$f" ] || continue
        sed -i -E \
            -e 's/^(translucent_windows|transparent_dolphin_view|transparent_pcmanfm_sidepane|transparent_pcmanfm_view)=.*/\1=false/' \
            -e "s/^(blurring|popup_blurring|blur_translucent)=.*/\1=${value}/" "$f"
    done
)

# Reuse the existing frame generator and installed wallpaper package. No
# extra effect, daemon or system-wide palette changes. Missing Pillow or
# wallpaper yields the stock solid backgrounds.
apply_window_materials() (
    [ "$UID" -ne 0 ] || return 0
    lock_appearance_writes || return 1
    local args=(--apply-local --aurorae-dir "$AURORAE_DIR"
                --kvantum-dir "$KVANTUM_DIR/Windows-modern")
    if [ "$1" = true ]; then
        if [ "${2:-package}" = current ]; then
            # An installed native bridge can distinguish the settled
            # displayed image from a preview or scheduled transition.
            if command -v busctl >/dev/null &&
               busctl --user --timeout=3s introspect org.kde.plasmashell /WindowsModernWallpaper \
                   org.kde.WindowsModern.Wallpaper >/dev/null 2>&1; then
                args+=(--wallpaper-live)
            else
                args+=(--wallpaper-config "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc")
            fi
        elif [ -d "$WALLPAPER_DIR/Windows-modern" ]; then
            args+=(--wallpaper-package "$WALLPAPER_DIR/Windows-modern")
        fi
    fi
    local python="${XDG_STATE_HOME:-$HOME/.local/state}/windows-modern-nixos-test/runtime/bin/python3"
    [ -x "$python" ] || python=python3
    # Explicit on/off stages both popup variants, Kvantum config, window
    # materials, and the saved KWin blur preference in one checked transaction.
    if [ "${3:-}" = all ]; then
        local stage
        stage="$(mktemp -d)" || return 1
        trap 'rm -rf -- "$stage"' EXIT
        "$python" -I "$SRC_DIR/scripts/theme/appearance-packages.py" "$stage" --component desktopthemes || return 1
        local transparency=off
        [ "$1" != true ] || transparency=on
        args+=(--plasma-dir "$PLASMA_DIR" --popup-source "$stage" --transparency "$transparency"
               --transparency-state "$TRANSPARENCY_OFF_FILE")
    fi
    "$python" -I "$SRC_DIR/scripts/theme/window-frames.py" "${args[@]}" || {
        warn "Window material update failed; existing artwork was retained where possible."
        return 1
    }
    if [ -f "$KVANTUM_DIR/Windows-modern/accent-bindings.json" ]; then
        "$python" -I "$SRC_DIR/scripts/theme/sync-accent.py" \
            --publish-kvantum-reload "$KVANTUM_DIR/Windows-modern" >/dev/null ||
            warn "Materials saved; live Kvantum reload receipt could not be published."
    fi
)

# A panel may explicitly select translucent artwork even when blur is
# disabled. Use the already shipped solid native frames in the installed
# normal/translucent selectors, and restore exact source art on enable.
# Preserve panel layout, opacity preferences and inner widget backgrounds.
apply_popup_materials() (
    [ "$UID" -ne 0 ] || return 0
    lock_appearance_writes || return 1
    local mode variant role source target
    appearance_stage="$(mktemp -d)" || return 1
    trap 'rm -rf -- "$appearance_stage"' EXIT
    # Generate both complete renderers before changing installed artwork.
    python3 -I "$SRC_DIR/scripts/theme/appearance-packages.py" "$appearance_stage" --component desktopthemes || return 1
    for mode in dark light; do
        source="$appearance_stage/Windows-modern-$mode"
        target="$PLASMA_DIR/Windows-modern-$mode"
        [ -d "$target" ] || continue
        for variant in "" translucent/; do
            for role in dialogs/background.svg widgets/panel-background.svg widgets/tooltip.svg; do
                [ -f "$target/$variant$role" ] || continue
                if [ "$1" = false ]; then
                    cp "$source/solid/$role" "$target/$variant$role" || return 1
                else
                    cp "$source/$variant$role" "$target/$variant$role" || return 1
                fi
            done
        done
    done
)

kwin_reconfigure() {
    command -v dbus-send &>/dev/null || return 0
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure \
        2>/dev/null || warn "Could not reach KWin — changes apply at next login."
}

# Plasma Dialog already publishes the appropriate KWindowEffects slide
# hint for the panel edge. Use KWin's native effect, including on Wayland,
# rather than moving shell-role windows from QML. Honor explicit user
# choices (including disabled animations).
kwin_corners_effect_id() {
    local d p sys_qt
    sys_qt="$(bash "$SRC_DIR/scripts/qt-plugin-dir.sh" 2>/dev/null || echo /usr/lib64/qt6/plugins)"
    for d in \
        "$HOME/.local/lib/qt-6/plugins/kwin/effects/plugins" \
        "$HOME/.local/lib/qt6/plugins/kwin/effects/plugins" \
        "$HOME/.local/lib64/qt6/plugins/kwin/effects/plugins" \
        "$sys_qt/kwin/effects/plugins"; do
        [ -d "$d" ] || continue
        for p in "$d"/kwin_effect_windowsmodern_corners*.so; do
            if [ -s "$p" ]; then
                basename "$p" .so
                return 0
            fi
        done
    done
    return 1
}

kwin_corners_effect_installed() {
    kwin_corners_effect_id >/dev/null 2>&1
}

post_kwin_effects() {
    command -v kreadconfig6 &>/dev/null || return 0
    local changed=0 corners_id=""
    corners_id="$(kwin_corners_effect_id 2>/dev/null || true)"
    if [ -n "$corners_id" ] &&
       [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key "${corners_id}Enabled")" ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key "${corners_id}Enabled" true
        changed=1
    fi
    if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key windowapertureEnabled)" ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key windowapertureEnabled false
        changed=1
    fi
    if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key slidingpopupsEnabled)" ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key slidingpopupsEnabled true
        changed=1
    fi
    local cur_popup_pos
    cur_popup_pos="$(kreadconfig6 --file plasmanotifyrc --group Notifications --key PopupPosition)"
    if [ -z "$cur_popup_pos" ] || [ "$cur_popup_pos" = "CloseToWidget" ]; then
        kwriteconfig6 --notify --file plasmanotifyrc --group Notifications --key PopupPosition BottomRight
    fi
    if [ -z "$(kreadconfig6 --file plasmanotifyrc --group Notifications --key ShowPopupTimeout)" ]; then
        kwriteconfig6 --notify --file plasmanotifyrc --group Notifications --key ShowPopupTimeout false
    fi
    if [ -z "$(kreadconfig6 --file plasmanotifyrc --group Notifications --key LowPriorityHistory)" ]; then
        kwriteconfig6 --notify --file plasmanotifyrc --group Notifications --key LowPriorityHistory --type bool true
    fi
    if [ ! -f "$TRANSPARENCY_OFF_FILE" ]; then
        if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key blurEnabled)" ]; then
            kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
            changed=1
        fi
        if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key contrastEnabled)" ]; then
            kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
            changed=1
        fi
        local cur_blur_strength cur_noise_strength
        cur_blur_strength="$(kreadconfig6 --file kwinrc --group Effect-blur --key BlurStrength)"
        if [ -z "$cur_blur_strength" ] || [ "$cur_blur_strength" = "12" ]; then
            kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 15
            changed=1
        fi
        cur_noise_strength="$(kreadconfig6 --file kwinrc --group Effect-blur --key NoiseStrength)"
        if [ -z "$cur_noise_strength" ] || [ "$cur_noise_strength" = "2" ]; then
            kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 0
            changed=1
        fi
    fi
    if [ "$changed" -eq 1 ]; then
        kwin_reconfigure
    fi
    if [ -n "$corners_id" ] && command -v dbus-send &>/dev/null; then
        dbus-send --session --type=method_call --dest=org.kde.KWin /Effects \
            org.kde.kwin.Effects.unloadEffect string:kwin_effect_windowsmodern_corners 2>/dev/null || true
        dbus-send --session --type=method_call --dest=org.kde.KWin /Effects \
            org.kde.kwin.Effects.loadEffect "string:$corners_id" 2>/dev/null || true
    fi
}

# KWin tiny borders + reconfigure (the "post_install" borders step).
post_kwin_borders() {
    command -v kwriteconfig6 &>/dev/null || return 0
    step "KWin border size → Tiny"
    kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSize" "Tiny"
    kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSizeAuto" "false"
    kwin_reconfigure
}

# KWin per-monitor Alt+Tab: only list windows on the active monitor.
# [TabBox] MultiScreenMode: 0 = all monitors (default), 1 = current only,
# 2 = exclude current.
post_kwin_per_monitor_alt_tab() {
    command -v kwriteconfig6 &>/dev/null || return 0
    step "KWin Alt+Tab → per-monitor"
    kwriteconfig6 --file kwinrc --group "TabBox" --key "MultiScreenMode" "1"
    kwin_reconfigure
}

# KWin Alt+Tab: use the Windows Modern window switcher.
ALT_TAB_LAYOUT="org.kde.windowsmodern.alttab"
post_kwin_alt_tab_switcher() {
    command -v kwriteconfig6 &>/dev/null || return 0
    [ -d "$TABBOX_DIR/$ALT_TAB_LAYOUT" ] || return 0
    step "KWin Alt+Tab → Windows 11 switcher"
    kwriteconfig6 --file kwinrc --group "TabBox" --key "LayoutName" "$ALT_TAB_LAYOUT"
    kwin_reconfigure
}

# Prompt the user for a theme variant. Prints 'light' or 'dark'.
# Non-interactive sessions default to dark (no prompt).
# Prompt text goes to stderr so callers can safely use command substitution
# to capture only the answer (e.g. variant="$(ask_theme_variant)").
ask_theme_variant() {
    if ! is_interactive; then
        echo "dark"
        return
    fi
    echo "" >&2
    echo -e "${BOLD}┌──────────────────────────────────────────────────────┐${RESET}" >&2
    echo -e "${BOLD}│  Choose the Windows 11 appearance mode (Light/Dark)    │${RESET}" >&2
    echo -e "${BOLD}└──────────────────────────────────────────────────────┘${RESET}" >&2
    echo "" >&2
    echo -e "  ${BOLD}1${RESET}) Light" >&2
    echo -e "  ${BOLD}2${RESET}) Dark" >&2
    echo "" >&2
    echo -e "  Type ${BOLD}1${RESET} for Light, ${BOLD}2${RESET} for Dark, or press ${BOLD}Enter${RESET} for Dark." >&2
    echo "" >&2
    read -r -p "  Choice [2]: " choice
    choice="${choice:-2}"
    case "$choice" in
        1|light|Light) echo "light" ;;
        *) echo "dark" ;;
    esac
}

# One package ID; the historical suffix preserves compatibility with the
# greeter and existing Plasma configuration. The mode is applied separately.
lookfeel_id() {
    echo "org.kde.windowsmodern.dark"
}
