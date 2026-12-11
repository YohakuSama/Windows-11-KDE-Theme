#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Use Qt's parser without editing any source or requiring a Plasma session.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Generate the ignored native payload before parsing the package layout.
python3 -I "$ROOT/scripts/materialize-modules.py" --prepare
tool=""
for candidate in /usr/lib64/qt6/bin/qmlformat /usr/lib/qt6/bin/qmlformat qmlformat6 qmlformat; do
    if command -v "$candidate" >/dev/null 2>&1; then tool="$(command -v "$candidate")"; break; fi
done
[ -n "$tool" ] || { echo "Qt 6 qmlformat is missing" >&2; exit 1; }
cachegen=""
tool_dir="$(cd "$(dirname "$tool")" && pwd)"
for candidate in "$tool_dir/../libexec/qmlcachegen" /usr/lib64/qt6/libexec/qmlcachegen /usr/lib/qt6/libexec/qmlcachegen qmlcachegen; do
    if command -v "$candidate" >/dev/null 2>&1; then cachegen="$(command -v "$candidate")"; break; fi
done
bytecode_tmp=""
if [ -n "$cachegen" ]; then
    bytecode_tmp="$(mktemp)"
    trap 'rm -f -- "$bytecode_tmp"' EXIT
fi
count=0
failed=0
find_roots=("$ROOT/plasma")
[ -d "$ROOT/tests" ] && find_roots+=("$ROOT/tests")
while IFS= read -r -d '' file; do
    count=$((count+1))
    if ! "$tool" --ignore-settings "$file" >/dev/null; then
        echo "QML parser failed: $file" >&2
        failed=1
    elif [ -n "$cachegen" ] && ! "$cachegen" --only-bytecode -o "$bytecode_tmp" "$file" >/dev/null; then
        echo "QML bytecode compiler failed: $file" >&2
        failed=1
    fi
done < <(find "${find_roots[@]}" -type f -name '*.qml' -print0)

linter=""
for candidate in "$tool_dir/qmllint" /usr/bin/qmllint-qt6 /usr/lib64/qt6/bin/qmllint /usr/lib/qt6/bin/qmllint qmllint-qt6 qmllint; do
    if command -v "$candidate" >/dev/null 2>&1; then linter="$(command -v "$candidate")"; break; fi
done
if [ -n "$linter" ]; then
    qml_import_args=(--bare)
    for qdir in /usr/lib64/qt6/qml /usr/lib/qt6/qml /usr/lib/x86_64-linux-gnu/qt6/qml; do
        [ -d "$qdir" ] && qml_import_args+=(-I "$qdir")
    done
    mapfile -d '' lint_files < <(find "$ROOT/plasma" "$ROOT/platform/plasma" -type f -name '*.qml' -print0)
    if [ "${#lint_files[@]}" -gt 0 ]; then
        lint_out="$("$linter" "${qml_import_args[@]}" "${lint_files[@]}" 2>&1 || true)"
        if grep -E '\[(duplicate-property-binding|non-list-property)\]' <<<"$lint_out" >&2; then
            echo "QML default-property / duplicate-binding check failed" >&2
            failed=1
        fi
    fi
fi

echo "Parsed $count QML files"
[ "$count" -gt 0 ] && [ "$failed" -eq 0 ]
