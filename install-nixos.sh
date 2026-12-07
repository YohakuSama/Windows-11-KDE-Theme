#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Reversible, full desktop test install on NixOS. No nixos-rebuild, sudo or
# modifications to configuration.nix / Home Manager / the running system profile.
set -Eeuo pipefail
# The caller may be a Qt-wrapped terminal. Do not leak its dependency plugin
# tree into installer helper processes; each Nix wrapper supplies its own path.
# Plasma receives the isolated theme plugin directory through its service env.
unset QT_PLUGIN_PATH
ROOT="$(cd "$(dirname "$0")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/windows-modern-nixos-test"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
SERVICE=plasma-plasmashell.service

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
        zh_CN:menu_title) printf 'Windows 11 Theme for KDE Plasma · 安装菜单\n1. 备份清洁并安装\n2. 升级并安装\n3. 执行清洁卸载\n' ;;
        zh_CN:menu_prompt) printf '请输入数字选择 [1/2/3]：' ;;
        zh_CN:bad_choice) echo "请输入数字 1、2 或 3。" ;;
        zh_CN:no_sudo) echo "请使用 KDE 桌面用户运行，不要 sudo。" ;;
        zh_CN:only_nixos) echo "此脚本只用于 NixOS。" ;;
        zh_CN:need_session) echo "请在正在运行的 Plasma 桌面终端执行。" ;;
        zh_CN:busy) echo "另一项 Windows 11 测试操作正在执行。" ;;
        zh_CN:p_preflight) echo "正在检查桌面环境与生成组件源码..." ;;
        zh_CN:p_build) echo "正在构建并校验桌面插件运行时..." ;;
        zh_CN:p_assets) echo "正在准备 Windows 11 26H2 原版图标、光标与壁纸资源..." ;;
        zh_CN:p_stage) echo "正在备份现有配置并切换桌面组件..." ;;
        zh_CN:p_apply) echo "正在应用 Windows 11 外观、材质与快捷键..." ;;
        zh_CN:p_verify) echo "正在验证运行中的 Plasma Shell 与插件状态..." ;;
        zh_CN:p_done) echo "安装与验证已全部完成" ;;
        zh_CN:p_uninstall) echo "正在恢复原始桌面配置并清理临时环境..." ;;
        zh_CN:p_uninstall_done) echo "清洁卸载已完成，原始桌面配置已恢复" ;;
        zh_CN:log_at) echo "详细日志已保存至：" ;;
        zh_CN:failed) echo "操作未完成，已自动执行安全回滚。详细日志：" ;;

        zh_TW:menu_title) printf 'Windows 11 Theme for KDE Plasma · 安裝選單\n1. 備份清潔並安裝\n2. 升級並安裝\n3. 執行清潔解除安裝\n' ;;
        zh_TW:menu_prompt) printf '請輸入數字選擇 [1/2/3]：' ;;
        zh_TW:bad_choice) echo "請輸入數字 1、2 或 3。" ;;
        zh_TW:no_sudo) echo "請以 KDE 桌面使用者身分執行，請勿使用 sudo。" ;;
        zh_TW:only_nixos) echo "此指令碼僅適用於 NixOS。" ;;
        zh_TW:need_session) echo "請在執行中的 Plasma 桌面終端機執行。" ;;
        zh_TW:busy) echo "另一項 Windows 11 操作正在執行中。" ;;
        zh_TW:p_preflight) echo "正在檢查桌面環境並準備元件原始碼..." ;;
        zh_TW:p_build) echo "正在建置並驗證桌面外掛程式執行階段..." ;;
        zh_TW:p_assets) echo "正在準備 Windows 11 26H2 原版圖示、游標與桌布資源..." ;;
        zh_TW:p_stage) echo "正在備份現有設定並切換桌面元件..." ;;
        zh_TW:p_apply) echo "正在套用 Windows 11 外觀、材質與快速鍵..." ;;
        zh_TW:p_verify) echo "正在驗證執行中的 Plasma Shell 與外掛程式狀態..." ;;
        zh_TW:p_done) echo "安裝與驗證已全部完成" ;;
        zh_TW:p_uninstall) echo "正在還原原始桌面設定並清理環境..." ;;
        zh_TW:p_uninstall_done) echo "清潔解除安裝已完成，原始桌面設定已還原" ;;
        zh_TW:log_at) echo "詳細記錄檔已儲存至：" ;;
        zh_TW:failed) echo "操作未完成，已自動執行安全復原。詳細記錄檔：" ;;

        ja:menu_title) printf 'Windows 11 Theme for KDE Plasma · セットアップ メニュー\n1. バックアップしてクリーン インストール\n2. アップグレード インストール\n3. クリーン アンインストール\n' ;;
        ja:menu_prompt) printf '番号を選択してください [1/2/3]: ' ;;
        ja:bad_choice) echo "1、2、または 3 を入力してください。" ;;
        ja:no_sudo) echo "sudo を使わず、デスクトップ ユーザーとして実行してください。" ;;
        ja:only_nixos) echo "このスクリプトは NixOS 専用です。" ;;
        ja:need_session) echo "実行中の Plasma デスクトップ セッションから実行してください。" ;;
        ja:busy) echo "別の Windows 11 操作が実行中です。" ;;
        ja:p_preflight) echo "環境を確認し、モジュール ソースを準備しています..." ;;
        ja:p_build) echo "デスクトップ プラグイン ランタイムをビルド・検証しています..." ;;
        ja:p_assets) echo "Windows 11 26H2 のアイコン・カーソル・壁紙を準備しています..." ;;
        ja:p_stage) echo "現在の設定をバックアップし、コンポーネントを切り替えています..." ;;
        ja:p_apply) echo "外観・マテリアル・ショートカットを適用しています..." ;;
        ja:p_verify) echo "実行中の Plasma Shell とプラグインを検証しています..." ;;
        ja:p_done) echo "セットアップが正常に完了しました" ;;
        ja:p_uninstall) echo "元のデスクトップ設定を復元しています..." ;;
        ja:p_uninstall_done) echo "アンインストールが完了し、元の設定が復元されました" ;;
        ja:log_at) echo "詳細ログの保存先: " ;;
        ja:failed) echo "処理が中断されたため、元の状態へロールバックしました。ログ: " ;;

        ko:menu_title) printf 'Windows 11 Theme for KDE Plasma · 설치 메뉴\n1. 백업 및 클린 설치\n2. 업그레이드 설치\n3. 클린 제거 및 복원\n' ;;
        ko:menu_prompt) printf '번호를 선택하세요 [1/2/3]: ' ;;
        ko:bad_choice) echo "1, 2 또는 3을 입력하세요." ;;
        ko:no_sudo) echo "sudo 없이 데스크톱 사용자로 실행하세요." ;;
        ko:only_nixos) echo "이 스크립트는 NixOS 전용입니다." ;;
        ko:need_session) echo "실행 중인 Plasma 데스크톱 터미널에서 실행하세요." ;;
        ko:busy) echo "다른 Windows 11 작업이 이미 실행 중입니다." ;;
        ko:p_preflight) echo "데스크톱 환경을 확인하고 모듈 소스를 준비하는 중..." ;;
        ko:p_build) echo "플러그인 런타임을 빌드하고 검증하는 중..." ;;
        ko:p_assets) echo "Windows 11 26H2 아이콘, 커서 및 배경 화면을 준비하는 중..." ;;
        ko:p_stage) echo "설정을 백업하고 데스크톱 구성 요소를 전환하는 중..." ;;
        ko:p_apply) echo "Windows 11 모양, 재질 및 바로 가기를 적용하는 중..." ;;
        ko:p_verify) echo "실행 중인 Plasma Shell 상태를 확인하는 중..." ;;
        ko:p_done) echo "설치 및 검증이 완료되었습니다" ;;
        ko:p_uninstall) echo "원래 데스크톱 설정을 복원하는 중..." ;;
        ko:p_uninstall_done) echo "제거가 완료되었으며 원래 설정이 복원되었습니다" ;;
        ko:log_at) echo "상세 로그 위치: " ;;
        ko:failed) echo "작업이 실패하여 이전 상태로 자동 복원되었습니다. 로그: " ;;

        de:menu_title) printf 'Windows 11 Theme for KDE Plasma · Installationsmenü\n1. Sichern & Neuinstallation\n2. Aktualisieren & Installieren\n3. Saubere Deinstallation\n' ;;
        de:menu_prompt) printf 'Auswahl eingeben [1/2/3]: ' ;;
        de:*) case "$key" in bad_choice) echo "Bitte 1, 2 oder 3 eingeben." ;; no_sudo) echo "Bitte ohne sudo als Desktop-Benutzer ausführen." ;; only_nixos) echo "Dieses Skript ist nur für NixOS bestimmt." ;; need_session) echo "Bitte in einer aktiven Plasma-Sitzung ausführen." ;; busy) echo "Ein anderer Vorgang läuft bereits." ;; p_preflight) echo "Umgebung und Quellen werden geprüft..." ;; p_build) echo "Laufzeitumgebung und Plugins werden erstellt..." ;; p_assets) echo "Windows 11 26H2 Symbole, Cursor und Hintergrundbilder werden vorbereitet..." ;; p_stage) echo "Einstellungen werden gesichert und aktiviert..." ;; p_apply) echo "Darstellung, Materialien und Tastenkombinationen werden angewendet..." ;; p_verify) echo "Aktive Plasma-Shell wird überprüft..." ;; p_done) echo "Installation erfolgreich abgeschlossen" ;; p_uninstall) echo "Ursprüngliche Desktop-Konfiguration wird wiederhergestellt..." ;; p_uninstall_done) echo "Deinstallation abgeschlossen" ;; log_at) echo "Protokolldatei: " ;; failed) echo "Vorgang fehlgeschlagen; Änderungen wurden zurückgesetzt. Protokoll: " ;; esac ;;

        fr:menu_title) printf "Windows 11 Theme for KDE Plasma · Menu d’installation\n1. Sauvegarder et installer proprement\n2. Mettre à niveau et installer\n3. Désinstallation propre\n" ;;
        fr:menu_prompt) printf 'Entrez votre choix [1/2/3] : ' ;;
        fr:*) case "$key" in bad_choice) echo "Veuillez entrer 1, 2 ou 3." ;; no_sudo) echo "Exécutez sans sudo avec votre session utilisateur." ;; only_nixos) echo "Ce script est réservé à NixOS." ;; need_session) echo "Exécutez depuis un terminal Plasma actif." ;; busy) echo "Une autre opération est déjà en cours." ;; p_preflight) echo "Vérification de l’environnement et préparation des sources..." ;; p_build) echo "Compilation et vérification des extensions..." ;; p_assets) echo "Préparation des icônes, curseurs et fonds d’écran 26H2..." ;; p_stage) echo "Sauvegarde et déploiement des composants..." ;; p_apply) echo "Application des thèmes, matériaux et raccourcis..." ;; p_verify) echo "Vérification de Plasma Shell en cours d’exécution..." ;; p_done) echo "Installation terminée avec succès" ;; p_uninstall) echo "Restauration de la configuration d’origine..." ;; p_uninstall_done) echo "Désinstallation terminée" ;; log_at) echo "Journal enregistré dans : " ;; failed) echo "Échec de l’opération ; restauration effectuée. Journal : " ;; esac ;;

        es:menu_title) printf 'Windows 11 Theme for KDE Plasma · Menú de instalación\n1. Respaldar e instalar en limpio\n2. Actualizar e instalar\n3. Desinstalación limpia\n' ;;
        es:menu_prompt) printf 'Seleccione una opción [1/2/3]: ' ;;
        es:*) case "$key" in bad_choice) echo "Introduzca 1, 2 o 3." ;; no_sudo) echo "Ejecute como usuario de escritorio sin sudo." ;; only_nixos) echo "Este script es solo para NixOS." ;; need_session) echo "Ejecute dentro de una sesión activa de Plasma." ;; busy) echo "Ya hay otra operación en curso." ;; p_preflight) echo "Comprobando entorno y preparando código fuente..." ;; p_build) echo "Compilando y verificando complementos..." ;; p_assets) echo "Preparando iconos, cursores y fondos 26H2..." ;; p_stage) echo "Respaldando configuración y aplicando componentes..." ;; p_apply) echo "Aplicando apariencia, materiales y atajos..." ;; p_verify) echo "Verificando Plasma Shell en ejecución..." ;; p_done) echo "Instalación completada correctamente" ;; p_uninstall) echo "Restaurando configuración original del escritorio..." ;; p_uninstall_done) echo "Desinstalación completada" ;; log_at) echo "Registro guardado en: " ;; failed) echo "Error en la operación; se restauró el estado anterior. Registro: " ;; esac ;;

        ru:menu_title) printf 'Windows 11 Theme for KDE Plasma · Меню установки\n1. Резервная копия и чистая установка\n2. Обновление и установка\n3. Чистое удаление и восстановление\n' ;;
        ru:menu_prompt) printf 'Выберите вариант [1/2/3]: ' ;;
        ru:*) case "$key" in bad_choice) echo "Введите 1, 2 или 3." ;; no_sudo) echo "Запускайте от имени пользователя без sudo." ;; only_nixos) echo "Этот сценарий предназначен только для NixOS." ;; need_session) echo "Запустите в активном сеансе Plasma." ;; busy) echo "Другая операция уже выполняется." ;; p_preflight) echo "Проверка окружения и подготовка исходников..." ;; p_build) echo "Сборка и проверка среды выполнения плагинов..." ;; p_assets) echo "Подготовка значков, курсоров и обоев Windows 11 26H2..." ;; p_stage) echo "Резервное копирование и переключение компонентов..." ;; p_apply) echo "Применение оформления, материалов и клавиш..." ;; p_verify) echo "Проверка запущенной оболочки Plasma Shell..." ;; p_done) echo "Установка успешно завершена" ;; p_uninstall) echo "Восстановление исходной конфигурации рабочего стола..." ;; p_uninstall_done) echo "Удаление завершено, настройки восстановлены" ;; log_at) echo "Подробный журнал: " ;; failed) echo "Операция прервана, выполнен откат. Журнал: " ;; esac ;;

        pt_BR:menu_title) printf 'Windows 11 Theme for KDE Plasma · Menu de instalação\n1. Fazer backup e instalação limpa\n2. Atualizar e instalar\n3. Desinstalação limpa\n' ;;
        pt_BR:menu_prompt) printf 'Digite sua escolha [1/2/3]: ' ;;
        pt_BR:*) case "$key" in bad_choice) echo "Digite 1, 2 ou 3." ;; no_sudo) echo "Execute como usuário da área de trabalho, sem sudo." ;; only_nixos) echo "Este script é exclusivo para NixOS." ;; need_session) echo "Execute em uma sessão ativa do Plasma." ;; busy) echo "Outra operação já está em andamento." ;; p_preflight) echo "Verificando ambiente e preparando código-fonte..." ;; p_build) echo "Compilando e verificando plugins da área de trabalho..." ;; p_assets) echo "Preparando ícones, cursores e papéis de parede 26H2..." ;; p_stage) echo "Fazendo backup e alternando componentes..." ;; p_apply) echo "Aplicando aparência, materiais e atalhos..." ;; p_verify) echo "Verificando o Plasma Shell em execução..." ;; p_done) echo "Instalação concluída com sucesso" ;; p_uninstall) echo "Restaurando configuração original da área de trabalho..." ;; p_uninstall_done) echo "Desinstalação concluída" ;; log_at) echo "Log salvo em: " ;; failed) echo "Falha na operação; alterações revertidas. Log: " ;; esac ;;

        it:menu_title) printf 'Windows 11 Theme for KDE Plasma · Menu di installazione\n1. Backup e installazione pulita\n2. Aggiorna e installa\n3. Disinstallazione pulita\n' ;;
        it:menu_prompt) printf 'Inserisci la scelta [1/2/3]: ' ;;
        it:*) case "$key" in bad_choice) echo "Inserisci 1, 2 o 3." ;; no_sudo) echo "Esegui come utente desktop senza sudo." ;; only_nixos) echo "Questo script è solo per NixOS." ;; need_session) echo "Esegui da una sessione Plasma attiva." ;; busy) echo "Un’altra operazione è già in corso." ;; p_preflight) echo "Verifica dell’ambiente e preparazione dei sorgenti..." ;; p_build) echo "Compilazione e verifica dei plugin desktop..." ;; p_assets) echo "Preparazione di icone, cursori e sfondi 26H2..." ;; p_stage) echo "Backup e attivazione dei componenti..." ;; p_apply) echo "Applicazione di aspetto, materiali e scorciatoie..." ;; p_verify) echo "Verifica di Plasma Shell in esecuzione..." ;; p_done) echo "Installazione completata con successo" ;; p_uninstall) echo "Ripristino della configurazione originale..." ;; p_uninstall_done) echo "Disinstallazione completata" ;; log_at) echo "Registro salvato in: " ;; failed) echo "Operazione non riuscita; ripristino eseguito. Registro: " ;; esac ;;

        *)
            case "$key" in
                menu_title) printf 'Windows 11 Theme for KDE Plasma · Setup Menu\n1. Backup & clean install\n2. Upgrade & install\n3. Clean uninstall\n' ;;
                menu_prompt) printf 'Select an option [1/2/3]: ' ;;
                bad_choice) echo "Please enter 1, 2, or 3." ;;
                no_sudo) echo "Run as your KDE desktop user without sudo." ;;
                only_nixos) echo "This installer is only for NixOS." ;;
                need_session) echo "Run inside an active Plasma desktop session." ;;
                busy) echo "Another Windows 11 operation is already running." ;;
                p_preflight) echo "Checking desktop environment and preparing module sources..." ;;
                p_build) echo "Building and verifying desktop plugin runtime..." ;;
                p_assets) echo "Preparing Windows 11 26H2 icons, cursors, and wallpapers..." ;;
                p_stage) echo "Backing up current settings and staging desktop components..." ;;
                p_apply) echo "Applying Windows 11 appearance, materials, and shortcuts..." ;;
                p_verify) echo "Verifying live Plasma Shell and loaded plugins..." ;;
                p_done) echo "Installation and verification complete" ;;
                p_uninstall) echo "Restoring original desktop configuration and cleaning up..." ;;
                p_uninstall_done) echo "Clean uninstall complete; original desktop restored" ;;
                log_at) echo "Detailed log saved to: " ;;
                failed) echo "Operation failed and was safely rolled back. Detailed log: " ;;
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
    local ok="${1:-1}" final_msg="${2:-$(wm_msg p_done)}"
    [ "$WM_PROGRESS_ACTIVE" -eq 1 ] || return 0
    if [ "$ok" -eq 1 ]; then
        wm_progress 100 "$final_msg"
        printf '\n  \033[32m✓\033[0m %s%s\n' "$(wm_msg log_at)" "$WM_INSTALL_LOG" >&3
    else
        printf '\n  \033[31m✗\033[0m %s%s\n' "$(wm_msg failed)" "$WM_INSTALL_LOG" >&4
        tail -n 12 "$WM_INSTALL_LOG" >&4 2>/dev/null || true
    fi
    exec 1>&3 2>&4 3>&- 4>&-
    WM_PROGRESS_ACTIVE=0
}

