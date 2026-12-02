#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  verify-all.sh — check Windows Modern is healthy
#
#  Usage:  ./verify-all.sh              Repository checks (release gate)
#          ./verify-all.sh --installed  ...plus checks of the installed
#                                       C++ applets on this machine
#
#  Exits 1 if any check fails. scripts/release.sh refuses to publish
#  unless the repository checks pass.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

CHECK_INSTALLED=0
case "${1:-}" in
    --installed) CHECK_INSTALLED=1 ;;
    -h|--help)   sed -n '3,10p' "$0"; exit 0 ;;
    "")          ;;
    *)           echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
esac

GREEN="\033[32m"; RED="\033[31m"; YELLOW="\033[33m"; BOLD="\033[1m"; RESET="\033[0m"
FAILED=0
pass() { echo -e "  ${GREEN}✓${RESET} $1"; }
fail() { echo -e "  ${RED}✗${RESET} $1"; FAILED=1; }
warn() { echo -e "  ${YELLOW}~${RESET} $1"; }
check_dir()  { if [ -d "$1" ]; then pass "$2"; else fail "$2 missing ($1)"; fi; }
check_file() { if [ -f "$1" ]; then pass "$2"; else fail "$2 missing ($1)"; fi; }

echo ""
echo -e "${BOLD}Windows 11 Theme for KDE Plasma — Project Health Check${RESET}"
echo "======================================"

# The first generated-only native packages must exist before old-path
# checks and tests. Invalid source-only aliases remain fatal.
python3 -I scripts/materialize-modules.py --prepare

# ── Theme source (shared base + mode-specific renderer outputs) ──────
echo ""
echo " Themes:"
check_file "color-schemes/WindowsModern.colors.in"          "Shared color scheme source"
check_file "scripts/theme/palette.json"                     "Shared fixed palette roles"
check_dir  "aurorae/windows-modern-dark-aurorae"           "Shared Aurorae source"
check_dir  "platform/plasma/appearance/atlas/Windows-modern-dark" "Editable Plasma theme atlas"
check_dir  "plasma/desktoptheme/Windows-modern-dark"        "Materialized Plasma theme source"
check_dir  "plasma/look-and-feel/org.kde.windowsmodern.dark" "Shared global theme source"
check_file "scripts/theme/appearance-packages.py"            "Shared appearance package materializer"
check_file "scripts/theme/switch-mode.sh"                    "Appearance-only mode switch"
check_file "scripts/theme/sync-accent.py"                    "Shared accent synchronization helper"
check_file "scripts/theme/accent-algorithms.py"              "Shared accent and wallpaper algorithms"
check_file "scripts/theme/accent-renderers.py"               "Shared scheme and Kvantum accent bindings"
check_file "scripts/theme/appearance-host.py"                "Shared KDE appearance and wallpaper host"
check_file "scripts/theme/accent-control.py"                 "Windows global accent control"
check_file "scripts/theme/wallpaper-icc.py"                  "Verified local ICC replay helper"
check_file "scripts/theme/theme-files.py"                    "Shared owned-file transaction helper"
check_file "app-decorations/kvantum/live-reload-1.1.9.patch" "Version-matched Qt 6 Kvantum live reload source"
check_file "Kvantum/Windows-modern/Windows-modern.kvconfig.in" "Shared Kvantum configuration source"
check_file "Kvantum/Windows-modern/Windows-modern.svg.in"      "Shared Kvantum artwork source"
check_file "icons/windows-modern/index.theme"               "Icon pack metadata (Dark/base)"
check_file "icons/windows-modern-light/index.theme"         "Icon pack metadata (Light overlay)"
check_file "scripts/native-assets-map.json"                 "Unified Windows 11 26H2 asset map"
if [ -f "native-assets/core/manifest.json" ]; then
    if python3 -I scripts/check-native-icon-import.py --check-light native-assets/core scripts/native-assets-map.json >/dev/null &&
       python3 -I scripts/import-cursor-assets.py --verify-source native-assets/cursors >/dev/null &&
       python3 -I scripts/import-shell-assets.py --verify native-assets/shell-assets >/dev/null; then
        pass "Prepared local 26H2 native-assets (icons, icons-light, fonts, wallpapers, sounds, cursors, shell-assets)"
    else
        fail "Prepared local 26H2 native-assets failed integrity verification"
    fi
