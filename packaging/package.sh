#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# ───────────────────────────────────────────────────────────────────
#  package.sh — build the unified self-contained release archive
#
#  Usage:
#    ./scripts/package.sh               # build unified complete ZIP in dist/
#    ./scripts/package.sh --integration # CI integration bundle with prebuilt plugins
#
#  Output:
#    dist/Windows-11-KDE-Theme-<version>.zip
#    dist/.manifest — exact artifact built by this run
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$SRC_DIR/dist"
MANIFEST="$DIST_DIR/.manifest"

BOLD="\033[1m"; GREEN="\033[32m"; YELLOW="\033[33m"; RED="\033[31m"; CYAN="\033[36m"; RESET="\033[0m"
info()  { echo -e "${GREEN}==>${RESET} ${BOLD}$*${RESET}"; }
step()  { echo -e "${CYAN}  >>${RESET} $*"; }
warn()  { echo -e "${YELLOW}==>${RESET} $*"; }
err()   { echo -e "${RED}==>${RESET} $*" >&2; }

INTEGRATION=0
case "${1:-}" in
    ""|--owner)
        [[ $# -le 1 ]] || { err "Unexpected arguments: $*"; exit 1; }
        ;;
    --integration)
        [[ $# -eq 1 ]] || { err "--integration takes no extra arguments"; exit 1; }
        INTEGRATION=1
        ;;
    -h|--help)
        sed -n '4,13p' "$0"
        exit 0
        ;;
    *)
        err "Unknown option: $1 (unified packaging produces one complete archive; see --help)"
        exit 1
        ;;
esac

get_version() {
    local meta="$1"
    if [[ "$meta" == *.json ]]; then
        python3 -I -c "import json,sys; print(json.load(open(sys.argv[1]))['KPlugin'].get('Version',''))" "$meta" 2>/dev/null || echo ""
    else
        grep -E '^(X-KDE-PluginInfo-)?Version=' "$meta" 2>/dev/null | head -1 | cut -d= -f2 || echo ""
    fi
}

python3 -I "$SCRIPT_DIR/materialize-modules.py" --prepare

FULL_VER="$(get_version "$SRC_DIR/plasma/look-and-feel/org.kde.windowsmodern.dark/metadata.json")"
[[ -n "$FULL_VER" ]] || { err "Could not determine version from look-and-feel metadata."; exit 1; }

# Verify version consistency across all shipped packages before building.
VERSION_MISMATCH=0
for meta_file in \
    "$SRC_DIR/aurorae/windows-modern-dark-aurorae/metadata.desktop" \
    "$SRC_DIR/plasma/desktoptheme/Windows-modern-dark/metadata.desktop" \
    "$SRC_DIR/plasma/applets/org.kde.windowsmodern.showdesktop/metadata.json" \
    "$SRC_DIR/plasma/applets/org.kde.windowsmodern.startmenu/metadata.json" \
    "$SRC_DIR/plasma/applets/org.kde.windowsmodern.digitalclock/metadata.json" \
    "$SRC_DIR/plasma/applets/org.kde.windowsmodern.search/metadata.json" \
    "$SRC_DIR/plasma/applets/org.kde.windowsmodern.taskview/metadata.json" \
    "$SRC_DIR/plasma/windowswitcher/org.kde.windowsmodern.alttab/metadata.json" \
    "$SRC_DIR/plasma/layout-templates/org.kde.windowsmodern.panel/metadata.json" \
    "$SRC_DIR/plasma/look-and-feel/org.kde.windowsmodern.dark/metadata.json"; do
    [[ -f "$meta_file" ]] || { err "Missing metadata file: $meta_file"; exit 1; }
    v="$(get_version "$meta_file")"
    if [[ "$v" != "$FULL_VER" ]]; then
        err "Version mismatch: $meta_file is ${v:-<none>}, expected $FULL_VER"
        VERSION_MISMATCH=1
    fi
done
[[ "$VERSION_MISMATCH" -eq 0 ]] || exit 1

if [[ -n "$(git -C "$SRC_DIR" status --porcelain --untracked-files=no)" ]]; then
    err "Packaging requires a clean committed checkout."
    exit 1
fi

build_revision="$(git -C "$SRC_DIR" rev-parse HEAD)"
build_short="$(git -C "$SRC_DIR" rev-parse --short "$build_revision")"
prefix="Windows-11-KDE-Theme-${FULL_VER}"

mkdir -p "$DIST_DIR"
FINAL_OUT="$DIST_DIR/${prefix}.zip"
if [[ "$INTEGRATION" -eq 1 ]]; then
    FINAL_OUT="$DIST_DIR/${prefix}-integration-${build_short}.zip"
fi

# Complete bundles must carry verified 26H2 native assets (never ship incomplete fallbacks).
if [[ "$INTEGRATION" -eq 0 ]] || [[ -d "$SRC_DIR/native-assets" || -d "$SRC_DIR/26H2" ]]; then
    info "Preparing and verifying Windows 11 26H2 native assets..."
    bash "$SCRIPT_DIR/prepare-native-assets.sh" --bundle "$SRC_DIR/native-assets"
fi

work_dir="$(mktemp -d "$DIST_DIR/.package-build.XXXXXXXX")"
trap 'rm -rf -- "$work_dir"' EXIT
WORK_OUT="$work_dir/$(basename "$FINAL_OUT")"

info "Building unified installable archive ($(basename "$FINAL_OUT"))..."
exclusions="$(python3 -I "$SCRIPT_DIR/verify-owner-bundle.py" --archive-excludes "$build_revision")"
mapfile -t archive_excludes <<< "$exclusions"
archive_paths=(. "${archive_excludes[@]}")
git -C "$SRC_DIR" archive --format=zip --prefix="${prefix}/" \
    -o "$WORK_OUT" "$build_revision" -- "${archive_paths[@]}"

python3 -I "$SCRIPT_DIR/materialize-modules.py" --append-archive "$WORK_OUT" \
    --revision "$build_revision" --prefix "${prefix}/"

PLM_REL="third_party/plasma-login-manager"
PLM_PIN="$(git -C "$SRC_DIR" ls-tree "$build_revision" "$PLM_REL" | awk '{print $3}')"
if [[ -n "$PLM_PIN" ]] && git -C "$SRC_DIR/$PLM_REL" cat-file -e "${PLM_PIN}^{commit}" 2>/dev/null; then
    PLM_ZIP="$work_dir/login-manager.zip"
    git -C "$SRC_DIR/$PLM_REL" archive --format=zip \
        --prefix="${prefix}/${PLM_REL}/" -o "$PLM_ZIP" "$PLM_PIN"
    python3 -I - "$WORK_OUT" "$PLM_ZIP" <<'PYEOF'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "a", zipfile.ZIP_DEFLATED) as out, zipfile.ZipFile(sys.argv[2]) as plm:
    have = set(out.namelist())
    for info in plm.infolist():
        if info.filename not in have:
            out.writestr(info, plm.read(info))
