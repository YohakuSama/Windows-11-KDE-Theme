#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared distribution dependency mapping, Qt6 plugin path discovery, and ABI key resolution."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

PACKAGE_NAME = "windows-11-kde-theme"
PROJECT_URL = "https://github.com/YohakuSama/Windows-11-KDE-Theme"

DISTRO_PACKAGES: dict[str, dict[str, tuple[str, ...]]] = {
    "fedora": {
        "runtime": (
            "plasma-desktop",
            "plasma-workspace",
            "bluedevil",
            "plasma-nm",
            "plasma-pa",
            "powerdevil",
            "kwin",
            "kvantum",
            "kf6-kconfig",
            "kf6-kirigami",
            "qt6-qt5compat",
            "qt6-qtsvg",
            "python3",
            "python3-pillow",
            "python3-fonttools",
            "python3-gobject",
            "hicolor-icon-theme",
            "libcanberra",
            "sound-theme-freedesktop",
        ),
        "build": (
            "gcc-c++",
            "cmake",
            "ninja-build",
            "extra-cmake-modules",
            "gettext",
            "icoutils",
            "librsvg2-tools",
            "qt6-qtbase-devel",
            "qt6-qtbase-private-devel",
            "qt6-qtdeclarative-devel",
            "qt6-qttools-devel",
            "kf6-kpackage-devel",
            "kf6-kconfig-devel",
            "kf6-ki18n-devel",
            "kf6-kcoreaddons-devel",
            "kf6-kwindowsystem-devel",
            "kf6-kio-devel",
            "kf6-kiconthemes-devel",
            "kf6-kitemmodels-devel",
            "kf6-kservice-devel",
            "kf6-kxmlgui-devel",
            "kf6-kglobalaccel-devel",
            "kf6-kjobwidgets-devel",
            "kf6-kcmutils-devel",
            "kf6-knotifications-devel",
            "libplasma-devel",
            "plasma-workspace-devel",
            "plasma-activities-devel",
            "plasma-activities-stats-devel",
            "libksysguard-devel",
            "kwin-devel",
            "libdrm-devel",
            "libepoxy-devel",
            "vulkan-loader-devel",
            "wayland-devel",
        ),
    },
    "opensuse": {
        "runtime": (
            "plasma6-desktop",
            "plasma6-workspace",
            "bluedevil6",
            "plasma6-nm",
            "plasma6-pa",
            "powerdevil6",
            "kwin6",
            "kvantum-manager",
            "kvantum-qt6",
            "kf6-kconfig",
            "kf6-kirigami",
            "libQt6Core5Compat6",
            "libQt6Svg6",
            "python3",
            "python3-Pillow",
            "python3-fonttools",
            "python3-gobject",
            "hicolor-icon-theme",
            "libcanberra0",
            "sound-theme-freedesktop",
        ),
        "build": (
            "gcc-c++",
            "cmake",
            "ninja",
            "kf6-extra-cmake-modules",
            "gettext-tools",
            "icoutils",
            "rsvg-convert",
            "qt6-base-devel",
            "qt6-base-private-devel",
            "qt6-declarative-devel",
            "qt6-tools-devel",
            "kf6-kpackage-devel",
            "kf6-kconfig-devel",
            "kf6-ki18n-devel",
            "kf6-kcoreaddons-devel",
            "kf6-kwindowsystem-devel",
            "kf6-kio-devel",
            "kf6-kiconthemes-devel",
            "kf6-kitemmodels-devel",
            "kf6-kservice-devel",
            "kf6-kxmlgui-devel",
            "kf6-kglobalaccel-devel",
            "kf6-kjobwidgets-devel",
            "kf6-kcmutils-devel",
            "kf6-knotifications-devel",
            "libplasma6-devel",
            "plasma6-workspace-devel",
            "plasma6-activities-devel",
            "plasma6-activities-stats-devel",
            "libksysguard6-devel",
            "kwin6-devel",
            "libdrm-devel",
            "libepoxy-devel",
            "vulkan-devel",
            "wayland-devel",
        ),
    },
    "arch": {
        "runtime": (
            "plasma-desktop",
            "plasma-workspace",
            "bluedevil",
            "plasma-nm",
            "plasma-pa",
            "powerdevil",
            "kwin",
            "libplasma",
            "kvantum",
            "kirigami",
            "qt6-base",
            "qt6-declarative",
            "qt6-5compat",
            "qt6-svg",
            "kconfig",
            "ki18n",
            "kcoreaddons",
            "kwindowsystem",
            "kio",
            "kiconthemes",
            "kitemmodels",
            "kservice",
            "kxmlgui",
            "kglobalaccel",
            "kjobwidgets",
            "knotifications",
            "kpackage",
            "plasma-activities",
            "plasma-activities-stats",
            "libksysguard",
            "libdrm",
            "libepoxy",
            "vulkan-icd-loader",
            "wayland",
            "python",
            "python-pillow",
            "python-fonttools",
            "python-gobject",
            "hicolor-icon-theme",
            "libcanberra",
            "sound-theme-freedesktop",
        ),
        "build": (
            "gcc",
            "cmake",
            "ninja",
            "pkgconf",
            "extra-cmake-modules",
            "gettext",
            "qt6-tools",
            "icoutils",
            "librsvg",
            "kcmutils",
            "vulkan-headers",
        ),
    },
    "debian": {
        "runtime": (
            "plasma-desktop",
            "plasma-workspace",
            "bluedevil",
            "plasma-nm",
            "plasma-pa",
            "powerdevil",
            "kwin-wayland",
            "libkf6config-bin",
            "qt6-style-kvantum",
            "qml6-module-org-kde-kirigami",
            "qml6-module-qt5compat-graphicaleffects",
            "python3",
            "python3-pil",
            "python3-fonttools",
            "python3-gi",
            "hicolor-icon-theme",
            "libcanberra0",
            "libcanberra-pulse",
            "sound-theme-freedesktop",
        ),
        "build": (
            "g++",
            "cmake",
            "ninja-build",
            "extra-cmake-modules",
            "gettext",
            "icoutils",
            "librsvg2-bin",
            "qt6-base-dev",
            "qt6-base-private-dev",
            "qt6-declarative-dev",
            "qt6-tools-dev",
            "libkf6package-dev",
            "libkf6config-dev",
            "libkf6i18n-dev",
            "libkf6coreaddons-dev",
            "libkf6windowsystem-dev",
            "libkf6kio-dev",
            "libkf6iconthemes-dev",
            "libkf6itemmodels-dev",
            "libkf6service-dev",
            "libkf6xmlgui-dev",
            "libkf6globalaccel-dev",
            "libkf6jobwidgets-dev",
            "libkf6cmutils-dev",
            "libkf6notifications-dev",
            "libplasma-dev",
            "plasma-workspace-dev",
            "libplasmaactivities-dev",
            "libplasmaactivitiesstats-dev",
            "libksysguard-dev",
            "kwin-dev",
            "libdrm-dev",
            "libepoxy-dev",
            "libvulkan-dev",
            "libwayland-dev",
        ),
    },
    "neon": {
        "runtime": (
            "plasma-desktop",
            "plasma-workspace",
            "bluedevil",
            "plasma-nm",
            "plasma-pa",
            "powerdevil",
            "kwin-wayland",
            "kf6-kconfig",
            "kf6-kirigami",
            "qt6-5compat",
            "qt6-style-kvantum",
            "python3",
            "python3-pil",
            "python3-fonttools",
            "python3-gi",
            "hicolor-icon-theme",
            "libcanberra0",
            "libcanberra-pulse",
            "sound-theme-freedesktop",
        ),
        "build": (
            "g++",
            "cmake",
            "ninja-build",
            "kf6-extra-cmake-modules",
            "gettext",
            "icoutils",
            "librsvg2-bin",
            "qt6-base-dev",
            "qt6-declarative-dev",
            "qt6-tools-dev",
            "kf6-kpackage-dev",
            "kf6-kconfig-dev",
            "kf6-ki18n-dev",
            "kf6-kcoreaddons-dev",
            "kf6-kwindowsystem-dev",
            "kf6-kio-dev",
            "kf6-kiconthemes-dev",
            "kf6-kitemmodels-dev",
            "kf6-kservice-dev",
            "kf6-kxmlgui-dev",
            "kf6-kglobalaccel-dev",
            "kf6-kjobwidgets-dev",
            "kf6-kcmutils-dev",
            "kf6-knotifications-dev",
            "libplasma-dev",
            "plasma-workspace-dev",
            "plasma-activities-dev",
            "plasma-activities-stats-dev",
            "libksysguard-dev",
            "kwin-dev",
            "libdrm-dev",
            "libepoxy-dev",
            "libvulkan-dev",
            "libwayland-dev",
        ),
    },
}
DISTRO_PACKAGES["ubuntu"] = DISTRO_PACKAGES["debian"]


