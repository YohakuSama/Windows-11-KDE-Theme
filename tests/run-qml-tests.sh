#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  run-qml-tests.sh — run every headless QML test suite in tests/
#
#  Each tests/<area>/ with tst_*.qml files is one suite; a mock/ dir in
#  it is added to the QML import path. Needs Qt 6 QtTest
#  (Fedora: qt6-qtdeclarative-devel) and Kirigami.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
python3 -I "$HERE/../scripts/materialize-modules.py" --prepare
REQUESTED=("$@")
for name in "${REQUESTED[@]}"; do
    if [[ "$name" == */* || ! -d "$HERE/$name" ]] || ! compgen -G "$HERE/$name/tst_*.qml" >/dev/null; then
        echo "Unknown QML test suite: $name" >&2
        exit 2
    fi
done

RUNNER=""
for candidate in qmltestrunner6 /usr/lib64/qt6/bin/qmltestrunner /usr/lib/qt6/bin/qmltestrunner qmltestrunner; do
    if command -v "$candidate" &>/dev/null; then RUNNER="$candidate"; break; fi
done
[ -n "$RUNNER" ] || { echo "qmltestrunner (Qt 6) not found." >&2; exit 1; }

QML_TEST_HOME="$(mktemp -d)"
trap 'rm -rf -- "$QML_TEST_HOME"' EXIT
mkdir -p "$QML_TEST_HOME/config" "$QML_TEST_HOME/data" "$QML_TEST_HOME/cache"

failed=0
for suite in "$HERE"/*/; do
    compgen -G "$suite/tst_*.qml" >/dev/null || continue
    name="$(basename "$suite")"
    if [[ "${#REQUESTED[@]}" -gt 0 ]]; then
        selected=false
        for requested in "${REQUESTED[@]}"; do
            if [[ "$requested" == "$name" ]]; then
                selected=true
                break
            fi
        done
        [[ "$selected" == true ]] || continue
    fi
    args=(-input "$suite")
    [ -d "$suite/mock" ] && args=(-import "$suite/mock" "${args[@]}")
    echo "── $name"
    if ! HOME="$QML_TEST_HOME" XDG_CONFIG_HOME="$QML_TEST_HOME/config" \
         XDG_DATA_HOME="$QML_TEST_HOME/data" XDG_CACHE_HOME="$QML_TEST_HOME/cache" \
         QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}" QT_FORCE_STDERR_LOGGING=1 "$RUNNER" "${args[@]}"; then
        failed=1
    fi
done
exit "$failed"