[ "$EUID" -ne 0 ] || { wm_msg no_sudo >&2; exit 1; }
grep -Eq '^ID="?nixos"?$' /etc/os-release || { wm_msg only_nixos >&2; exit 1; }
[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || { wm_msg need_session >&2; exit 1; }
command -v flock >/dev/null || { echo "Missing flock." >&2; exit 1; }
mkdir -p "$(dirname "$STATE")"
exec 9>"$(dirname "$STATE")/.windows-modern-nixos-test.lock"
flock -n 9 || { wm_msg busy >&2; exit 1; }
action="${1:-}"
if [ "$action" = transparency ]; then
    [ "$#" -le 2 ] || { echo "Usage: install.sh transparency [on|off|refresh]" >&2; exit 2; }
    mode="${2:-status}"
    case "$mode" in on|off|refresh|status) ;; *) echo "Unknown transparency operation." >&2; exit 2 ;; esac
    [ ! -L "$STATE" ] && [ -f "$STATE/owned-state" ] && [ -f "$STATE/original/manifest.json" ] &&
        { [ -s "$STATE/active-build" ] || [ ! -f "$STATE/runtime/wm-build-token" ]; } &&
        [ ! -e "$STATE/pending-uninstall" ] && [ ! -e "$STATE/cleanup-ready" ] &&
        [ ! -f "$STATE/before-uninstall/manifest.json" ] &&
        [ ! -e "$STATE/pending-build" ] && [ ! -L "$STATE/pending-build" ] &&
        [ -x "$STATE/runtime/bin/python3" ] || {
        echo "No complete NixOS test installation, or recovery is pending." >&2
        exit 1
    }
    # Do not overwrite a legacy marker outside the active XDG data tree.
    # The old installer recognized both locations but never migrated them.
    legacy="$HOME/.local/share/windows-modern/transparency-off"
    if [ "$legacy" != "$DATA/windows-modern/transparency-off" ] && { [ -e "$legacy" ] || [ -L "$legacy" ]; }; then
        echo "Legacy transparency marker outside XDG_DATA_HOME; resolve it before changing transparency." >&2
        exit 1
    fi
    if [ "$mode" != status ]; then
        package="$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage)"
        if [ -z "$package" ] && [ -f "$CONFIG/kdedefaults/package" ]; then
            package="$(cat "$CONFIG/kdedefaults/package")"
        fi
        [ "$package" = org.kde.windowsmodern.dark ] || {
            echo "Select the Windows 11 appearance first." >&2; exit 1;
        }
        # Extend an older installation's original backup before the first
        # write to the newly managed marker. No build or layout reset.
        "$STATE/runtime/bin/python3" "$ROOT/scripts/nixos-test-state.py" prepare-transparency \
            --root "$ROOT" --state "$STATE" --profile "$STATE/runtime"
    fi
    export PATH="$STATE/runtime/bin:$PATH"
    WM_NIXOS_TRANSPARENCY=1 exec bash "$ROOT/scripts/install-transparency.sh" "$mode"
