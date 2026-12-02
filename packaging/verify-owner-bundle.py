#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fail closed on incomplete, stale, corrupt or redundant unified theme ZIPs."""
from collections import Counter
from pathlib import Path, PurePosixPath
import hashlib
import json
import re
import stat
import subprocess
import sys
from zipfile import ZipFile

DEV_PATHS = (
    "26H2", "tests", ".github", "plans", "AGENTS.md", "CLAUDE.md",
    "core", "modules", "platform", "packaging", "debian", "distro",
    "scripts/materialize-modules.py", "scripts/build-source-tarball.py",
    ".editorconfig", ".shellcheckrc", ".gitignore", ".gitattributes", ".gitmodules",
    "CONTRIBUTING.md", "PRODUCT.md", "docs/CONTRIBUTING.md",
    "verify-all.sh", "docs/icon-pack", "docs/screenshots",
    "docs/PANEL_UI_CONTRACT.md", "docs/PLASMA_SYSTEMTRAY_ARCHITECTURE.md",
    "docs/RELEASE.md", "docs/STYLE.md",
    "docs/SYSTEMTRAY_ARCHITECTURE.md",
    "docs/WINDOWS11_FIDELITY.md", "docs/NATIVE_COVERAGE.md",
    "docs/PROJECT_QUALITY_LEDGER.md",
    "docs/windows11-resource-index.json",
    "scripts/ci-build.sh", "scripts/check-qml-syntax.sh",
    "scripts/capture-screenshots.sh", "scripts/commit-icons.sh",
    "scripts/gen-switch-svg.py", "scripts/icon-coverage.py",
    "scripts/inspect-shell-resources.py", "scripts/package-plugins.sh",
    "scripts/package.sh", "scripts/release.sh",
    "scripts/update-plm.sh", "scripts/update-previews.sh",
    "scripts/verify-integration-bundle.py", "scripts/verify-owner-bundle.py",
    "plasma/applets/org.kde.windowsmodern.icontasks/verify.sh",
    "plasma/applets/org.kde.windowsmodern.icontasks/Messages.sh",
    "plasma/applets/org.kde.windowsmodern.systemtray/verify.sh",
)


def archive_excludes(revision=None):
    """Source-only aliases must never enter a self-contained installation ZIP."""
    root = Path(__file__).absolute().parents[1]
    if revision is not None:
        if not re.fullmatch(r"[0-9a-f]{40}", revision):
            raise ValueError("Invalid source revision")
        manifest = json.loads(subprocess.check_output(
            ["git", "-C", str(root), "show", revision + ":core/source-map.json"]))
    else:
        path = root / "core/source-map.json"
        manifest = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}
    aliases = manifest.get("linked_files", [])
    return [*(":(exclude,literal)" + p for p in dict.fromkeys((*DEV_PATHS, *aliases))),
            ":(exclude,glob)View-*.png", ":(exclude,glob)plasma/**/tests/**"]


def is_development_file(name):
    parts = PurePosixPath(name).parts
    return (not parts
            or any(name == p or name.startswith(p + "/") for p in DEV_PATHS)
            or (len(parts) == 1 and re.fullmatch(r"View-.*\.png", name))
            or (parts[0] == "plasma" and "tests" in parts[1:-1])
            or any(p in (".git", "__pycache__", "wm-build") for p in parts))


def _is_zip_symlink(info):
    return info.create_system == 3 and stat.S_ISLNK(info.external_attr >> 16)


def verify_script_payload(bundle, prefix):
    """Source-only aliases must not survive in a standalone archive."""
    for item in bundle.infolist():
        if item.filename.startswith(prefix + "scripts/") and _is_zip_symlink(item):
            raise ValueError("Script source alias in installation ZIP: " + item.filename)