def repo_root(start: Path | None = None) -> Path:
    base = (start or Path(__file__).resolve()).parent
    if base.name == "scripts" or base.name == "packaging":
        return base.parent
    return base


def resolve_version(root: Path | None = None) -> str:
    root = repo_root() if root is None else Path(root)
    for rel in (
        "platform/plasma/globaltheme/metadata.json",
        "plasma/look-and-feel/org.kde.windowsmodern.dark/metadata.json",
        "VERSION",
    ):
        candidate = root / rel
        if candidate.is_file():
            if candidate.name == "VERSION":
                ver = candidate.read_text(encoding="utf-8").strip()
                if ver:
                    return ver
            else:
                data = json.loads(candidate.read_text(encoding="utf-8"))
                ver = str(data.get("KPlugin", {}).get("Version", "")).strip()
                if ver:
                    return ver
    raise ValueError(f"Could not determine {PACKAGE_NAME} version from {root}")


def parse_os_release(path: Path = Path("/etc/os-release")) -> dict[str, str]:
    fields: dict[str, str] = {}
    if not path.is_file():
        return fields
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        val = val.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
            val = val[1:-1]
        fields[key.strip()] = val
    return fields


def detect_distro(os_release_path: Path = Path("/etc/os-release")) -> dict[str, str]:
    info = parse_os_release(os_release_path)
    distro_id = info.get("ID", "").lower()
    id_like = info.get("ID_LIKE", "").lower().split()
    tokens = [distro_id, *id_like]
    version_id = info.get("VERSION_ID", "")
    codename = info.get("VERSION_CODENAME", "")

    if distro_id == "nixos" or "nixos" in tokens:
        family = "nixos"
    elif distro_id == "neon":
        family = "neon"
    elif distro_id in ("arch", "cachyos", "endeavouros", "manjaro", "garuda") or "arch" in tokens:
        family = "arch"
    elif distro_id in ("fedora", "nobara", "ultramarine") or "fedora" in tokens:
        family = "fedora"
    elif distro_id.startswith("opensuse") or "opensuse" in tokens or "suse" in tokens:
        family = "opensuse"
    elif distro_id in ("ubuntu", "kubuntu", "tuxedo", "pop", "linuxmint") or "ubuntu" in tokens:
        family = "ubuntu"
    elif distro_id == "debian" or "debian" in tokens:
        family = "debian"
    else:
        family = "generic"

    return {
        "id": distro_id or "unknown",
        "id_like": " ".join(id_like),
        "version_id": version_id,
        "codename": codename,
        "family": family,
    }