fi
variant=dark
clean=0
with_konsole=0
with_dolphin=0
for arg in "$@"; do
    case "$arg" in
        --light) variant=light ;;
        --dark) variant=dark ;;
        --without-konsole|--without-dolphin|--minimal|--full|--with-konsole|--with-dolphin)
            with_konsole=0
            with_dolphin=0 ;;
        --clean) clean=1 ;;
    esac
done
if [ -z "$action" ] || [ "$action" = menu ]; then
    wm_msg menu_title
    read -r -p "$(wm_msg menu_prompt)" action
fi
case "$action" in
    1) action=install; clean=1 ;;
    2) action=auto ;;
    3|uninstall|remove) action=uninstall ;;
    install|all|nixos) action=install ;;
    upgrade|update) action=upgrade ;;
    4|clean-upgrade) action=upgrade; clean=1 ;;
    auto|apply) action=auto ;;
    *) wm_msg bad_choice >&2; exit 2 ;;
esac
systemctl --user cat "$SERVICE" >/dev/null || { echo "未找到 Plasma 用户服务。" >&2; exit 1; }

# Restore only the variables owned by this test. Migrate older backups once.
capture_env() {
    local destination="$1" current
    current="$(systemctl --user show-environment)" || return 1
    printf '%s\n' "$current" | grep -E '^(QT_PLUGIN_PATH|XDG_DATA_DIRS|QML_DISABLE_DISK_CACHE|QT_NO_SYNTHESIZED_BOLD)=' > "$destination" || [ "$?" -eq 1 ]
}
remember_env() {
    if [ ! -f "$STATE/original-env" ]; then
        capture_env "$STATE/original-env" || return 1
    else
        local current=""
        if [ ! -f "$STATE/cache-env-saved" ] || [ ! -f "$STATE/font-env-saved" ]; then
            current="$(systemctl --user show-environment)" || return 1
        fi
        if [ ! -f "$STATE/cache-env-saved" ]; then
            if ! grep -q '^QML_DISABLE_DISK_CACHE=' "$STATE/original-env"; then
                printf '%s\n' "$current" | grep '^QML_DISABLE_DISK_CACHE=' >> "$STATE/original-env" || [ "$?" -eq 1 ]
            fi
        fi
        if [ ! -f "$STATE/font-env-saved" ]; then
            if ! grep -q '^QT_NO_SYNTHESIZED_BOLD=' "$STATE/original-env"; then
                printf '%s\n' "$current" | grep '^QT_NO_SYNTHESIZED_BOLD=' >> "$STATE/original-env" || [ "$?" -eq 1 ]
            fi
        fi
    fi
    touch "$STATE/cache-env-saved" "$STATE/font-env-saved"
}
restore_env() {
    local source="${1:-$STATE/original-env}"
    [ -f "$source" ] || return 0
    local key line result=0
    for key in QT_PLUGIN_PATH XDG_DATA_DIRS QML_DISABLE_DISK_CACHE QT_NO_SYNTHESIZED_BOLD; do
        line="$(grep -m1 "^$key=" "$source" || true)"
        if [ -n "$line" ]; then
            systemctl --user set-environment "$line" || result=1
        else
            systemctl --user unset-environment "$key" || result=1
        fi
    done
    return "$result"
}
set_profile_env() {
    local plugin="$1" old_qt old_data qt data
    old_qt="$(sed -n 's/^QT_PLUGIN_PATH=//p' "$STATE/original-env")"
    old_data="$(sed -n 's/^XDG_DATA_DIRS=//p' "$STATE/original-env")"
    old_data="${old_data:-/run/current-system/sw/share:/usr/local/share:/usr/share}"
    qt="$plugin${old_qt:+:$old_qt}"
    data="$PROFILE/share:$old_data"
    mkdir -p "$CONFIG/environment.d" "$CONFIG/systemd/user/$SERVICE.d"
    # systemd environment.d also makes the runtime available on the next login.
    printf 'QT_PLUGIN_PATH=%s\nXDG_DATA_DIRS=%s\nQML_DISABLE_DISK_CACHE=1\nQT_NO_SYNTHESIZED_BOLD=1\n' "$qt" "$data" > "$CONFIG/environment.d/90-windows-modern-test.conf"
    printf '[Service]\nEnvironment="QT_PLUGIN_PATH=%s"\nEnvironment="XDG_DATA_DIRS=%s"\nEnvironment="QML_DISABLE_DISK_CACHE=1"\nEnvironment="QT_NO_SYNTHESIZED_BOLD=1"\n' \
        "$qt" "$data" > "$CONFIG/systemd/user/$SERVICE.d/90-windows-modern-test.conf"
    systemctl --user daemon-reload
    systemctl --user set-environment "QT_PLUGIN_PATH=$qt" "XDG_DATA_DIRS=$data" "QML_DISABLE_DISK_CACHE=1" "QT_NO_SYNTHESIZED_BOLD=1"
}
wait_shell() {
    for _ in {1..30}; do
        if busctl --user status org.kde.plasmashell >/dev/null 2>&1; then return 0; fi
        sleep 1
    done
    echo "Plasma Shell 启动失败。" >&2
    return 1
}
start_shell() {
    # Planned stops/starts also count towards the unit start limit.
    systemctl --user reset-failed "$SERVICE" || return 1
    systemctl --user start "$SERVICE" || return 1
    wait_shell
}
stop_shell() { systemctl --user stop "$SERVICE"; }
unload_corners_effects() {
    local eff
    for eff in $(busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects loadedEffects 2>/dev/null | grep -oE 'kwin_effect_windowsmodern_corners[_0-9a-f]*' || true) kwin_effect_windowsmodern_corners; do
        busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects unloadEffect s "$eff" >/dev/null 2>&1 || true
    done
}
strip_corners_plugin_keys() {
    [ -f "$CONFIG/kwinrc" ] && [ ! -L "$CONFIG/kwinrc" ] || return 0
    local key
    for key in $(grep -oE '^kwin_effect_windowsmodern_corners[_0-9a-f]*Enabled' "$CONFIG/kwinrc" 2>/dev/null || true); do
        kwriteconfig6 --file kwinrc --group Plugins --key "$key" --delete >/dev/null 2>&1 || true
    done
}
unload_scripts() {
    for id in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
        busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$id" >/dev/null 2>&1 || true
    done
    unload_corners_effects
}
restore_original() {
    local result=0
    local shortcut_typelib="${WM_UNINSTALL_TYPELIB:-${GI_TYPELIB_PATH:-}}"
    if [ -z "${WM_UNINSTALL_TYPELIB:-}" ] && [ -n "${PROFILE:-}" ] && [ -f "$PROFILE/wm-gi-typelib-path" ]; then
        shortcut_typelib="$(cat "$PROFILE/wm-gi-typelib-path")${shortcut_typelib:+:$shortcut_typelib}"
    fi
    [ -f "$STATE/original/manifest.json" ] || return 0
    export WM_SHORTCUT_BACKUP="$STATE/shortcut-backup.json"
    GI_TYPELIB_PATH="$shortcut_typelib" "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" restore --group apps || result=1
    GI_TYPELIB_PATH="$shortcut_typelib" "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" restore --group shortcuts || result=1
    unload_scripts
    stop_shell || return 1
    if ! "$PYTHON" "$ROOT/scripts/nixos-test-state.py" restore --root "$ROOT" --state "$STATE" --profile "$PROFILE"; then
        start_shell || true
        return 1
    fi
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f "$DATA/fonts" >/dev/null 2>&1 || true
    fi
    systemctl --user daemon-reload || result=1
    restore_env || result=1
    kbuildsycoca6 --noincremental >/dev/null || result=1
    busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null || result=1
    start_shell || result=1
    return "$result"
}
cleanup_state() {
    # Keep one durable receipt until the last entry is gone. A signal or a
    # read-only directory must not strand an anonymous partial backup tree.
    [ -d "$STATE" ] && [ ! -L "$STATE" ] || return 1
    local receipt="$STATE/cleanup-ready"
    [ ! -L "$receipt" ] || return 1
    if [ -f "$STATE/owned-state" ] && [ ! -L "$STATE/owned-state" ]; then
        local temp
        temp="$(mktemp "$STATE/.cleanup.XXXXXX")" || return 1
        printf '%s\n' windows-modern-nixos-cleanup-v1 > "$temp" || return 1
        mv -T -- "$temp" "$receipt" || return 1
    elif ! grep -Fxq windows-modern-nixos-cleanup-v1 "$receipt"; then
        return 1
    fi
    find -P "$STATE" -type d -exec chmod u+rwx -- {} + || return 1
    find -P "$STATE" -mindepth 1 -maxdepth 1 ! -name cleanup-ready -exec rm -rf -- {} + || return 1
    rm -- "$receipt" && rmdir -- "$STATE"
}