fi
if python3 -I scripts/theme/popup-frames.py --check >/dev/null; then
    pass "shared popup frame source (solid/acrylic, tooltip)"
else
    fail "popup frames differ from their generator — run scripts/theme/popup-frames.py"
fi
if python3 -I scripts/theme/window-frames.py --check >/dev/null; then
    pass "Shared Aurorae window frame source (active/inactive, maximized)"
else
    fail "Aurorae window frames differ from their generator — run scripts/theme/window-frames.py"
fi
check_file "plasma/windowswitcher/org.kde.windowsmodern.alttab/contents/ui/main.qml" "Alt+Tab switcher"
# Check the complete runtime appearance from the shared source.
tasks_tmp="$(mktemp -d)"
if python3 -I scripts/theme/appearance-packages.py "$tasks_tmp/appearance"; then
    shared="$tasks_tmp/appearance/look-and-feel/org.kde.windowsmodern.dark"
    check_file "$shared/metadata.json" "Unified global theme metadata"
    check_file "$shared/contents/scripts/switch-mode.sh" "Installed appearance switch"
    check_file "$shared/contents/scripts/sync-accent.py" "Installed accent synchronization helper"
    check_file "$shared/contents/scripts/accent-algorithms.py" "Installed accent and wallpaper algorithms"
    check_file "$shared/contents/scripts/accent-renderers.py" "Installed scheme and Kvantum accent bindings"
    check_file "$shared/contents/scripts/appearance-host.py" "Installed KDE appearance and wallpaper host"
    check_file "$shared/contents/scripts/accent-control.py" "Installed global accent control"
    check_file "$shared/contents/scripts/wallpaper-icc.py" "Installed ICC replay helper"
    check_file "$shared/contents/scripts/theme-files.py" "Installed owned-file transaction helper"
    check_file "$shared/contents/scripts/palette.json" "Installed fixed palette"
    check_file "$shared/contents/scripts/WindowsModern.colors.in" "Installed scheme template"
    check_file "$tasks_tmp/appearance/Kvantum/Windows-modern/accent-bindings.json" "Installed Kvantum accent bindings"
    if [ -e "$tasks_tmp/appearance/look-and-feel/org.kde.windowsmodern.light" ]; then
        fail "Obsolete light global theme in runtime appearance"
    fi
    if python3 -I scripts/theme/window-frames.py --check --directory "$tasks_tmp/appearance/aurorae" >/dev/null; then
        pass "Both staged Aurorae window frames match the generator"
    else
        fail "Staged Aurorae window frame drift"
    fi
    for name in Windows-modern Windows-modernDark; do
        check_file "$tasks_tmp/appearance/Kvantum/Windows-modern/$name.kvconfig" "Kvantum configuration $name"
        check_file "$tasks_tmp/appearance/Kvantum/Windows-modern/$name.svg" "Kvantum artwork $name"
    done
    for scheme in WindowsModernDark WindowsModernLight; do
        check_file "$tasks_tmp/appearance/color-schemes/$scheme.colors" "Color scheme $scheme"
    done
    drift=""
    for v in dark light; do
        decoration="$tasks_tmp/appearance/aurorae/windows-modern-${v}-aurorae"
        check_file "$decoration/metadata.desktop" "Aurorae metadata ${v}"
        check_file "$decoration/windows-modern-${v}-auroraerc" "Aurorae layout ${v}"
        renderer="$tasks_tmp/appearance/desktoptheme/Windows-modern-${v}"
        check_file "$renderer/metadata.desktop" "Plasma renderer metadata ${v}"
        if ! python3 -I scripts/theme/popup-frames.py --check --directory "$renderer" --mode "$v" >/dev/null ||
           ! python3 -I scripts/theme/panel-frames.py --check --directory "$renderer" --mode "$v" >/dev/null; then
            fail "Popup or panel frame drift in staged renderer ${v}"
        fi
        task_source="$renderer/widgets/tasks.svg"
        if ! cp "$task_source" "$tasks_tmp/${v}.svg" ||
           ! python3 -I scripts/theme/tasks-frames.py "$tasks_tmp/${v}.svg" >/dev/null ||
           ! cmp -s "$tasks_tmp/${v}.svg" "$task_source"; then
            drift+=" ${v}"
        fi
    done
    if [ -z "$drift" ]; then
        pass "Task frames match scripts/theme/tasks-frames.py"
    else
        fail "tasks.svg differs from its generator (${drift# }) — run: scripts/theme/tasks-frames.py platform/plasma/appearance/atlas/Windows-modern-dark/widgets/tasks.svg"
    fi