def _sha256_zip_member(z, info):
    digest = hashlib.sha256()
    with z.open(info) as stream:
        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def verify_native_assets_bundle(z, prefix, mapping):
    """Verify bundled native-assets/{core,cursors,shell-assets} manifests and SHA-256 hashes."""
    core_prefix = prefix + "native-assets/core/"
    cursors_prefix = prefix + "native-assets/cursors/"
    shell_prefix = prefix + "native-assets/shell-assets/"

    try:
        core_manifest = json.loads(z.read(core_prefix + "manifest.json"))
    except KeyError as exc:
        raise ValueError("Missing native-assets/core/manifest.json") from exc
    core_outputs = core_manifest.get("outputs")
    if not isinstance(core_outputs, dict) or not core_outputs:
        raise ValueError("Empty native-assets/core outputs")

    actual_core = {
        name[len(core_prefix):]
        for name in z.namelist()
        if name.startswith(core_prefix) and not z.getinfo(name).is_dir()
    }
    if actual_core - (set(core_outputs) | {"manifest.json"}):
        raise ValueError("Unused native resource in native-assets/core")

    for rel, meta in core_outputs.items():
        try:
            info = z.getinfo(core_prefix + rel)
        except KeyError as exc:
            raise ValueError("Missing native-assets/core file: " + rel) from exc
        if info.is_dir() or _is_zip_symlink(info):
            raise ValueError("Invalid native-assets/core member: " + rel)
        expected_sha = meta.get("sha256") if isinstance(meta, dict) else None
        if not expected_sha or _sha256_zip_member(z, info) != expected_sha:
            raise ValueError("Native asset hash mismatch: " + rel)

    for section, subdir in (("icons", "icons"), ("icons_light", "icons-light")):
        for targets in mapping.get(section, {}).values():
            for target in targets.split():
                rel = f"{subdir}/{target}.svg"
                if rel not in core_outputs:
                    raise ValueError("Missing mapped icon output: " + rel)

    for req_core in (
        "fonts/segoeui.ttf",
        "fonts/SegUIVar.ttf",
        "fonts/consola.ttf",
        "fonts/CascadiaMono.ttf",
        "sounds/windows-modern/index.theme",
        "sounds/windows-modern-light/index.theme",
        "wallpapers/Windows-modern/metadata.json",
        "wallpapers/Windows-modern-lock/metadata.json",
    ):
        if req_core not in core_outputs:
            raise ValueError("Missing required core asset: " + req_core)

    try:
        cursor_manifest = json.loads(z.read(cursors_prefix + "manifest.json"))
    except KeyError as exc:
        raise ValueError("Missing native-assets/cursors/manifest.json") from exc
    if cursor_manifest.get("format") != "windows-modern-cursor-assets-v1":
        raise ValueError("Invalid cursor manifest format")
    cursor_outputs = cursor_manifest.get("outputs")
    if not isinstance(cursor_outputs, dict) or not cursor_outputs:
        raise ValueError("Empty cursor outputs")
    cursor_symlinks = cursor_manifest.get("symlinks") or {}
    actual_cursors = {
        name[len(cursors_prefix):]
        for name in z.namelist()
        if name.startswith(cursors_prefix) and not z.getinfo(name).is_dir()
    }
    if actual_cursors - (set(cursor_outputs) | set(cursor_symlinks) | {"manifest.json"}):
        raise ValueError("Unused file in native-assets/cursors")
    for rel, meta in cursor_outputs.items():
        try:
            info = z.getinfo(cursors_prefix + rel)
        except KeyError as exc:
            raise ValueError("Missing cursor output: " + rel) from exc
        expected_sha = meta.get("sha256") if isinstance(meta, dict) else None
        if expected_sha and not _is_zip_symlink(info):
            if _sha256_zip_member(z, info) != expected_sha:
                raise ValueError("Cursor hash mismatch: " + rel)
    for rel, target in cursor_symlinks.items():
        try:
            info = z.getinfo(cursors_prefix + rel)
        except KeyError as exc:
            raise ValueError("Missing cursor symlink: " + rel) from exc
        if not _is_zip_symlink(info) or z.read(info).decode("utf-8", errors="surrogateescape") != target:
            raise ValueError("Invalid cursor symlink in ZIP: " + rel)
    for req_cur in (
        "Windows-Modern-26H2/index.theme",
        "Windows-Modern-26H2/cursors/left_ptr",
        "Windows-Modern-26H2/cursors/xterm",
        "Windows-Modern-26H2/cursors/watch",
        "Windows-Modern-26H2/cursors/context-menu",
    ):
        if cursors_prefix + req_cur not in z.namelist():
            raise ValueError("Missing required XCursor entry: " + req_cur)

    try:
        shell_manifest = json.loads(z.read(shell_prefix + "manifest.json"))
    except KeyError as exc:
        raise ValueError("Missing native-assets/shell-assets/manifest.json") from exc
    if shell_manifest.get("format") != "windows-modern-shell-assets-v1":
        raise ValueError("Invalid shell-assets manifest format")
    shell_outputs = shell_manifest.get("outputs")
    if not isinstance(shell_outputs, dict) or "account/default.png" not in shell_outputs:
        raise ValueError("Incomplete shell-assets outputs")
    actual_shell = {
        name[len(shell_prefix):]
        for name in z.namelist()
        if name.startswith(shell_prefix) and not z.getinfo(name).is_dir()
    }
    if actual_shell - (set(shell_outputs) | {"manifest.json"}):
        raise ValueError("Unused file in native-assets/shell-assets")
    for rel, meta in shell_outputs.items():
        try:
            info = z.getinfo(shell_prefix + rel)
        except KeyError as exc:
            raise ValueError("Missing shell-assets file: " + rel) from exc
        if info.is_dir() or _is_zip_symlink(info):
            raise ValueError("Invalid shell-assets member: " + rel)
        expected_sha = meta.get("sha256") if isinstance(meta, dict) else None
        if not expected_sha or _sha256_zip_member(z, info) != expected_sha:
            raise ValueError("Shell asset hash mismatch: " + rel)

    return len(core_outputs) + len(cursor_outputs) + len(shell_outputs)