# Older versions could successfully restore the desktop, copy its snapshot
# to the backup directory, then partially fail to delete the read-only
# logout tree. If the ownership marker has already been removed, do not
# guess that an unknown directory is disposable: preserve the recognized
# residue beside the backups and free the active test path.
recover_legacy_residue() {
    [ ! -L "$STATE" ] || { echo "测试目录是符号链接，拒绝操作。" >&2; return 1; }
    [ -e "$STATE" ] || return 0
    [ -f "$STATE/owned-state" ] && return 0
    [ -d "$STATE" ] && [ ! -f "$STATE/original/manifest.json" ] || return 1
    if [ ! -d "$STATE/staged-shell" ] && [ ! -d "$STATE/original/files" ]; then
        echo "无法确认旧测试目录的来源，已保留。" >&2
        return 1
    fi
    local backups
    backups="$(dirname "$STATE")/windows-modern-nixos-backups"
    local archived saved
    [ -d "$backups" ] || return 1
    archived="$(find -P "$backups" -mindepth 3 -maxdepth 3 -type f -path '*/original/manifest.json' -print -quit)" || return 1
    [ -n "$archived" ] || { echo "未找到已保存的原始备份，保留旧目录。" >&2; return 1; }
    saved="$(mktemp -d "$backups/legacy-cleanup.XXXXXX")" || return 1
    mv -T -- "$STATE" "$saved/residue" || return 1
    printf '旧版清理残留已隔离：%s\n' "$saved/residue"
}

finish_cleanup() {
    # Save the original snapshot before removing test files or GC roots.
    # Explicitly check every command: rollback runs with errexit disabled.
    local backups
    backups="$(dirname "$STATE")/windows-modern-nixos-backups"
    mkdir -p "$backups" || return 1
    local saved
    saved="$(mktemp -d "$backups/$(date +%Y%m%d-%H%M%S).XXXXXX")" || return 1
    cp -a "$STATE/original" "$saved/" || return 1
    [ -f "$saved/original/manifest.json" ] || return 1
    if [ -d "$STATE/before-uninstall" ]; then
        cp -a "$STATE/before-uninstall" "$saved/" || return 1
    fi
    if [ -f "$STATE/pending-build" ]; then
        local token build
        token="$(cat "$STATE/pending-build")" || return 1
        [[ "$token" =~ ^run\.[a-zA-Z0-9]+$ ]] || return 1
        build="$STATE/builds/$token"
        if [ -f "$build/previous/manifest.json" ]; then
            cp -a "$build/previous" "$build/previous-env" "$build/previous-runtime" "$saved/" || return 1
        fi
    fi
    printf '原始备份保留于：%s\n' "$saved"
    cleanup_state || return 1
}

if [ -e "$STATE/cleanup-ready" ] || [ -L "$STATE/cleanup-ready" ]; then
    if [ -L "$STATE" ] || [ -L "$STATE/cleanup-ready" ] ||
       [ ! -f "$STATE/cleanup-ready" ] || ! grep -Fxq windows-modern-nixos-cleanup-v1 "$STATE/cleanup-ready"; then
        echo "清理记录无效，已保留原始备份和安装目录。" >&2
        exit 1
    fi
    cleanup_state
elif [ -d "$STATE" ] && [ ! -L "$STATE" ] && [ ! -f "$STATE/owned-state" ]; then
    # Covers interruption between unlinking the final receipt and rmdir.
    rmdir -- "$STATE" 2>/dev/null || true
fi
recover_legacy_residue || {
    echo "无法安全处理旧测试目录，未修改桌面。" >&2
    exit 1
}

