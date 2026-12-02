#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  package-plugins.sh — pack the built C++ plugins for a release
#
#  Usage: scripts/package-plugins.sh <build-root> <out-dir>
#
#  <build-root> is what scripts/ci-build.sh built into. Writes
#  windows-modern-plugins-<platform-key>.tar.gz (plugins named by
#  their plugin id) to <out-dir> and appends its line to <out-dir>/SHA256SUMS.
#  The key (distro, Plasma, Qt, CPU) is the one install-lib.sh looks for.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"

BUILD_ROOT="${1:?build root}"; OUT="${2:?output dir}"
key="$(plugin_platform_key)"
[ -n "$key" ] || { err "Unknown platform (needs rpm with plasma-workspace-libs and qt6-qtbase)."; exit 1; }

revision="$(source_revision)" || { err "Cannot identify the exact plugin source revision."; exit 1; }
stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
printf '%s\n' "$revision" > "$stage/SOURCE-REVISION"
for pair in "systemtray:org.kde.windowsmodern.systemtray" "icontasks:org.kde.windowsmodern.icontasks"; do
    dir="${pair%%:*}"; id="${pair#*:}"
    so="$BUILD_ROOT/$dir/lib/plasma/applets/$id.so"
    [ -s "$so" ] || so="$(find "$BUILD_ROOT/$dir" -path "*plasma/applets/$id.so" -print -quit 2>/dev/null || true)"
    [ -n "$so" ] && [ -s "$so" ] || { err "Missing $id.so (run scripts/ci-build.sh first)."; exit 1; }
    cp "$so" "$stage/$id.so"
done
menu="$BUILD_ROOT/contextmenu/lib/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so"
[ -s "$menu" ] || menu="$(find "$BUILD_ROOT/contextmenu" -path '*plasma/containmentactions/org.kde.windowsmodern.contextmenu.so' -print -quit 2>/dev/null || true)"
[ -n "$menu" ] && [ -s "$menu" ] || { err "Missing org.kde.windowsmodern.contextmenu.so (run scripts/ci-build.sh first)."; exit 1; }
cp "$menu" "$stage/org.kde.windowsmodern.contextmenu.so"
corners="$(find "$BUILD_ROOT/roundedcorners" -name 'kwin_effect_windowsmodern_corners.so' -print -quit 2>/dev/null || true)"
[ -n "$corners" ] && [ -s "$corners" ] || { err "Missing kwin_effect_windowsmodern_corners.so (run scripts/ci-build.sh first)."; exit 1; }
cp "$corners" "$stage/kwin_effect_windowsmodern_corners.so"
mkdir -p "$OUT"
file="windows-modern-plugins-${key}.tar.gz"
tar -czf "$OUT/$file" -C "$stage" SOURCE-REVISION org.kde.windowsmodern.systemtray.so org.kde.windowsmodern.icontasks.so org.kde.windowsmodern.contextmenu.so kwin_effect_windowsmodern_corners.so
(cd "$OUT" && sha256sum "$file" >> SHA256SUMS)
info "Packed $OUT/$file"