PYEOF
    rm -f "$PLM_ZIP"
else
    err "Pinned plasma-login-manager submodule commit is unavailable ($PLM_REL)."
    exit 1
fi

stage="$work_dir/stage"
mkdir -p "$stage/$prefix"
printf '%s\n' "$build_revision" > "$stage/$prefix/INTEGRATION-BUILD"
extra_items=("$prefix/INTEGRATION-BUILD")

if [[ -d "$SRC_DIR/native-assets/core" ]] &&
   ! git -C "$SRC_DIR" cat-file -e "${build_revision}:native-assets/core/manifest.json" 2>/dev/null; then
    cp -a "$SRC_DIR/native-assets" "$stage/$prefix/native-assets"
    extra_items+=("$prefix/native-assets")
fi

if [[ "$INTEGRATION" -eq 1 ]]; then
    plugins="${WM_BUNDLE_PLUGINS_DIR:?Set WM_BUNDLE_PLUGINS_DIR to the CI plugin directory}"
    [[ -f "$plugins/SHA256SUMS" ]] || { err "Missing CI plugin checksums"; exit 1; }
    (cd "$plugins" && sha256sum -c SHA256SUMS)
    mkdir -p "$stage/$prefix/prebuilt"
    cp -a "$plugins/." "$stage/$prefix/prebuilt/"
    extra_items+=("$prefix/prebuilt")