# Each build has its own stable GC root. Keep the active runtime until a
# verified upgrade commits. Never remove shared Nix store objects.
remove_build_dir() {
    local d="$1"
    [ -d "$d" ] && [ ! -L "$d" ] && [ -f "$d/owned-build" ] || return 1
    find -P "$d" -type d -exec chmod u+rwx -- {} + || return 1
    rm -rf -- "$d" || return 1
    [ ! -e "$d" ]
}
restore_previous_version() {
    local d="$1" old oldpython result=0
    [ -f "$d/previous-runtime" ] && [ -f "$d/previous-env" ] || return 1
    old="$(cat "$d/previous-runtime")" || return 1
    case "$old" in /nix/store/*) ;; *) return 1 ;; esac
    oldpython="$old/bin/python3"
    [ -x "$oldpython" ] || return 1
    unload_corners_effects
    stop_shell || return 1
    if [ -f "$d/previous/manifest.json" ]; then
        "$oldpython" "$ROOT/scripts/nixos-test-state.py" restore-upgrade --root "$ROOT" --state "$STATE" --profile "$old" --upgrade-backup "$d/previous" || { start_shell || true; return 1; }
    fi
    # Even if one restoration step fails, attempt to bring the shell back.
    # Retain the recovery marker and both build roots until every step passes.
    ln -sfn "$old" "$STATE/runtime" || result=1
    systemctl --user daemon-reload || result=1
    restore_env "$d/previous-env" || result=1
    kbuildsycoca6 --noincremental >/dev/null || result=1
    busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null || result=1
    if [ -f "$old/wm-token-roundedcorners" ]; then
        local old_ctok old_cid
        old_ctok="$(cat "$old/wm-token-roundedcorners" 2>/dev/null || true)"
        if [ "${#old_ctok}" -ge 16 ]; then
            old_cid="kwin_effect_windowsmodern_corners_${old_ctok:0:16}"
            if [ "$(kreadconfig6 --file kwinrc --group Plugins --key "${old_cid}Enabled")" != "false" ]; then
                busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s "$old_cid" >/dev/null 2>&1 || true
            fi
        fi
    fi
    start_shell || result=1
    [ "$result" -eq 0 ] || return 1
    if [ -f "$old/wm-build-token" ]; then
        cat "$old/wm-build-token" > "$d/active-marker" || return 1
        mv -T -- "$d/active-marker" "$STATE/active-build" || return 1
    else
        # Installations predating per-build tokens never had this marker.
        rm -f -- "$STATE/active-build" || return 1
    fi
    rm -f -- "$STATE/pending-build" || return 1
    echo "已恢复升级前的运行时和桌面配置：$old"
}
# Uninstall and clean upgrades restore the original snapshot directly. They
# do not need to start a failing intermediate version first.
if [ "$action" != uninstall ] && [ "$clean" -eq 0 ] &&
   [ ! -f "$STATE/pending-uninstall" ] && [ -f "$STATE/pending-build" ]; then
    pending="$(cat "$STATE/pending-build")"
    if [[ ! "$pending" =~ ^run\.[a-zA-Z0-9]+$ ]] ||
       ! restore_previous_version "$STATE/builds/$pending"; then
        echo "上次升级中断，恢复未完成；保留全部备份。" >&2
        exit 1
    fi
fi

clean_uncommitted_state() {
    if [ -e "$STATE/active-build" ] || [ -e "$STATE/pending-uninstall" ] || [ -e "$STATE/pending-build" ]; then
        echo "安装记录缺少原始备份清单，已保留恢复数据：$STATE" >&2
        return 1
    fi
    if [ -L "$STATE/runtime" ] && ! systemctl --user is-active --quiet "$SERVICE"; then
        start_shell || return 1
    fi
    cleanup_state
}

uninstall_current() (
    if [ ! -f "$STATE/original/manifest.json" ]; then
        if [ -f "$STATE/owned-state" ]; then
            clean_uncommitted_state || exit 1
            echo "已清理未完成安装的构建链接和临时资源。"
        else
            echo "没有本脚本的安装记录，不删除其他安装或系统文件。"
        fi
        exit 0
    fi
    PROFILE="$(readlink -f "$STATE/runtime")"
    PYTHON="$PROFILE/bin/python3"
    [ -x "$PYTHON" ] || { echo "测试运行时缺失，保留备份以免丢失原配置。" >&2; exit 1; }
    WM_UNINSTALL_TYPELIB="${GI_TYPELIB_PATH:-}"
    if [ -f "$PROFILE/wm-gi-typelib-path" ]; then
        WM_UNINSTALL_TYPELIB="$(cat "$PROFILE/wm-gi-typelib-path")${WM_UNINSTALL_TYPELIB:+:$WM_UNINSTALL_TYPELIB}"
    fi
    remember_env
    touch "$STATE/pending-uninstall"
    stop_shell
    if ! GI_TYPELIB_PATH="$WM_UNINSTALL_TYPELIB" "$PYTHON" "$ROOT/scripts/nixos-test-state.py" snapshot-current --root "$ROOT" --state "$STATE" --profile "$PROFILE"; then
        start_shell || true
        echo "卸载前备份失败，未删除测试文件。" >&2
        exit 1
    fi
    restore_original || { echo "恢复未完成，已保留全部备份；请重新运行选项 3。" >&2; exit 1; }
    finish_cleanup
    echo "已卸载测试安装，原始桌面配置已恢复。"
)

if [ "$action" = uninstall ]; then
    wm_begin_progress
    trap 'rc=$?; if [ "$rc" -ne 0 ]; then wm_end_progress 0; fi' EXIT
    wm_progress 20 "$(wm_msg p_uninstall)"
    uninstall_current
    trap - EXIT
    wm_end_progress 1 "$(wm_msg p_uninstall_done)"
    exit 0
fi

wm_begin_progress
trap 'rc=$?; if [ "$rc" -ne 0 ]; then wm_end_progress 0; fi' EXIT
wm_progress 6 "$(wm_msg p_preflight)"

if [ -f "$STATE/original/manifest.json" ]; then
    # Old failed first installs have a manifest and runtime, but no committed
    # build. Old interrupted uninstalls may already have a before-uninstall
    # snapshot. That snapshot is created only during explicit removal.
    if [ "$clean" -eq 1 ] ||
       { [ -f "$STATE/runtime/wm-build-token" ] && [ ! -s "$STATE/active-build" ]; } ||
       [ -f "$STATE/pending-uninstall" ] || [ -f "$STATE/before-uninstall/manifest.json" ]; then
        echo "正在用原始备份恢复桌面，恢复完成后执行清洁安装。"
        uninstall_current
        action=install
    elif [ "$action" = auto ]; then
        action=upgrade
    fi
elif [ "$action" = auto ]; then
    action=install
fi

if [ "$action" = install ] && [ ! -f "$STATE/original/manifest.json" ] && [ -f "$STATE/owned-state" ]; then
    clean_uncommitted_state
fi

upgrading=0
if [ "$action" = upgrade ]; then
    [ -f "$STATE/original/manifest.json" ] || {
        echo "没有有效的测试安装记录。请重新运行并选择 1 初次安装。" >&2; exit 1;
    }
    upgrading=1
    old_profile="$(readlink -f "$STATE/runtime")"
    [ -x "$old_profile/bin/python3" ] || { echo "旧测试运行时缺失，保留备份，停止升级。" >&2; exit 1; }
    echo "增量升级：保留现有任务栏及原始卸载备份。"
    echo "当前运行时：$old_profile"
elif [ -f "$STATE/original/manifest.json" ]; then
    echo "已检测到现有安装，请运行菜单选择 1（备份清洁并安装）、2（升级并安装）或 3（执行清洁卸载）。" >&2
    exit 1
fi

# A Git/source checkout has ignored generated package files; archives
# already contain the complete native payload. Use an ephemeral interpreter
# on NixOS rather than requiring a permanent Python installation.
if [ -f "$ROOT/core/source-map.json" ]; then
    if command -v python3 >/dev/null; then
        python3 -I "$ROOT/scripts/materialize-modules.py" --prepare
    elif [ "$upgrading" -eq 1 ]; then
        "$old_profile/bin/python3" -I "$ROOT/scripts/materialize-modules.py" --prepare
    else
        # shellcheck disable=SC2016
        WM_MODULE_ROOT="$ROOT" nix-shell -p python3 --run 'python3 -I "$WM_MODULE_ROOT/scripts/materialize-modules.py" --prepare'
    fi
fi

# Validate the extracted source before creating a build or touching the desktop.
# No legacy nix-hash invocation on a directory or locale-sensitive path.
for required in nix/test-runtime.nix scripts/nixos-test-state.py scripts/verify-nixos-runtime.py \
    scripts/import-cursor-assets.py \
    app-decorations/kvantum/live-reload-1.1.9.patch \
    plasma/applets/org.kde.windowsmodern.systemtray/CMakeLists.txt \
    plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/main.qml \
    plasma/applets/org.kde.windowsmodern.icontasks/CMakeLists.txt \
    plasma/applets/org.kde.windowsmodern.icontasks/contents/ui/main.qml \
    plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/main.qml \
    plasma/applets/org.kde.windowsmodern.digitalclock/contents/ui/main.qml \
    plasma/kwineffects/org.kde.windowsmodern.roundedcorners/CMakeLists.txt \
    plasma/kwineffects/org.kde.windowsmodern.roundedcorners/cornerseffect.cpp; do
    [ -s "$ROOT/$required" ] || {
        printf '测试包缺少源码：%s\n未修改桌面。请完整解压 ZIP。\n' "$ROOT/$required" >&2
        exit 1
    }
done

for cmd in nix-build nix systemctl busctl plasmashell plasma-apply-lookandfeel plasma-apply-wallpaperimage \
           plasma-apply-colorscheme plasma-apply-desktoptheme kwriteconfig6 kreadconfig6 kbuildsycoca6; do
    command -v "$cmd" >/dev/null || { echo "缺少当前 Plasma 系统命令：$cmd" >&2; exit 1; }
done
if ! systemctl --user is-active --quiet "$SERVICE"; then
    start_shell || { echo "Plasma 桌面服务启动失败，已停止安装。" >&2; exit 1; }
fi
verify_panel_layout() {
    local id layout="$CONFIG/plasma-org.kde.plasma.desktop-appletsrc"
    for id in org.kde.windowsmodern.startmenu org.kde.windowsmodern.systemtray \
              org.kde.windowsmodern.icontasks org.kde.windowsmodern.digitalclock org.kde.windowsmodern.showdesktop; do
        if ! grep -Fxq "plugin=$id" "$layout"; then
            echo "任务栏布局缺少 $id。运行 bash install.sh auto --clean 重建主题任务栏。" >&2
            return 1
        fi
    done
}
if [ "$upgrading" -eq 1 ]; then
    verify_panel_layout
fi
konsole_version=""
if [ "$with_konsole" -eq 1 ]; then
    command -v konsole >/dev/null || { echo "缺少系统 Konsole，无法匹配终端插件版本。" >&2; exit 1; }
    konsole_version="$(LC_ALL=C konsole --version | sed -n 's/^konsole \([0-9][0-9.]*\)$/\1/p')"
    [[ "$konsole_version" =~ ^26\.08\.[0-9]+$ ]] || {
        printf '终端插件仅支持 Konsole 26.08.x，当前版本：%s。未修改桌面。\n' "${konsole_version:-unknown}" >&2
        exit 1
    }
    for required in nix/konsole-chrome.nix app-decorations/konsole/{CMakeLists.txt,windowsmodernchrome.cpp,windowsmodernchrome.in.json,captionsnapbridge.cpp,captionsnapbridge.h,chromeshadow.cpp,chromeshadow.h}; do
        [ -s "$ROOT/$required" ] || { printf '测试包缺少终端源码：%s\n' "$required" >&2; exit 1; }
    done
fi
dolphin_version=""
if [ "$with_dolphin" -eq 1 ]; then
    command -v dolphin >/dev/null || { echo "缺少系统 Dolphin，无法匹配文件管理器补丁版本。" >&2; exit 1; }
    dolphin_version="$(LC_ALL=C dolphin --version | sed -n 's/^dolphin \([0-9][0-9.]*\)$/\1/p')"
    [[ "$dolphin_version" =~ ^26\.08\.[0-9]+$ ]] || {
        printf 'Explorer 补丁仅支持 Dolphin 26.08.x，当前版本：%s。未修改桌面。\n' "${dolphin_version:-unknown}" >&2
        exit 1
    }
    for required in nix/dolphin-chrome.nix app-decorations/dolphin/{statusbar-margins.patch,tab-controls.patch,explorer-chrome.patch,compact-contextmenu.patch}; do
        [ -s "$ROOT/$required" ] || { printf '测试包缺少 Dolphin 补丁源码：%s\n' "$required" >&2; exit 1; }
    done
fi
umask 077
if [ -e "$STATE" ] && [ ! -f "$STATE/owned-state" ]; then
    echo "测试目录已存在但没有本脚本的所有权记录：$STATE" >&2
    exit 1
fi
mkdir -p "$STATE/builds"
touch "$STATE/owned-state"
BUILD_DIR="$(mktemp -d "$STATE/builds/run.XXXXXXXXXXXX")"
touch "$BUILD_DIR/owned-build"
BUILD_TOKEN="$(basename "$BUILD_DIR")"
source_revision=unknown
if [ -f "$ROOT/INTEGRATION-BUILD" ]; then
    source_revision="$(head -n 1 "$ROOT/INTEGRATION-BUILD")"
elif command -v git >/dev/null && git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    source_revision="$(git -C "$ROOT" rev-parse HEAD)"
fi
printf '源码版本：%s\n构建编号：%s\n' "$source_revision" "$BUILD_TOKEN"
# Before switching, a failed build or resource import cannot affect the
# active desktop; remove only this attempt's own GC root and staging.
trap 'rc=$?; if [ "$rc" -ne 0 ]; then remove_build_dir "$BUILD_DIR" || true; wm_end_progress 0; fi' EXIT
# Prefer the exact nixpkgs revision of the running system, then its pinned
# registry/channel. The build expression and ABI check reject mismatches.
version="$(plasmashell --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1)"
[ -n "$version" ] || { echo "无法获取当前 Plasma 版本。" >&2; exit 1; }
revision="$(nixos-version --json 2>/dev/null | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p' || true)"
nixpkgs=""
if [ -n "$revision" ]; then
    nixpkgs="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --impure \
        --expr "(builtins.getFlake \"github:NixOS/nixpkgs/$revision\").outPath" 2>/dev/null || true)"
fi
if [ -z "$nixpkgs" ]; then
    nixpkgs="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --impure \
        --expr '(builtins.getFlake "nixpkgs").outPath' 2>/dev/null || true)"
fi
if [ -z "$nixpkgs" ]; then nixpkgs="$(nix-instantiate --find-file nixpkgs 2>/dev/null || true)"; fi
[ -d "$nixpkgs" ] || { echo "找不到当前系统对应的 nixpkgs。" >&2; exit 1; }
wm_progress 22 "$(wm_msg p_build)"
echo "检查 Plasma $version 构建输入，只构建源码或依赖变化的插件……"
nix-build "$ROOT/nix/test-runtime.nix" --argstr nixpkgsPath "$nixpkgs" --argstr plasmaVersion "$version" \
    --argstr buildToken "$BUILD_TOKEN" --argstr konsoleVersion "$konsole_version" \
    --argstr dolphinVersion "$dolphin_version" --out-link "$BUILD_DIR/runtime"
PROFILE="$(readlink -f "$BUILD_DIR/runtime")"
[ "$(cat "$PROFILE/wm-build-token")" = "$BUILD_TOKEN" ] || { echo "构建编号错误，拒绝旧运行时。" >&2; exit 1; }
printf '新运行时：%s\n' "$PROFILE"
if [ "$upgrading" -eq 1 ] && [ "$PROFILE" = "$old_profile" ]; then
    echo "新旧运行时路径相同，拒绝继续安装。" >&2; exit 1
fi
PYTHON="$PROFILE/bin/python3"
# Source checkouts carry the canonical module map; installation archives
# contain only self-contained native mirrors. Do not deploy stale ones.
if [ -f "$ROOT/core/source-map.json" ]; then
    "$PYTHON" -I "$ROOT/scripts/materialize-modules.py" --check
fi
export PATH="$PROFILE/bin:$PATH"
GI_TYPELIB_PATH="$(cat "$PROFILE/wm-gi-typelib-path")${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}"
export GI_TYPELIB_PATH
"$PYTHON" -c 'from gi.repository import Gio, GLib; import PIL, fontTools'
"$PYTHON" "$ROOT/scripts/check-startmenu-keys.py"
prefix="$(cat "$PROFILE/wm-qt-plugin-prefix")"
# The runtime is a symlinkJoin of Plasma, Qt and every plugin dependency.
# Expose only our four custom plugins and the selected Kvantum style.
# Never expose competing QPA/style plugins from unrelated dependencies.
plugin="$BUILD_DIR/custom-qt-plugins"
mkdir -p "$plugin/plasma/applets" "$plugin/plasma/containmentactions" "$plugin/kwin/effects/plugins"
for relative_plugin in \
    plasma/applets/org.kde.windowsmodern.systemtray.so \
    plasma/applets/org.kde.windowsmodern.icontasks.so \
    plasma/containmentactions/org.kde.windowsmodern.contextmenu.so \
    kwin/effects/plugins/kwin_effect_windowsmodern_corners.so; do
    source_plugin="$PROFILE/$prefix/$relative_plugin"
    [ -s "$source_plugin" ] || {
        printf '测试运行时缺少插件：%s\n' "$relative_plugin" >&2
        exit 1
    }
    ln -s "$source_plugin" "$plugin/$relative_plugin"
done
mkdir -p "$plugin/styles"
kvantum_style_found=0
for style in "$PROFILE/$prefix/styles/"*kvantum*.so; do
    [ -f "$style" ] || continue
    ln -s "$style" "$plugin/styles/$(basename "$style")"
    kvantum_style_found=1
done
[ "$kvantum_style_found" -eq 1 ] || {
    echo "Kvantum runtime style plugin is missing." >&2
    exit 1
}
kvantum_reload="$(cat "$PROFILE/wm-kvantum-reload")"
case "$kvantum_reload" in
    live-reload:1.1.9) printf 'Kvantum 测试运行时：1.1.9 实时重载补丁\n' ;;
    stock:*) printf 'Kvantum 测试运行时：%s（同名样式实时重载未接入）\n' "${kvantum_reload#stock:}" ;;
    *) echo "Kvantum 运行时标记无效，拒绝切换桌面。" >&2; exit 1 ;;
esac
if [ "$with_konsole" -eq 1 ]; then
    konsole_package="$(cat "$PROFILE/wm-konsole-package")"
    if [[ "$konsole_package" != /nix/store/* ]] ||
       [ ! -x "$konsole_package/bin/konsole" ] ||
       [ ! -x "$PROFILE/bin/windows-modern-konsole" ] ||
       [ ! -s "$konsole_package/$prefix/konsoleplugins/konsole_windowsmodernchrome.so" ]; then
        echo "终端程序或插件未完整构建，拒绝切换桌面。" >&2
        exit 1
    fi
    printf '终端测试包：%s\n' "$konsole_package"
fi
if [ "$with_dolphin" -eq 1 ]; then
    dolphin_package="$(cat "$PROFILE/wm-dolphin-package")"
    if [[ "$dolphin_package" != /nix/store/* ]] ||
       [ ! -x "$dolphin_package/bin/dolphin" ] ||
       [ ! -x "$PROFILE/bin/windows-modern-dolphin" ]; then
        echo "Explorer 文件管理器测试包未完整构建，拒绝切换桌面。" >&2
        exit 1
    fi
    printf '文件管理器测试包：%s\n' "$dolphin_package"
fi
tray="$plugin/plasma/applets/org.kde.windowsmodern.systemtray.so"
tasks="$plugin/plasma/applets/org.kde.windowsmodern.icontasks.so"
menu="$plugin/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
corners="$plugin/kwin/effects/plugins/kwin_effect_windowsmodern_corners.so"
if [[ ! -s "$tray" || ! -s "$tasks" || ! -s "$menu" || ! -s "$corners" ]]; then
    echo "C++ 插件未完整构建。" >&2
    exit 1
fi
tray_token="$(cat "$PROFILE/wm-token-systemtray")"
tasks_token="$(cat "$PROFILE/wm-token-icontasks")"
menu_token="$(cat "$PROFILE/wm-token-contextmenu")"
corners_token="$(cat "$PROFILE/wm-token-roundedcorners")"
corners_id="kwin_effect_windowsmodern_corners_${corners_token:0:16}"
verify_args=(--tray-token "$tray_token" --tasks-token "$tasks_token" --tray "$tray" --tasks "$tasks" --menu "$menu" --menu-token "$menu_token" --corners "$corners" --corners-token "$corners_token")
"$PYTHON" "$ROOT/scripts/verify-nixos-runtime.py" "${verify_args[@]}"
printf '系统托盘源码及 ABI 标识：%s\n任务栏源码及 ABI 标识：%s\n窗口圆角源码及 ABI 标识：%s\n' "$tray_token" "$tasks_token" "$corners_token"
printf '系统托盘构建输入：%s\n任务栏构建输入：%s\n' "$(cat "$PROFILE/wm-source-systemtray")" "$(cat "$PROFILE/wm-source-icontasks")"

# Exact Qt/Plasma library paths must agree with the live shell, not just
# their major version. An incompatible update is stopped before any settings change.
pid="$(systemctl --user show "$SERVICE" -p MainPID --value)"
"$PYTHON" - "$pid" "$tray" "$tasks" "$menu" "$corners" <<'PY'
import pathlib, re, subprocess, sys
pid, *plugins = sys.argv[1:]
maps = pathlib.Path("/proc", pid, "maps").read_text()
for plugin in plugins:
    out = subprocess.check_output(["ldd", plugin], text=True)
    if "not found" in out:
        raise SystemExit("Missing plugin dependency: " + out)
    for stem in ("libQt6Core.so", "libPlasma.so", "libKF6CoreAddons.so"):
        match = re.search(r"^\s*" + re.escape(stem) + r"\S*\s+=>\s+(\S+)", out, re.M)
        if match:
            path = str(pathlib.Path(match[1]).resolve())
            if path not in maps:
                raise SystemExit("Runtime ABI differs from live Plasma: " + path)
PY
# Original Windows 11 26H2 assets (icons, icons-light, fonts, wallpapers,
# sounds, cursors, and shell artwork) are prepared and cryptographically
# verified outside the live desktop. Fails closed if any asset is missing.
wm_progress 48 "$(wm_msg p_assets)"
WM_NATIVE_ASSETS_DIR="$STATE/native" \
WM_CURSOR_ASSETS_DIR="$STATE/cursors" \
WM_SHELL_ASSETS_DIR="$STATE/shell-assets" \
    bash "$ROOT/scripts/prepare-native-assets.sh"
# The titlebar uses these imported SVGs directly, not the stock theme.
if [ "$with_konsole" -eq 1 ]; then
    for glyph in window-minimize-symbolic window-maximize-symbolic window-restore-symbolic \
                 window-close-symbolic tab-new-symbolic go-down-symbolic \
                 go-previous-symbolic go-next-symbolic; do
        [ -s "$STATE/native/icons/actions/$glyph.svg" ] || {
            printf '终端插件缺少原版图标：%s.svg\n' "$glyph" >&2
            exit 1
        }
    done
fi
if [ "$with_dolphin" -eq 1 ]; then
    for glyph in tab-new-symbolic wm-show-more-options-symbolic wm-context-new-symbolic; do
        [ -s "$STATE/native/icons/actions/$glyph.svg" ] || {
            printf 'Explorer 补丁缺少原版图标：%s.svg\n' "$glyph" >&2
            exit 1
        }
    done
fi
# Verify both original wallpaper packages, cursor theme, and shell assets.
for name in Windows-modern Windows-modern-lock; do
    "$PYTHON" -I "$ROOT/scripts/check-native-wallpaper.py" "$STATE/native" "$STATE/native/wallpapers/$name" "$name"
done
"$PYTHON" -I "$ROOT/scripts/check-native-icon-import.py" --check-light "$STATE/native" "$ROOT/scripts/native-assets-map.json"
"$PYTHON" -I "$ROOT/scripts/import-cursor-assets.py" --verify "$STATE/cursors" >/dev/null
"$PYTHON" -I "$ROOT/scripts/import-shell-assets.py" --verify "$STATE/shell-assets" >/dev/null
# A successful build/import is not a configuration change. Back up the
# running desktop after stopping the shell so its final settings are flushed.
remember_env
upgrade_args=()
if [ "$upgrading" -eq 1 ]; then
    printf '%s\n' "$old_profile" > "$BUILD_DIR/previous-runtime"
    capture_env "$BUILD_DIR/previous-env"
    upgrade_args=(--upgrade-backup "$BUILD_DIR/previous")
fi
rollback() {
    local rc="${1:-$?}"
    trap - ERR EXIT INT TERM
    set +e
    echo "安装未完成，正在恢复安装前的桌面……" >&2
    if [ "$upgrading" -eq 1 ]; then
        if restore_previous_version "$BUILD_DIR"; then
            remove_build_dir "$BUILD_DIR" || echo "失败构建残留：$BUILD_DIR" >&2
        else
            echo "升级回滚失败，保留原始和升级前备份：$STATE" >&2
        fi
    elif [ -f "$STATE/original/manifest.json" ]; then
        touch "$STATE/pending-uninstall"
        restore_original && finish_cleanup || echo "自动恢复失败，备份已保留：$STATE" >&2
    else
        start_shell || true
        remove_build_dir "$BUILD_DIR" || true
    fi
    wm_end_progress 0
    exit "$rc"
}
# Run destructive rollback once in the main shell, including signals.
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'rc=$?; if [ "$rc" -ne 0 ]; then rollback "$rc"; fi' EXIT
# Publish recovery information only after replacing the pre-build cleanup
# trap. A failure here must never delete the build named by pending-build.
if [ "$upgrading" -eq 1 ]; then
    printf '%s\n' "$(basename "$BUILD_DIR")" > "$BUILD_DIR/pending-marker"
    mv -T -- "$BUILD_DIR/pending-marker" "$STATE/pending-build"
else
    # Keep the recovery interpreter reachable even if the first installation
    # fails between creating its original manifest and switching the shell.
    ln -sfn "$PROFILE" "$STATE/runtime"
fi
echo "正在自动备份原始桌面配置和将被替换的资源……"
wm_progress 68 "$(wm_msg p_stage)"
corners_user_disabled=0
if [ "$upgrading" -eq 1 ] && [ -f "$CONFIG/kwinrc" ]; then
    if [ "$(kreadconfig6 --file kwinrc --group Plugins --key kwin_effect_windowsmodern_cornersEnabled)" = "false" ]; then
        corners_user_disabled=1
    else
        for prev_ckey in $(grep -oE '^kwin_effect_windowsmodern_corners_[0-9a-f]{16}Enabled' "$CONFIG/kwinrc" 2>/dev/null || true); do
            if [ "$(kreadconfig6 --file kwinrc --group Plugins --key "$prev_ckey")" = "false" ]; then
                corners_user_disabled=1
            fi
        done
    fi
fi
unload_corners_effects
stop_shell
"$PYTHON" "$ROOT/scripts/nixos-test-state.py" install --root "$ROOT" --state "$STATE" --profile "$PROFILE" "${upgrade_args[@]}"
"$PYTHON" "$ROOT/scripts/nixos-test-state.py" verify-sources --root "$ROOT" --state "$STATE" --profile "$PROFILE" --before-materials
if [ "$upgrading" -eq 1 ]; then
    # Migrate the old light package identity before Plasma starts reading it.
    bash "$ROOT/scripts/theme/switch-mode.sh" --migrate
fi
ln -sfn "$PROFILE" "$STATE/runtime"
configure_desktop_menu() {
    "$PYTHON" "$ROOT/scripts/desktop-contextmenu.py" \
        --layout "$CONFIG/plasma-org.kde.plasma.desktop-appletsrc" \
        --defaults "$DATA/plasma/shells/org.kde.plasma.desktop/contents/defaults"
}
configure_desktop_menu
if [ "$upgrading" -eq 1 ]; then
    export WM_SHORTCUT_BACKUP="$STATE/shortcut-backup.json"
    "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" tray-apply || true
fi
set_profile_env "$plugin"
rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/icon-cache.kcache" \
      "${XDG_CACHE_HOME:-$HOME/.cache}"/plasma_theme_Windows-modern*.kcache \
      "${XDG_CACHE_HOME:-$HOME/.cache}"/plasma-svgelements-Windows-modern* 2>/dev/null || true
start_shell
wm_progress 82 "$(wm_msg p_apply)"

export WM_SHORTCUT_BACKUP="$STATE/shortcut-backup.json"
if [ -d "$DATA/fonts/windows-modern-26h2" ] && command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$DATA/fonts/windows-modern-26h2" >/dev/null 2>&1 || true
fi
if command -v fc-list >/dev/null 2>&1; then
    if [ -n "$(fc-list 'Segoe UI' family 2>/dev/null)" ]; then
        cur_ui_font="$(kreadconfig6 --file kdeglobals --group General --key font)"
        cur_ui_family="${cur_ui_font%%,*}"
        case "$cur_ui_family" in
            ""|"Noto Sans"|"Cantarell"|"DejaVu Sans"|"Selawik"|"Segoe UI")
                kwriteconfig6 --notify --file kdeglobals --group General --key font "Segoe UI,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" ;;
        esac
    fi
    if [ -n "$(fc-list 'Cascadia Mono' family 2>/dev/null)" ]; then
        cur_fixed_font="$(kreadconfig6 --file kdeglobals --group General --key fixed)"
        cur_fixed_family="${cur_fixed_font%%,*}"
        case "$cur_fixed_family" in
            ""|"Noto Sans Mono"|"Hack"|"DejaVu Sans Mono"|"Monospace"|"Liberation Mono"|"Cascadia Mono")
                kwriteconfig6 --notify --file kdeglobals --group General --key fixed "Cascadia Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" ;;
        esac
    fi
fi
if [ "$with_konsole" -eq 1 ] && [ -x "$PROFILE/bin/windows-modern-konsole" ]; then
    kwriteconfig6 --file kdeglobals --group General --key TerminalApplication "$PROFILE/bin/windows-modern-konsole"
    kwriteconfig6 --file kdeglobals --group General --key TerminalService org.kde.konsole.desktop
else
    cur_term_app="$(kreadconfig6 --file kdeglobals --group General --key TerminalApplication)"
    case "$cur_term_app" in
        "$STATE/"*|/nix/store/*-windows-modern-konsole*)
            kwriteconfig6 --file kdeglobals --group General --key TerminalApplication --delete
            kwriteconfig6 --file kdeglobals --group General --key TerminalService --delete ;;
    esac
fi
"$PYTHON" -I - "$DATA/plasma/look-and-feel/org.kde.windowsmodern.dark" "${XDG_CACHE_HOME:-$HOME/.cache}/thumbnails" <<'PY' || true
import hashlib
import sys
from pathlib import Path

pkg = Path(sys.argv[1])
thumbs = Path(sys.argv[2])
if thumbs.is_dir():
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
kbuildsycoca6 --noincremental >/dev/null
# The shell popup supplies its bottom/top/side edge slide hint. Preserve
# explicit user animation settings, including reduced-motion preferences.
if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key slidingpopupsEnabled)" ]; then
    kwriteconfig6 --file kwinrc --group Plugins --key slidingpopupsEnabled true
fi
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
if [ ! -L "$CONFIG/plasma_workspace.notifyrc" ]; then
    if [ -z "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action)" ]; then
        kwriteconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action Sound
    fi
    if [ -z "$(kreadconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action)" ]; then
        kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Action "Popup|Sound"
        kwriteconfig6 --file plasma_workspace.notifyrc --group Event/notification --key Sound "message-new-instant"
    fi
fi
if [ ! -f "$HOME/.local/share/windows-modern/transparency-off" ] && [ ! -f "$DATA/windows-modern/transparency-off" ]; then
    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
    cur_blur_strength="$(kreadconfig6 --file kwinrc --group Effect-blur --key BlurStrength)"
    if [ -z "$cur_blur_strength" ] || [ "$cur_blur_strength" = "12" ]; then
        kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 15
    fi
    cur_noise_strength="$(kreadconfig6 --file kwinrc --group Effect-blur --key NoiseStrength)"
    if [ -z "$cur_noise_strength" ] || [ "$cur_noise_strength" = "2" ]; then
        kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 0
    fi
fi
if [ "$upgrading" -eq 0 ]; then
    plasma-apply-lookandfeel -a org.kde.windowsmodern.dark --resetLayout
    if [ -f "$DATA/icons/Windows-Modern-26H2/index.theme" ]; then
        kwriteconfig6 --notify --file kcminputrc --group Mouse --key cursorTheme Windows-Modern-26H2
    fi
    bash "$ROOT/scripts/theme/switch-mode.sh" "$variant"
    target_sound_theme="windows-modern"
    if [ "$variant" = "light" ] && [ -f "$DATA/sounds/windows-modern-light/index.theme" ]; then
        target_sound_theme="windows-modern-light"
    fi
    kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme "$target_sound_theme"
kwriteconfig6 --file kscreenlockerrc --group Greeter --key Theme --delete
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize Tiny
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto false
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName org.kde.windowsmodern.alttab
kwriteconfig6 --file kwinrc --group TabBox --key MultiScreenMode 1
for dir in "$ROOT"/plasma/kwinscripts/*/; do
    kwriteconfig6 --file kwinrc --group Plugins --key "$(basename "$dir")Enabled" true
done
kwriteconfig6 --file kwinrc --group Plugins --key minimizeallEnabled true
strip_corners_plugin_keys
kwriteconfig6 --file kwinrc --group Plugins --key "${corners_id}Enabled" true
kwriteconfig6 --file spectaclerc --group General --key useReleaseToCapture true
kwriteconfig6 --file spectaclerc --group General --key autoSaveImage true
kwriteconfig6 --file spectaclerc --group General --key clipboardGroup PostScreenshotCopyImage
# Keep the system font and user's existing input method.
    busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null
    sleep 2
    "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" apply --group shortcuts
    "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" apply --group apps
    stop_shell
    "$PYTHON" "$ROOT/scripts/windows-shortcuts.py" tray-apply
    configure_desktop_menu
    start_shell
    bash "$ROOT/scripts/set-wallpaper.sh"
else
    # Migrate only our old light-mode icon and sound choices; do not touch custom themes.
    if [ "$(kreadconfig6 --file kdeglobals --group Icons --key Theme)" = windows-modern ] &&
       [ "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" = WindowsModernLight ]; then
        kwriteconfig6 --notify --file kdeglobals --group Icons --key Theme windows-modern-light
        kwriteconfig6 --file kcmicons --group Icons --key Theme windows-modern-light
    fi
    if [ -f "$DATA/sounds/windows-modern-light/index.theme" ] &&
       [ "$(kreadconfig6 --file kdeglobals --group Sounds --key Theme)" = windows-modern ] &&
       [ "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" = WindowsModernLight ]; then
        kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme windows-modern-light
    fi
    if [ -f "$DATA/icons/Windows-Modern-26H2/index.theme" ] &&
       [ "$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme)" = Bibata-Modern-Ice ]; then
        kwriteconfig6 --notify --file kcminputrc --group Mouse --key cursorTheme Windows-Modern-26H2
    fi
    # Repair the old Fit default only for the theme-owned lock wallpaper.
    # Keep the user's custom lock image and other wallpaper choices intact.
    lock_image="$(kreadconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image)"
    lock_mode="$(kreadconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key FillMode)"
    case "$lock_image" in
        "file://$DATA/wallpapers/Windows-modern-lock/"|"file://$DATA/wallpapers/Windows-modern-lock"|"$DATA/wallpapers/Windows-modern-lock/"|"$DATA/wallpapers/Windows-modern-lock")
            if [ "$lock_mode" = 1 ]; then
                kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key FillMode --type int 2
            fi ;;
    esac
    # Do not apply global theme defaults or reset wallpaper, shortcuts,
    # pinned apps, layout or the user's light/dark preference on upgrade.
    strip_corners_plugin_keys
    if [ "$corners_user_disabled" -eq 1 ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key "${corners_id}Enabled" false
    else
        kwriteconfig6 --file kwinrc --group Plugins --key "${corners_id}Enabled" true
    fi
    busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null
fi

# Apply the opaque material on both install and upgrade, using the
# user's saved wallpaper rather than replacing it with the bundled image.
(
    # The running tray may synchronize its palette during installation.
    if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "$XDG_RUNTIME_DIR" ]; then
        exec 8>"$XDG_RUNTIME_DIR/windows-modern-appearance.lock"
        flock -w 8 8
    fi
    material_args=(--apply-local --aurorae-dir "$DATA/aurorae/themes"
                   --kvantum-dir "$CONFIG/Kvantum/Windows-modern")
    if [ -f "$HOME/.local/share/windows-modern/transparency-off" ] || [ -f "$DATA/windows-modern/transparency-off" ]; then
        # An upgrade copies fresh theme files. Reapply the existing off choice.
        for theme in "$CONFIG/Kvantum/Windows-modern/"*.kvconfig; do
            [ -f "$theme" ] || continue
            sed -i -E 's/^(blurring|popup_blurring|blur_translucent)=.*/\1=false/' "$theme"
        done
        for variant in dark light; do
            theme="$DATA/plasma/desktoptheme/Windows-modern-$variant"
            for role in dialogs/background.svg widgets/panel-background.svg widgets/tooltip.svg; do
                for folder in "" translucent/; do
                    [ -f "$theme/$folder$role" ] && cp "$theme/solid/$role" "$theme/$folder$role"
                done
            done
        done
    else
        material_args+=(--wallpaper-config "$CONFIG/plasma-org.kde.plasma.desktop-appletsrc")
    fi
    "$PYTHON" "$ROOT/scripts/theme/window-frames.py" "${material_args[@]}"
)
busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null
live_verify_extra=()
if [ "$corners_user_disabled" -eq 0 ]; then
    unload_corners_effects
    busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s "$corners_id" >/dev/null 2>&1 || \
        echo "提示：KWin 窗口圆角插件将在下次登录或合成器重载后激活（当前自动保持 Aurorae 圆角与阴影安全回退）。"
    live_verify_extra=(--corners-effect-id "$corners_id")