else
    fail "Shared appearance packages could not be materialized"
fi
check_file "plasma/look-and-feel/org.kde.windowsmodern.dark/contents/previews/preview.png" "Unified global theme preview thumbnail"
check_file "plasma/look-and-feel/org.kde.windowsmodern.dark/contents/previews/fullscreenpreview.jpg" "Unified global theme fullscreen preview"
rm -rf "$tasks_tmp"

# ── Layout ──────────────────────────────────────────────────────────
echo ""
echo " Layout:"
LAYOUT_TPL="plasma/layout-templates/org.kde.windowsmodern.panel/contents/layout.js"
LAYOUT_SHARED="plasma/look-and-feel/org.kde.windowsmodern.dark/contents/layouts/org.kde.plasma.desktop-layout.js"
check_file "$LAYOUT_TPL" "Panel layout template"
# Applying a global theme replaces all panels (one per screen); "Add Panel"
# adds one. Only the widget section is shared — it must not drift.
widget_section() { sed -n '/--- Widgets/,$p' "$1" | sed 's/^ *//' | grep -v '^}$'; }
check_file "$LAYOUT_SHARED" "Shared global-theme layout"
if [ ! -e "plasma/look-and-feel/org.kde.windowsmodern.light/contents/layouts" ] &&
   [ ! -e "plasma/look-and-feel/org.kde.windowsmodern.light/contents/splash" ]; then
    pass "Legacy light packaging shares the canonical layout and splash"
else
    fail "Duplicate light layout or splash source"
fi
if diff -q <(widget_section "$LAYOUT_TPL") <(widget_section "$LAYOUT_SHARED") >/dev/null; then
    pass "Panel template and global-theme layout add the same widgets"
else
    fail "Widget section of $LAYOUT_TPL has drifted from $LAYOUT_SHARED"
fi

# ── Applets ─────────────────────────────────────────────────────────
echo ""
echo " Applets:"
for applet in showdesktop startmenu digitalclock search taskview systemtray icontasks; do
    d="plasma/applets/org.kde.windowsmodern.$applet"
    check_file "$d/metadata.json" "$applet"
done
for applet in systemtray icontasks; do
    d="plasma/applets/org.kde.windowsmodern.$applet"
    if [ -f "$d/CMakeLists.txt" ] && [ -x "$d/verify.sh" ]; then
        pass "$applet C++ sources and verify.sh"
    else
        fail "$applet is missing CMakeLists.txt or an executable verify.sh"
    fi
done
check_file "scripts/distro-map.py"        "Shared distro dependency & ABI map"
check_file "scripts/stage-install.py"     "Unified multi-distro build & staging engine"
check_file "scripts/windows-11-kde-theme" "Unified user desktop lifecycle CLI"
if python3 -I scripts/build-source-tarball.py --check >/dev/null 2>&1; then
    pass "Native distro package metadata (Arch PKGBUILD/.SRCINFO, RPM spec, Debian control/changelog)"