def verify(revision, filename):
    filename = Path(filename)
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Expected full Git commit SHA")
    with ZipFile(filename) as z:
        members = [i.filename for i in z.infolist() if not i.is_dir()]
        if any(n > 1 for n in Counter(members).values()):
            raise ValueError("Duplicate ZIP members")
        roots = {PurePosixPath(n).parts[0] for n in members}
        if len(roots) != 1 or any(PurePosixPath(n).is_absolute() or ".." in PurePosixPath(n).parts for n in members):
            raise ValueError("Invalid archive paths")
        prefix = next(iter(roots)) + "/"
        for name in members:
            if not name.startswith(prefix) or is_development_file(name[len(prefix):]):
                raise ValueError("Development payload in release ZIP: " + name)
        verify_script_payload(z, prefix)
        required = (
            "INTEGRATION-BUILD", "install.sh", "install-nixos.sh",
            "uninstall.sh", "third_party/plasma-login-manager/CMakeLists.txt",
            "nix/test-runtime.nix", "scripts/prepare-native-assets.sh",
            "scripts/cursor-assets.sh",
            "icons/windows-modern/index.theme",
            "icons/windows-modern-light/index.theme",
            "app-decorations/kvantum/live-reload-1.1.9.patch",
            "nix/konsole-chrome.nix", "app-decorations/konsole/CMakeLists.txt",
            "app-decorations/konsole/windowsmodernchrome.cpp",
            "app-decorations/konsole/windowsmodernchrome.in.json",
            "app-decorations/konsole/captionsnapbridge.h",
            "app-decorations/konsole/captionsnapbridge.cpp",
            "app-decorations/konsole/chromeshadow.h",
            "app-decorations/konsole/chromeshadow.cpp",
            "scripts/konsole-chrome.sh", "docs/APP_WINDOW_CHROME.md",
            "nix/dolphin-chrome.nix", "app-decorations/dolphin/statusbar-margins.patch",
            "app-decorations/dolphin/tab-controls.patch",
            "app-decorations/dolphin/explorer-chrome.patch",
            "app-decorations/dolphin/compact-contextmenu.patch",
            "scripts/fix-dolphin-statusbar.sh",
            "plasma/kwinscripts/org.kde.windowsmodern.snaplayouts/contents/ui/CaptionSnapPicker.qml",
            "scripts/import-windows-assets.py", "scripts/native-assets-map.json",
            "scripts/native_assets_input.py",
            "scripts/native_pe_resources.py",
            "scripts/native_pri_resources.py", "scripts/import-shell-assets.py",
            "scripts/import-cursor-assets.py",
            "scripts/nixos-test-state.py",
            "scripts/check-nixos-assets.py",
            "scripts/check-native-icon-import.py",
            "scripts/check-native-wallpaper.py",
            "scripts/check-startmenu-keys.py",
            "scripts/check-applet-load-log.py",
            "scripts/distro-map.py",
            "scripts/stage-install.py",
            "scripts/windows-11-kde-theme",
            "scripts/install-translations.py",
            "scripts/windows-shortcuts.py",
            "scripts/desktop-contextmenu.py",
            "scripts/app-appearance.py",
            "scripts/set-wallpaper.sh",
            "scripts/theme/window-frames.py", "scripts/theme/palette.json",
            "color-schemes/WindowsModern.colors.in",
            "scripts/theme/appearance-packages.py", "scripts/theme/sync-accent.py",
            "scripts/theme/accent-algorithms.py", "scripts/theme/accent-renderers.py",
            "scripts/theme/appearance-host.py",
            "scripts/theme/accent-control.py", "scripts/theme/wallpaper-icc.py",
            "scripts/theme/theme-files.py",
            "translations/zh_CN.json",
            "translations/zh_TW.json",
            "translations/ja.json",
            "translations/ko.json",
            "translations/de.json",
            "translations/fr.json",
            "translations/es.json",
            "translations/ru.json",
            "translations/pt_BR.json",
            "translations/it.json",
            "config/kxmlgui5/dolphin/dolphinui.rc",
            "config/kxmlgui5/konsole/sessionui.rc",
            "config/kxmlgui5/konsole/stock-26.08-sessionui.rc",
            "config/kxmlgui5/konsole/stock-26.08-konsoleui.rc",
            "nix/plymouth-theme.nix",
            "flake.nix",
            "nix/options.nix",
            "nix/packages.nix",
            "nix/nixos-module.nix",
            "nix/hm-module.nix",
            "scripts/theme/boot-frames.py",
            "plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/main.qml",
            "plasma/applets/org.kde.windowsmodern.digitalclock/contents/ui/main.qml",
            "scripts/install-icons.sh", "scripts/install-themes.sh",
            "scripts/install-sounds.sh", "scripts/install-fonts.sh",
            "scripts/verify-nixos-runtime.py",
            "plasma/applets/org.kde.windowsmodern.systemtray/systemtray.cpp",
            "plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/PanelStatusGlyph.qml",
            "plasma/applets/org.kde.windowsmodern.icontasks/CMakeLists.txt",
            "plasma/containmentactions/org.kde.windowsmodern.contextmenu/CMakeLists.txt",
            "plasma/kwineffects/org.kde.windowsmodern.roundedcorners/CMakeLists.txt",
            "plasma/kwineffects/org.kde.windowsmodern.roundedcorners/cornerseffect.cpp",
            "plasma/look-and-feel/org.kde.windowsmodern.dark/contents/previews/preview.png",
            "plasma/look-and-feel/org.kde.windowsmodern.dark/contents/previews/fullscreenpreview.jpg",
        )
        for name in required:
            if prefix + name not in members or z.getinfo(prefix + name).file_size == 0:
                raise ValueError("Missing/empty bundle payload: " + name)
        if z.read(prefix + "INTEGRATION-BUILD").decode().strip() != revision:
            raise ValueError("ZIP revision differs from checkout")
        mapping = json.loads(z.read(prefix + "scripts/native-assets-map.json"))
        checked_assets = verify_native_assets_bundle(z, prefix, mapping)
        corrupt = z.testzip()
        if corrupt is not None:
            raise ValueError("Corrupt ZIP member: " + corrupt)
    print(f"Verified unified release ZIP: {filename.stat().st_size:,} bytes, {revision}, "
          f"{checked_assets} verified native assets")


if __name__ == "__main__":
    if len(sys.argv) in (2, 3) and sys.argv[1] == "--archive-excludes":
        print("\n".join(archive_excludes(sys.argv[2] if len(sys.argv) == 3 else None)))
        raise SystemExit(0)
    if len(sys.argv) != 3:
        raise SystemExit("usage: verify-owner-bundle.py SHA ZIP")
    verify(sys.argv[1], sys.argv[2])
