#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Shared installer locale detection, secure log-path selection, and terminal progress bar.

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
    local ok="${1:-1}" final_msg="${2:-$(wm_msg "${WM_PROGRESS_DONE_KEY:-done}")}"
    [ "$WM_PROGRESS_ACTIVE" -eq 1 ] || return 0
    if [ "$ok" -eq 1 ]; then
        wm_progress 100 "$final_msg"
        printf '\n  \033[32m✓\033[0m %s%s\n' "$(wm_msg log_at)" "$WM_INSTALL_LOG" >&3
    else
        printf '\n  \033[31m✗\033[0m %s%s\n' "$(wm_msg "${WM_PROGRESS_FAIL_KEY:-log_at}")" "$WM_INSTALL_LOG" >&4
        tail -n 12 "$WM_INSTALL_LOG" >&4 2>/dev/null || true
    fi
    exec 1>&3 2>&4 3>&- 4>&-
    WM_PROGRESS_ACTIVE=0
}