else
    fail "Native distro package metadata out of sync — run: python3 scripts/build-source-tarball.py --sync-distro"
fi

# ── Metadata ────────────────────────────────────────────────────────
echo ""
echo " Metadata:"
META_ERRORS="$(python3 - <<'PY'
import json, pathlib, sys
skip = {"build", "CMakeFiles", "third_party", "dist", "icons", "icons-old", "icons_v2", "untracked", ".git"}
errors = []
count = 0
for p in sorted(pathlib.Path(".").rglob("metadata.json")):
    if any(part in skip or part.startswith("build") for part in p.parts):
        continue
    count += 1
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
    except Exception as e:
        errors.append(f"{p}: invalid JSON ({e})")
        continue
    if p.parts[:2] == ("plasma", "applets"):
        plugin = data.get("KPlugin", {})
        compiled = (p.parent / "CMakeLists.txt").exists()
        if compiled and plugin.get("Id"):
            # KF6: a compiled plugin's id comes from its file name; an explicit
            # Id in the embedded metadata only triggers a runtime warning.
            errors.append(f"{p}: compiled plugin must not set KPlugin.Id")
        required = ("Name", "Version", "License") if compiled else ("Id", "Name", "Version", "License")
        for key in required:
            if not plugin.get(key):
                errors.append(f"{p}: KPlugin.{key} is missing")
print(f"ok {count}")
for e in errors:
    print(e)
PY
)"
META_COUNT="$(head -1 <<< "$META_ERRORS" | cut -d' ' -f2)"
META_PROBLEMS="$(tail -n +2 <<< "$META_ERRORS")"
if [ -z "$META_PROBLEMS" ]; then
    pass "$META_COUNT metadata.json files parse; applet metadata complete (Id only for QML applets)"
else
    while IFS= read -r line; do fail "$line"; done <<< "$META_PROBLEMS"
fi

# ── Shell scripts ───────────────────────────────────────────────────
echo ""
echo " Shell scripts:"
mapfile -t SCRIPTS < <(git ls-files '*.sh')
SYNTAX_OK=1
for s in "${SCRIPTS[@]}"; do
    if ! bash -n "$s" 2>/dev/null; then
        fail "syntax error: $s"
        SYNTAX_OK=0
    fi
done
[ "$SYNTAX_OK" -eq 1 ] && pass "${#SCRIPTS[@]} scripts pass bash -n"
if command -v shellcheck &>/dev/null; then
    if shellcheck -x "${SCRIPTS[@]}" >/dev/null 2>&1; then
        pass "shellcheck clean"
    else
        fail "shellcheck reported problems — run: shellcheck -x \$(git ls-files '*.sh')"
        shellcheck -x "${SCRIPTS[@]}" 2>&1 | head -40 || true
    fi
else
    warn "shellcheck not installed — skipped (CI runs it)"
fi

# ── QML tests ───────────────────────────────────────────────────────
echo ""
echo " QML tests:"
if command -v qmltestrunner6 &>/dev/null || command -v qmltestrunner &>/dev/null \
   || [ -x /usr/lib64/qt6/bin/qmltestrunner ] || [ -x /usr/lib/qt6/bin/qmltestrunner ]; then
    if LC_ALL=C.UTF-8 QT_QPA_PLATFORM=offscreen bash tests/run-qml-tests.sh >/dev/null 2>&1; then
        pass "QML test suites (tests/*/tst_*.qml)"
    else
        fail "QML tests failed — run: LC_ALL=C.UTF-8 QT_QPA_PLATFORM=offscreen bash tests/run-qml-tests.sh"
    fi
else
    warn "qmltestrunner not installed — skipped (CI runs it)"
fi

# ── Settings backups (issue #7) ─────────────────────────────────────
if bash tests/backup/test.sh >/dev/null 2>&1; then
    pass "settings backup and restore (tests/backup/test.sh)"