fi

python3 -I - "$stage" "$WORK_OUT" "${extra_items[@]}" <<'PYEOF'
import os, stat, sys, time, zipfile
from pathlib import Path

stage = Path(sys.argv[1])
archive = Path(sys.argv[2])
roots = [stage / arg for arg in sys.argv[3:]]

with zipfile.ZipFile(archive, "a", zipfile.ZIP_DEFLATED) as out:
    have = set(out.namelist())
    for item_root in roots:
        candidates = [item_root]
        if item_root.is_dir() and not item_root.is_symlink():
            candidates = sorted(
                (p for p in item_root.rglob("*") if p.is_file() or p.is_symlink()),
                key=lambda p: p.relative_to(stage).as_posix(),
            )
        for path in candidates:
            rel = path.relative_to(stage).as_posix()
            if rel in have:
                raise ValueError(f"Duplicate ZIP member refused: {rel}")
            st = path.lstat()
            mtime = time.localtime(st.st_mtime)[:6]
            info = zipfile.ZipInfo(rel, date_time=mtime if mtime[0] >= 1980 else (1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            if stat.S_ISLNK(st.st_mode):
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
                info.compress_type = zipfile.ZIP_STORED
                out.writestr(info, os.readlink(path).encode("utf-8", errors="surrogateescape"))
            else:
                mode = 0o755 if (st.st_mode & 0o111) else 0o644
                info.external_attr = (stat.S_IFREG | mode) << 16
                info.compress_type = zipfile.ZIP_DEFLATED
                with path.open("rb") as src, out.open(info, "w") as dst:
                    while chunk := src.read(1024 * 1024):
                        dst.write(chunk)
            have.add(rel)
PYEOF
rm -rf "$stage"

if [[ "$INTEGRATION" -eq 1 ]]; then
    python3 -I "$SCRIPT_DIR/verify-integration-bundle.py" "$build_revision" "$WORK_OUT"
else
    python3 -I "$SCRIPT_DIR/verify-owner-bundle.py" "$build_revision" "$WORK_OUT"
fi

if [[ "$(git -C "$SRC_DIR" rev-parse HEAD)" != "$build_revision" ||
      -n "$(git -C "$SRC_DIR" status --porcelain --untracked-files=no)" ]]; then
    err "Checkout changed during packaging; no archive published."
    exit 1
fi

mv -f -- "$WORK_OUT" "$FINAL_OUT"
: > "$MANIFEST"
echo "$FINAL_OUT" >> "$MANIFEST"

if [[ "$INTEGRATION" -eq 0 ]]; then
    SRC_TARBALL="$DIST_DIR/windows-11-kde-theme-${FULL_VER}.tar"
    python3 -I "$SCRIPT_DIR/build-source-tarball.py" --check
    python3 -I "$SCRIPT_DIR/build-source-tarball.py" --output "$SRC_TARBALL"
    echo "$SRC_TARBALL" >> "$MANIFEST"
fi

for stale in "$DIST_DIR"/*.zip "$DIST_DIR"/*.tar "$DIST_DIR"/*.tar.gz; do
    [[ -e "$stale" ]] || continue
    if ! grep -qxF "$stale" "$MANIFEST"; then
        warn "Removing stale artifact: $(basename "$stale")"
        rm -f "$stale"
    fi
done

step "built $(basename "$FINAL_OUT")  (from ${build_short})"
echo ""
info "Done. Unified archive in ${DIST_DIR}:"
sed "s|^$DIST_DIR/|    |" "$MANIFEST"