def _run_quiet(cmd: list[str]) -> str:
    try:
        out = subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True)
        return out.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def detect_qt_plugin_dir(prefix: str = "/usr", mode: str = "system") -> str:
    override = os.environ.get("WM_QT_PLUGIN_DIR", "").strip()
    if override:
        return override

    if mode == "user":
        home = Path(os.environ.get("HOME", str(Path.home())))
        data_home = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share"))
        local_root = data_home.parent
        if (local_root / "lib/qt-6/plugins").is_dir() and not (local_root / "lib/qt6/plugins").is_dir():
            return str(local_root / "lib/qt-6/plugins")
        return str(local_root / "lib/qt6/plugins")

    prefix_norm = prefix.rstrip("/") or "/usr"
    for tool, args in (
        ("qtpaths6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("qtpaths-qt6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib64/qt6/bin/qtpaths6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib64/qt6/bin/qtpaths", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib/qt6/bin/qtpaths6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib/qt6/bin/qtpaths", ["-query", "QT_INSTALL_PLUGINS"]),
        ("qtpaths6", ["--plugin-dir"]),
        ("qmake6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("qmake-qt6", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib64/qt6/bin/qmake", ["-query", "QT_INSTALL_PLUGINS"]),
        ("/usr/lib/qt6/bin/qmake", ["-query", "QT_INSTALL_PLUGINS"]),
    ):
        exe = tool if os.path.isabs(tool) else shutil.which(tool)
        if not exe or not os.access(exe, os.X_OK):
            continue
        res = _run_quiet([exe, *args])
        if res and os.path.isabs(res) and ("/qt6" in res or "/qt-6" in res):
            if res.startswith("/usr/") and prefix_norm != "/usr":
                return prefix_norm + res[len("/usr"):]
            if not res.startswith("/nix/store/"):
                return res
            if prefix_norm.startswith("/nix/store/"):
                return res

    if shutil.which("dpkg-architecture"):
        multiarch = _run_quiet(["dpkg-architecture", "-qDEB_HOST_MULTIARCH"])
        if multiarch:
            return f"{prefix_norm}/lib/{multiarch}/qt6/plugins"

    for candidate in (
        f"{prefix_norm}/lib64/qt6/plugins",
        f"{prefix_norm}/lib/x86_64-linux-gnu/qt6/plugins",
        f"{prefix_norm}/lib/aarch64-linux-gnu/qt6/plugins",
        f"{prefix_norm}/lib/qt6/plugins",
    ):
        if os.path.isdir(candidate):
            return candidate

    distro = detect_distro()
    if distro["family"] in ("fedora", "opensuse") and os.path.isdir("/usr/lib64"):
        return f"{prefix_norm}/lib64/qt6/plugins"
    return f"{prefix_norm}/lib/qt6/plugins"