else
    fail "settings backup test failed — run: bash tests/backup/test.sh"
fi

if python3 -m unittest discover -s tests/apps -v >/dev/null 2>&1; then
    pass "Explorer/Terminal appearance and restore tests"
else
    fail "app appearance tests failed — run: python3 -m unittest discover -s tests/apps -v"
fi

# ── Canonical source outputs ────────────────────────────────────────
if python3 -I scripts/materialize-modules.py --check; then
    pass "native outputs and aliases match canonical sources"
else
    fail "module source drift — restore invalid aliases or run scripts/materialize-modules.py --prepare"
    FAILED=1
fi

# ── Theme renders ───────────────────────────────────────────────────
echo ""
echo " Theme renders:"
if python3 scripts/theme/panel-frames.py --check; then
    pass "shared taskbar frame geometry and material variants agree"
else
    fail "taskbar frame drift — run: python3 scripts/theme/panel-frames.py"
    FAILED=1
fi
set +e; SWITCH_OUT=$(tests/theme/check-switch.py 2>&1); SWITCH_RC=$?; set -e
case "$SWITCH_RC" in
    0)  pass "switch.svg: no outline around the on-pill (dark + light)" ;;
    77) warn "switch render skipped: ${SWITCH_OUT##*$'\n'}" ;;
    *)  fail "switch.svg render check failed — run: tests/theme/check-switch.py"
        FAILED=1 ;;
esac

set +e; KBD_OUT=$(python3 scripts/keyboard-labels.py --self-test 2>&1); KBD_RC=$?; set -e
case "$KBD_RC" in
    0)  pass "keyboard labels: XKB languages map to Windows-style codes" ;;
    77) warn "keyboard label check skipped: $KBD_OUT" ;;
    *)  fail "keyboard-labels.py --self-test failed"; echo "$KBD_OUT"
        FAILED=1 ;;
esac

# ── Installed C++ applets (opt-in) ──────────────────────────────────
if [ "$CHECK_INSTALLED" -eq 1 ]; then
    # The lock screen overlay's copy of the logout screen (see
    # install-sessionlock.sh) must match the system's after Plasma updates.
    overlay="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop/contents/logout"
    if [ -e "$overlay" ]; then
        if [ -L "$overlay" ]; then
            fail "lock screen overlay symlinks logout/ (Log out does nothing) — run: ./install.sh sessionlock"
        elif diff -rq "$overlay" /usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout >/dev/null 2>&1; then
            pass "lock screen overlay: logout screen matches Plasma's"
        else
            fail "lock screen overlay: logout screen is out of date — run: ./install.sh sessionlock"
        fi
    fi
    # Our Alt+Tab switcher installed but not the one KWin uses (e.g. an
    # interrupted tests/windowswitcher/e2e.py left a test copy selected).
    if [ -d "$HOME/.local/share/kwin/tabbox/org.kde.windowsmodern.alttab" ]; then
        layout="$(kreadconfig6 --file kwinrc --group TabBox --key LayoutName 2>/dev/null || true)"
        if [ "$layout" = "org.kde.windowsmodern.alttab" ]; then
            pass "Alt+Tab uses the Windows Modern switcher"
        else
            warn "Alt+Tab uses '${layout:-the default}', not the installed Windows Modern switcher — run: ./install.sh alttab"
        fi
    fi
    for applet in systemtray icontasks; do
        if ! bash "plasma/applets/org.kde.windowsmodern.$applet/verify.sh"; then
            FAILED=1
        fi
    done
else
    echo ""
    echo "  (Run with --installed to also check the installed C++ applets.)"
fi

echo ""
if [ "$FAILED" -ne 0 ]; then
    echo -e "${RED}${BOLD}Health check FAILED${RESET} — fix the ✗ items above."
    exit 1
fi
echo -e "${GREEN}${BOLD}All checks passed.${RESET}"