fi

# Install just the new native clipboard binding on both fresh installs and
# upgrades, without resetting the user's other shortcuts.
"$PYTHON" "$ROOT/scripts/windows-shortcuts.py" apply --group apps
"$PYTHON" "$ROOT/scripts/windows-shortcuts.py" clipboard-apply
"$PYTHON" "$ROOT/scripts/windows-shortcuts.py" run-apply
"$PYTHON" "$ROOT/scripts/windows-shortcuts.py" shell-extras-apply || printf "%s\n" "Win+X/Win+Z shortcuts could not be bound." >&2

# A fresh unconfigured installation uses the Windows wallpaper analyzer.
# The helper preserves existing Windows and native KDE accent choices.
if [ "$upgrading" -eq 0 ]; then
    bash "$ROOT/scripts/theme/switch-mode.sh" --initialize-accent
fi

# Preserve native layouts and add only the version-matched Split View icon.
"$PYTHON" "$ROOT/scripts/app-appearance.py" apply-menu
# Refresh after artwork and wallpaper installation; retain local materials.
if ! bash "$ROOT/scripts/theme/switch-mode.sh" --sync-accent; then
    if [ -n "$(kreadconfig6 --file kdeglobals --group WindowsModernAccent --key Palette)" ]; then
        echo "Stored Windows accent synchronization failed; restoring the previous installation." >&2
        exit 1
    fi
    echo "Kvantum accent synchronization incomplete." >&2