def _clean_pkg_version(raw: str) -> str:
    if not raw:
        return ""
    ver = raw.strip().splitlines()[0].strip()
    if ":" in ver:
        ver = ver.split(":", 1)[1]
    ver = re.split(r"[-+~]", ver, maxsplit=1)[0]
    m = re.match(r"^(\d+\.\d+(?:\.\d+)?)", ver)
    return m.group(1) if m else ""


def _query_first_pkg_version(candidates: tuple[str, ...]) -> str:
    if shutil.which("rpm"):
        for pkg in candidates:
            ver = _clean_pkg_version(_run_quiet(["rpm", "-q", "--qf", "%{VERSION}", pkg]))
            if ver:
                return ver
    if shutil.which("pacman"):
        for pkg in candidates:
            out = _run_quiet(["pacman", "-Q", pkg])
            if out and " " in out:
                ver = _clean_pkg_version(out.split()[1])
                if ver:
                    return ver
    if shutil.which("dpkg-query"):
        for pkg in candidates:
            ver = _clean_pkg_version(_run_quiet(["dpkg-query", "-W", "-f=${Version}", pkg]))
            if ver:
                return ver
    return ""


def platform_abi_key() -> str:
    distro = detect_distro()
    distro_id = re.sub(r"[^a-z0-9._-]", "", distro["id"])
    ver_tag = re.sub(r"[^a-z0-9._-]", "", distro["version_id"] or distro["codename"])
    if not distro_id or distro_id == "unknown" or distro["family"] == "nixos":
        return ""

    plasma = _query_first_pkg_version(
        ("plasma-workspace-libs", "plasma6-workspace", "plasma-workspace", "libplasma6", "libplasma")
    )
    kwin = _query_first_pkg_version(
        ("kwin-libs", "kwin6", "libkwin6", "kwin-common", "kwin-wayland", "kwin")
    )
    qt = _query_first_pkg_version(
        ("qt6-qtbase", "libQt6Core6", "libqt6core6t64", "libqt6core6", "qt6-base")
    )
    if not (plasma and kwin and qt):
        return ""

    arch = platform.machine() or "unknown"
    prefix = f"{distro_id}{ver_tag}" if ver_tag and not distro_id.endswith(ver_tag) else distro_id
    return f"{prefix}-plasma{plasma}-kwin{kwin}-qt{qt}-{arch}"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("version")
    sub.add_parser("distro-json")
    sub.add_parser("platform-key")

    p_qt = sub.add_parser("qt-plugin-dir")
    p_qt.add_argument("--prefix", default="/usr")
    p_qt.add_argument("--mode", choices=("system", "user"), default="system")

    p_deps = sub.add_parser("print-deps")
    p_deps.add_argument("--family", default="")
    p_deps.add_argument("--section", choices=("runtime", "build", "all"), default="all")

    args = parser.parse_args(argv)
    if args.cmd == "version":
        print(resolve_version())
        return 0
    if args.cmd == "distro-json":
        print(json.dumps(detect_distro(), sort_keys=True))
        return 0
    if args.cmd == "platform-key":
        key = platform_abi_key()
        if key:
            print(key)
        return 0
    if args.cmd == "qt-plugin-dir":
        print(detect_qt_plugin_dir(prefix=args.prefix, mode=args.mode))
        return 0
    if args.cmd == "print-deps":
        family = args.family or detect_distro()["family"]
        spec = DISTRO_PACKAGES.get(family)
        if not spec:
            return 1
        items: list[str] = []
        if args.section in ("runtime", "all"):
            items.extend(spec["runtime"])
        if args.section in ("build", "all"):
            items.extend(spec["build"])
        seen: set[str] = set()
        deduped = [x for x in items if not (x in seen or seen.add(x))]
        print("\n".join(deduped))
        return 0
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
