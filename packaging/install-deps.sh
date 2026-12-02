#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────────
#  install-deps.sh — shared dependency installer delegating to distro-map.py
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"

if ! command -v python3 &>/dev/null; then
    warn "python3 not found — attempting bootstrap install first..."
    install_packages python3 || { err "python3 could not be installed."; exit 1; }
fi

mapfile -t runtime_pkgs < <(python3 -I "$SRC_DIR/scripts/distro-map.py" print-deps --section runtime 2>/dev/null || true)
mapfile -t build_pkgs < <(python3 -I "$SRC_DIR/scripts/distro-map.py" print-deps --section build 2>/dev/null || true)

if [ "${#runtime_pkgs[@]}" -eq 0 ]; then
    warn "Unknown package manager or distro: install Kvantum, Python 3 (Pillow, FontTools, PyGObject),"
    warn "and the KF6/Plasma6/KWin6 C++ build headers listed in README.md."
    exit 0
fi

if prebuilt_available; then
    info "Dependencies (runtime only; verified prebuilt C++ plugins matched)..."
    install_packages "${runtime_pkgs[@]}" || { err "Required runtime dependencies could not be installed."; exit 1; }
else
    info "Dependencies (runtime + C++ plugin build headers)..."
    install_packages "${runtime_pkgs[@]}" "${build_pkgs[@]}" || { err "Required runtime or build dependencies could not be installed."; exit 1; }
fi