fi

# Do not report success with stock fallback applets or a stale C++ plugin.
wm_progress 93 "$(wm_msg p_verify)"
verify_panel_layout
# A filename match is NOT sufficient. Verify all mapped plugins have
# exactly the new immutable store paths, inodes, and compiled build token.
verified=0
for _ in {1..20}; do
    pid="$(systemctl --user show "$SERVICE" -p MainPID --value)"
    if "$PYTHON" "$ROOT/scripts/verify-nixos-runtime.py" "${verify_args[@]}" "${live_verify_extra[@]}" --pid "$pid" --quiet 2>/dev/null; then
        verified=1
        break
    fi
    sleep 1
done
[ "$verified" -eq 1 ] || {
    "$PYTHON" "$ROOT/scripts/verify-nixos-runtime.py" "${verify_args[@]}" "${live_verify_extra[@]}" --pid "$pid"
    echo "Plasma 未加载本次构建，拒绝报告安装成功。" >&2
    false
}
"$PYTHON" "$ROOT/scripts/verify-nixos-runtime.py" "${verify_args[@]}" "${live_verify_extra[@]}" --pid "$pid"
"$PYTHON" "$ROOT/scripts/nixos-test-state.py" verify-sources --root "$ROOT" --state "$STATE" --profile "$PROFILE"
# A correctly mapped ELF may still fail to instantiate its QML entrypoint.
# Inspect only this new shell PID in this boot, never a previous installation.
journalctl --user -b -u "$SERVICE" "_PID=$pid" --no-pager -o cat |
    "$PYTHON" "$ROOT/scripts/check-applet-load-log.py"
if [ "$upgrading" -eq 1 ]; then
    backups="$(dirname "$STATE")/windows-modern-nixos-backups"
    mkdir -p "$backups"
    saved="$(mktemp -d "$backups/upgrade-$(date +%Y%m%d-%H%M%S).XXXXXX")"
    cp -a "$BUILD_DIR/previous" "$BUILD_DIR/previous-env" "$BUILD_DIR/previous-runtime" "$saved/"
    echo "升级前备份：$saved"
fi
printf '%s\n' "$BUILD_TOKEN" > "$BUILD_DIR/active-marker"
mv -T -- "$BUILD_DIR/active-marker" "$STATE/active-build"
if [ "$upgrading" -eq 1 ]; then
    rm -f -- "$STATE/pending-build"
fi
trap - ERR EXIT INT TERM
# Only after verification and backup: retire the previous build roots.
for old_build in "$STATE"/builds/run.*; do
    [ "$old_build" = "$BUILD_DIR" ] && continue
    [ -d "$old_build" ] || continue
    remove_build_dir "$old_build" || echo "保留无法安全清理的旧构建：$old_build" >&2
done
if [ -L "$STATE/runtime-next" ]; then rm -f -- "$STATE/runtime-next"; fi
# The previous snapshot is safely archived; leave only the active build root.
if [ -d "$BUILD_DIR/previous" ] && [ ! -L "$BUILD_DIR/previous" ]; then
    if find -P "$BUILD_DIR/previous" -type d -exec chmod u+rwx -- {} + &&
       rm -rf -- "$BUILD_DIR/previous"; then
        rm -f -- "$BUILD_DIR/previous-env" "$BUILD_DIR/previous-runtime"
    else
        echo "已保留重复升级备份：$BUILD_DIR/previous" >&2
    fi
fi
printf '安装完成，当前运行时：%s\n构建编号：%s\n' "$PROFILE" "$BUILD_TOKEN"
echo "原版壁纸、锁屏、开始菜单、任务栏及快捷设置已更新。"
if [ "$with_konsole" -eq 1 ]; then
    echo "终端插件已安装：在开始菜单搜索 Windows Modern Terminal（Windows Modern 终端）。"
    echo "原版 Konsole 保留；请在重新登录后验收终端及 Snap Layouts。"
fi
if [ "$with_dolphin" -eq 1 ]; then
    echo "文件管理器补丁已安装：在开始菜单搜索 Windows Modern Explorer（Windows Modern 文件资源管理器）。"
    echo "原版 Dolphin 保留。"
fi
echo "首次安装或增量升级：auto。清洁安装或升级（含重建默认任务栏）：auto --clean。卸载恢复：uninstall。"
wm_end_progress 1 "$(wm_msg p_done)"
