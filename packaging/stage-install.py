#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Unified multi-distro build, resource generation, DESTDIR staging, and verification engine.

Used identically by native distro packages (Arch PKGBUILD, Fedora/openSUSE RPM,
Debian/Ubuntu/KDE neon DEB, Nix Flake) and the generic compatible-distro installer.
Never mutates official KDE package files or touches normal user $HOME directories
during privileged/system staging.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent if HERE.name in ("scripts", "packaging") else HERE


def _load_distro_map():
    for candidate in (HERE / "distro-map.py", REPO_ROOT / "packaging/distro-map.py", REPO_ROOT / "scripts/distro-map.py"):
        if candidate.is_file():
            spec = importlib.util.spec_from_file_location("wm_distro_map", candidate)
            if spec and spec.loader:
                mod = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(mod)
                return mod
    raise RuntimeError("Could not locate distro-map.py")


DISTRO_MAP = _load_distro_map()

QML_APPLETS = (
    "org.kde.windowsmodern.digitalclock",
    "org.kde.windowsmodern.search",
    "org.kde.windowsmodern.showdesktop",
    "org.kde.windowsmodern.startmenu",
    "org.kde.windowsmodern.taskview",
)

KWIN_SCRIPTS = (
    "org.kde.windowsmodern.osd",
    "org.kde.windowsmodern.snapkeys",
    "org.kde.windowsmodern.snaplayouts",
)

LOCKSCREEN_PACKAGE = "plasma/shells/org.kde.windowsmodern.lockscreen"

PLUGIN_SPECS = {
    "lockscreen": {
        "src": "plasma/lockscreen-native",
        "so_name": "libwindowsmodernlockescape.so",
        "subdir": LOCKSCREEN_PACKAGE + "/contents/lockscreen/native",
        "share_relative": True,
        "ctest": False,
        "test_flags": (),
    },
    "icontasks": {
        "src": "plasma/applets/org.kde.windowsmodern.icontasks",
        "so_name": "org.kde.windowsmodern.icontasks.so",
        "subdir": "plasma/applets",
        "ctest": False,
        "test_flags": (),
    },
    "systemtray": {
        "src": "plasma/applets/org.kde.windowsmodern.systemtray",
        "so_name": "org.kde.windowsmodern.systemtray.so",
        "subdir": "plasma/applets",
        "ctest": True,
        "test_flags": ("-DWINDOWSMODERN_TEST_TRAY=ON",),
    },
    "contextmenu": {
        "src": "plasma/containmentactions/org.kde.windowsmodern.contextmenu",
        "so_name": "org.kde.windowsmodern.contextmenu.so",
        "subdir": "plasma/containmentactions",
        "ctest": True,
        "test_flags": ("-DWINDOWSMODERN_TEST_CONTEXTMENU=ON",),
    },
    "roundedcorners": {
        "src": "plasma/kwineffects/org.kde.windowsmodern.roundedcorners",
        "so_name": "kwin_effect_windowsmodern_corners.so",
        "subdir": "kwin/effects/plugins",
        "ctest": False,
        "test_flags": (),
    },
}

RUNTIME_SCRIPTS = (
    "config-backup.sh",
    "distro-map.py",
    "qt-plugin-dir.sh",
    "set-wallpaper.sh",
    "check-native-icon-import.py",
    "check-native-wallpaper.py",
    "native-assets-map.json",
    "verify-bundled-assets.py",
    "windows-shortcuts.py",
    "desktop-contextmenu.py",
    "app-appearance.py",
    "keyboard-labels.py",
    "theme/switch-mode.sh",
    "theme/sync-accent.py",
    "theme/accent-algorithms.py",
    "theme/accent-renderers.py",
    "theme/appearance-host.py",
    "theme/accent-control.py",
    "theme/wallpaper-icc.py",
    "theme/window-frames.py",
    "theme/theme-files.py",
    "theme/palette.json",
)

APPLET_EXCLUDE_NAMES = {"dev.sh", "verify.sh", "Messages.sh", "BUILD.md", "tests", "build", "CMakeFiles", "__pycache__"}

# Official KDE paths that MUST NEVER be staged or modified by our package.
FORBIDDEN_KDE_PATHS = (
    "share/plasma/plasmoids/org.kde.plasma.icontasks",
    "share/plasma/plasmoids/org.kde.plasma.systemtray",
    "share/plasma/shells/org.kde.plasma.desktop",
)


def _info(msg: str) -> None:
    print(f"==> {msg}", flush=True)


def _run(cmd: list[str], *, cwd: Path | None = None, env: dict[str, str] | None = None) -> None:
    subprocess.run(cmd, cwd=str(cwd) if cwd else None, env=env, check=True)


def _fast_copy(src: str | os.PathLike, dst: str | os.PathLike, *, follow_symlinks: bool = True) -> str | os.PathLike:
    """Link immutable staging inputs on the same filesystem, falling back to copy2."""
    src_p = Path(src)
    dst_p = Path(dst)
    if follow_symlinks or not src_p.is_symlink():
        try:
            target = src_p.resolve() if follow_symlinks and src_p.is_symlink() else src_p
            if target.is_file():
                os.link(target, dst_p)
                return dst
        except OSError:
            pass
    return shutil.copy2(src, dst, follow_symlinks=follow_symlinks)


def ensure_materialized_root(src_root: Path, build_dir: Path) -> Path:
    src_root = src_root.resolve()
    build_dir = build_dir.resolve()
    source_map = src_root / "core/source-map.json"
    materializer = src_root / "scripts/materialize-modules.py"
    if not source_map.is_file() or not materializer.is_file():
        return src_root

    chk = subprocess.run(
        [sys.executable, "-I", str(materializer), "--check"],
        cwd=str(src_root),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    if chk.returncode == 0:
        return src_root

    mat_root = build_dir / "materialized-src"
    # A previous staging run may contain generated files from older sources.
    _info(f"Materializing canonical sources into {mat_root}")
    if mat_root.exists():
        shutil.rmtree(mat_root)
    mat_root.mkdir(parents=True, exist_ok=True)

    skip_top = {".git", "dist", "26H2", "wm-build", "__pycache__", "native-assets"}
    for child in src_root.iterdir():
        if child.name in skip_top or (
            not child.is_symlink() and (child.resolve() == build_dir or build_dir.is_relative_to(child.resolve()))
        ):
            continue
        dst = mat_root / child.name
        if child.is_symlink():
            dst.symlink_to(os.readlink(child))
        elif child.is_dir():
            shutil.copytree(
                child,
                dst,
                symlinks=True,
                copy_function=_fast_copy,
                ignore=shutil.ignore_patterns("__pycache__", "wm-build"),
            )
        else:
            _fast_copy(child, dst, follow_symlinks=False)

    if (src_root / "native-assets").is_dir():
        (mat_root / "native-assets").symlink_to(src_root / "native-assets")

    _run([sys.executable, "-I", str(mat_root / "scripts/materialize-modules.py"), "--write"], cwd=mat_root)
    return mat_root


def verify_plugin_links(so_path: Path) -> None:
    if shutil.which("ldd"):
        proc = subprocess.run(
            ["ldd", "-r", str(so_path)],
            capture_output=True,
            text=True,
            check=False,
        )
        output = (proc.stdout or "") + "\n" + (proc.stderr or "")
        bad = [
            line.strip()
            for line in output.splitlines()
            if "not found" in line or "undefined symbol:" in line
        ]
        if bad:
            detail = "\n  ".join(bad[:20])
            raise RuntimeError(f"Unresolved symbols or missing libraries in {so_path}:\n  {detail}")

    readelf = shutil.which("readelf")
    objdump = shutil.which("objdump")
    inspector = [readelf, "-V", str(so_path)] if readelf else ([objdump, "-T", str(so_path)] if objdump else None)
    if inspector is not None:
        vproc = subprocess.run(
            inspector,
            capture_output=True,
            text=True,
            env={**os.environ, "LC_ALL": "C"},
            check=False,
        )
        if vproc.returncode == 0:
            priv = sorted(set(re.findall(r"\bQt_\d+\.\d+_PRIVATE_API\b", vproc.stdout or "")))
            if priv:
                raise RuntimeError(
                    f"Forbidden private Qt ABI dependency in {so_path}: {', '.join(priv)} "
                    "(plugins must link public Qt ABI only so minor Qt updates do not break packages)"
                )


def build_single_plugin(
    mat_root: Path,
    build_dir: Path,
    component: str,
    *,
    jobs: int,
    prebuilt_dir: Path | None = None,
    run_ctest: bool = False,
    check_links: bool = True,
) -> Path:
    if component not in PLUGIN_SPECS:
        raise ValueError(f"Unknown plugin component: {component}")
    spec = PLUGIN_SPECS[component]
    out_plugins = build_dir / "plugins"
    out_plugins.mkdir(parents=True, exist_ok=True)
    staged_so = out_plugins / spec["so_name"]

    if prebuilt_dir is not None:
        candidate = prebuilt_dir / spec["so_name"]
        if candidate.is_file() and candidate.stat().st_size > 0:
            _info(f"Reusing prebuilt plugin for {component}: {candidate}")
            if candidate.resolve() != staged_so.resolve():
                shutil.copy2(candidate, staged_so)
            staged_so.chmod(0o755)
            if check_links:
                verify_plugin_links(staged_so)
            return staged_so

    plugin_src = mat_root / spec["src"]
    if not (plugin_src / "CMakeLists.txt").is_file():
        raise FileNotFoundError(f"Missing CMakeLists.txt for {component}: {plugin_src}")

    cbuild = build_dir / "cmake" / component
    cbuild.mkdir(parents=True, exist_ok=True)
    cmake_cmd = [
        "cmake",
        "-S",
        str(plugin_src),
        "-B",
        str(cbuild),
        "-DCMAKE_BUILD_TYPE=Release",
        "-DCMAKE_INSTALL_PREFIX=/usr",
    ]
    if shutil.which("ninja"):
        cmake_cmd.extend(["-G", "Ninja"])
    if run_ctest and spec["test_flags"]:
        cmake_cmd.extend(spec["test_flags"])

    _info(f"Building C++ plugin {component} ({spec['so_name']})")
    _run(cmake_cmd)
    _run(["cmake", "--build", str(cbuild), "--parallel", str(max(1, jobs))])

    if run_ctest and spec["ctest"]:
        _run(["ctest", "--test-dir", str(cbuild), "--output-on-failure", "--no-tests=error"])

    found: Path | None = None
    direct = cbuild / "lib" / spec["subdir"] / spec["so_name"]
    if direct.is_file():
        found = direct
    else:
        matches = sorted(cbuild.rglob(spec["so_name"]))
        if matches:
            found = matches[0]
    if found is None or found.stat().st_size == 0:
        raise RuntimeError(f"CMake build for {component} did not produce {spec['so_name']}")

    shutil.copy2(found, staged_so)
    staged_so.chmod(0o755)
    if check_links:
        verify_plugin_links(staged_so)
    return staged_so


def cmd_build(args: argparse.Namespace) -> int:
    src_root = Path(args.source_dir).resolve()
    build_dir = Path(args.build_dir).resolve()
    build_dir.mkdir(parents=True, exist_ok=True)
    jobs = args.jobs or (os.cpu_count() or 2)
    prebuilt_dir = Path(args.prebuilt_dir).resolve() if args.prebuilt_dir else None

    mat_root = ensure_materialized_root(src_root, build_dir)
    components = [c.strip() for c in args.components.split(",") if c.strip()]

    def _run_asset_tasks() -> None:
        native_root = src_root / "native-assets"
        if not (native_root / "core/manifest.json").is_file():
            raise RuntimeError(f"Missing bundled native-assets in {native_root}")
        appearance_out = build_dir / "appearance"
        locale_out = build_dir / "locale"
        cursors_out = build_dir / "cursors"
        for d in (appearance_out, locale_out, cursors_out):
            if d.exists():
                shutil.rmtree(d)
        locale_out.mkdir(parents=True, exist_ok=True)

        def _prep_cursors():
            shutil.copytree(native_root / "cursors", cursors_out, symlinks=True, copy_function=_fast_copy)
            _run([sys.executable, "-I", str(mat_root / "scripts/verify-bundled-assets.py"), "--repair-cursor-symlinks", str(cursors_out)], cwd=mat_root)

        asset_fns = [
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/theme/appearance-packages.py"), str(appearance_out), "--component", "runtime"], cwd=mat_root),
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/install-translations.py"), "--locale-dir", str(locale_out)], cwd=mat_root),
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/check-native-icon-import.py"), "--check-light", str(native_root / "core"), str(mat_root / "scripts/native-assets-map.json")], cwd=mat_root),
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/check-native-wallpaper.py"), str(native_root / "core"), str(native_root / "core/wallpapers/Windows-modern"), "Windows-modern"], cwd=mat_root),
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/check-native-wallpaper.py"), str(native_root / "core"), str(native_root / "core/wallpapers/Windows-modern-lock"), "Windows-modern-lock"], cwd=mat_root),
            lambda: _run([sys.executable, "-I", str(mat_root / "scripts/verify-bundled-assets.py"), "--verify-shell", str(native_root / "shell-assets")], cwd=mat_root),
            _prep_cursors,
        ]
        _info("Generating appearance packages, locales, cursors, and verifying 26H2 assets in parallel")
        with ThreadPoolExecutor(max_workers=min(len(asset_fns), max(2, jobs))) as pool:
            for fut in as_completed([pool.submit(fn) for fn in asset_fns]):
                fut.result()

    plugin_jobs = max(1, jobs // max(1, len(components))) if len(components) > 1 else jobs
    tasks = []
    with ThreadPoolExecutor(max_workers=max(2, len(components) + 1)) as pool:
        if not args.skip_plugins:
            for comp in components:
                tasks.append(pool.submit(
                    build_single_plugin,
                    mat_root,
                    build_dir,
                    comp,
                    jobs=plugin_jobs,
                    prebuilt_dir=prebuilt_dir,
                    run_ctest=args.run_ctest,
                    check_links=not args.skip_link_check,
                ))
        if not args.plugins_only:
            tasks.append(pool.submit(_run_asset_tasks))
        for fut in as_completed(tasks):
            fut.result()

    version = DISTRO_MAP.resolve_version(mat_root)
    meta = {
        "package": DISTRO_MAP.PACKAGE_NAME,
        "version": version,
        "materialized_root": str(mat_root),
        "source_root": str(src_root),
        "plugins": components if not args.skip_plugins else [],
    }
    (build_dir / "build-meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    _info(f"Build artifacts ready in {build_dir} (v{version})")
    return 0


def _copy_clean_tree(
    src: Path,
    dst: Path,
    *,
    exclude_names: set[str] | None = None,
    dereference: bool = False,
) -> None:
    exclude = exclude_names or set()
    if dst.exists() or dst.is_symlink():
        if dst.is_symlink() or dst.is_file():
            dst.unlink()
        else:
            shutil.rmtree(dst)
    dst.mkdir(parents=True, exist_ok=True)
    for item in sorted(src.iterdir()):
        if item.name in exclude or item.name.startswith(".wm-"):
            continue
        target = dst / item.name
        if item.is_symlink() and not dereference:
            target.symlink_to(os.readlink(item))
        elif item.is_dir():
            _copy_clean_tree(item, target, exclude_names=exclude, dereference=dereference)
        else:
            shutil.copy2(item, target, follow_symlinks=dereference)
            mode = 0o755 if (target.stat().st_mode & stat.S_IXUSR) else 0o644
            target.chmod(mode)


def _stage_file(src: Path, dst: Path, mode: int = 0o644, *, dereference: bool = True) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists() or dst.is_symlink():
        dst.unlink()
    if src.is_symlink() and not dereference:
        dst.symlink_to(os.readlink(src))
        return
    shutil.copy2(src, dst, follow_symlinks=dereference)
    dst.chmod(mode)


def _deduplicate_static_assets(roots) -> int:
    """Link only identical staged, immutable icon/audio payloads, never source files."""
    by_size: dict[tuple[int, int], list[Path]] = {}
    for root in roots:
        if root.is_symlink() or not root.is_dir():
            continue
        root_resolved = root.resolve()
        for dirpath, _, filenames in os.walk(root):
            dp = Path(dirpath)
            if dp.is_symlink():
                continue
            for fn in sorted(filenames):
                if not fn.endswith((".svg", ".wav", ".ogg")):
                    continue
                path = dp / fn
                if path.is_symlink():
                    continue
                st = path.lstat()
                if not stat.S_ISREG(st.st_mode):
                    continue
                if not path.resolve().is_relative_to(root_resolved):
                    continue
                by_size.setdefault((stat.S_IMODE(st.st_mode), st.st_size), []).append(path)

    saved = 0
    pid = os.getpid()
    seq = 0
    for (_, size), paths in by_size.items():
        if len(paths) < 2:
            continue
        seen: dict[bytes, tuple[Path, tuple[int, int]]] = {}
        for path in paths:
            st = path.lstat()
            ino_key = (st.st_dev, st.st_ino)
            digest = hashlib.sha256(path.read_bytes()).digest()
            entry = seen.get(digest)
            if entry is None:
                seen[digest] = (path, ino_key)
                continue
            original, orig_ino = entry
            if orig_ino == ino_key:
                continue
            seq += 1
            tmp_link = path.parent / f".wm-link-{pid}-{seq}"
            try:
                os.link(original, tmp_link)
                os.replace(tmp_link, path)
                saved += size
            except OSError:
                tmp_link.unlink(missing_ok=True)
    return saved


def _target_under_destdir(destdir: Path, abs_or_rel: str) -> Path:
    clean = abs_or_rel.lstrip("/")
    return destdir / clean if clean else destdir


def cmd_stage(args: argparse.Namespace) -> int:
    src_root = Path(args.source_dir).resolve()
    build_dir = Path(args.build_dir).resolve()
    if not (build_dir / "build-meta.json").is_file():
        raise RuntimeError(f"Build directory {build_dir} is not initialized; run 'build' first")

    meta = json.loads((build_dir / "build-meta.json").read_text(encoding="utf-8"))
    mat_root = Path(meta["materialized_root"])
    if not mat_root.is_dir():
        mat_root = ensure_materialized_root(src_root, build_dir)
    version = meta["version"]
    native_root = src_root / "native-assets"

    mode = args.mode
    destdir = Path(args.destdir).resolve()
    destdir.mkdir(parents=True, exist_ok=True)

    if mode == "user":
        prefix_rel = ".local"
        share_root = destdir / ".local/share"
        bin_root = destdir / ".local/bin"
        config_root = destdir / ".config"
        qt_plug_str = args.qt_plugin_dir or ".local/lib/qt6/plugins"
        qt_plug_root = _target_under_destdir(destdir, qt_plug_str) if not os.path.isabs(qt_plug_str) else (
            destdir / os.path.relpath(qt_plug_str, str(destdir))
            if Path(qt_plug_str).is_relative_to(destdir)
            else _target_under_destdir(destdir, qt_plug_str)
        )
    else:
        prefix = args.prefix.rstrip("/") or "/usr"
        prefix_rel = prefix.lstrip("/")
        share_root = _target_under_destdir(destdir, f"{prefix}/share")
        bin_root = _target_under_destdir(destdir, f"{prefix}/bin")
        config_root = None
        qt_plug_abs = args.qt_plugin_dir or DISTRO_MAP.detect_qt_plugin_dir(prefix=prefix, mode="system")
        qt_plug_root = _target_under_destdir(destdir, qt_plug_abs)

    _info(f"Staging {DISTRO_MAP.PACKAGE_NAME} v{version} ({mode}) into {destdir}")

    # 1. Unified user lifecycle CLI
    cli_src = mat_root / "scripts/windows-11-kde-theme"
    if not cli_src.is_file():
        cli_src = src_root / "packaging/windows-11-kde-theme.sh"
    _stage_file(cli_src, bin_root / "windows-11-kde-theme", 0o755)

    # _copy_clean_tree replaces its destination; copy the lockscreen shell
    # before installing the native library inside that same package.
    _copy_clean_tree(mat_root / LOCKSCREEN_PACKAGE, share_root / LOCKSCREEN_PACKAGE)

    # 2. Native C++ Qt6/Plasma6/KWin6 plugins
    plugins_dir = build_dir / "plugins"
    if plugins_dir.is_dir() and not args.skip_plugins:
        for comp in meta.get("plugins", list(PLUGIN_SPECS)):
            spec = PLUGIN_SPECS[comp]
            built_so = plugins_dir / spec["so_name"]
            if not built_so.is_file():
                raise FileNotFoundError(f"Missing built plugin {built_so}")
            target_name = spec["so_name"]
            if comp == "roundedcorners" and args.hash_corners_so:
                h16 = hashlib.sha256(built_so.read_bytes()).hexdigest()[:16]
                target_name = f"kwin_effect_windowsmodern_corners_{h16}.so"
            plugin_root = share_root if spec.get("share_relative") else qt_plug_root
            _stage_file(built_so, plugin_root / spec["subdir"] / target_name, 0o755)

    # 3. Appearance packages (Dark + Light desktoptheme, Aurorae, colors, Kvantum, Look-and-Feel)
    appearance_dir = build_dir / "appearance"
    _copy_clean_tree(
        appearance_dir / "desktoptheme/Windows-modern-dark",
        share_root / "plasma/desktoptheme/Windows-modern-dark",
    )
    _copy_clean_tree(
        appearance_dir / "desktoptheme/Windows-modern-light",
        share_root / "plasma/desktoptheme/Windows-modern-light",
    )
    _copy_clean_tree(
        appearance_dir / "look-and-feel/org.kde.windowsmodern.dark",
        share_root / "plasma/look-and-feel/org.kde.windowsmodern.dark",
        exclude_names={"patches"},
    )
    _copy_clean_tree(
        appearance_dir / "aurorae/windows-modern-dark-aurorae",
        share_root / "aurorae/themes/windows-modern-dark-aurorae",
    )
    _copy_clean_tree(
        appearance_dir / "aurorae/windows-modern-light-aurorae",
        share_root / "aurorae/themes/windows-modern-light-aurorae",
    )
    for cs in ("WindowsModernDark.colors", "WindowsModernLight.colors"):
        _stage_file(appearance_dir / "color-schemes" / cs, share_root / "color-schemes" / cs, 0o644)

    kvantum_dst = (config_root / "Kvantum/Windows-modern") if config_root is not None else (share_root / "Kvantum/Windows-modern")
    _copy_clean_tree(appearance_dir / "Kvantum/Windows-modern", kvantum_dst)
    if mode == "user":
        _copy_clean_tree(appearance_dir / "Kvantum/Windows-modern", share_root / "Kvantum/Windows-modern")

    # 4. Pure QML Plasma applets, panel layout template, lockscreen shell, KWin scripts, TabBox
    for applet_id in QML_APPLETS:
        _copy_clean_tree(
            mat_root / "plasma/applets" / applet_id,
            share_root / "plasma/plasmoids" / applet_id,
            exclude_names=APPLET_EXCLUDE_NAMES,
        )
    _copy_clean_tree(
        mat_root / "plasma/layout-templates/org.kde.windowsmodern.panel",
        share_root / "plasma/layout-templates/org.kde.windowsmodern.panel",
    )
    for kscript_id in KWIN_SCRIPTS:
        _copy_clean_tree(
            mat_root / "plasma/kwinscripts" / kscript_id,
            share_root / "kwin/scripts" / kscript_id,
        )
    _copy_clean_tree(
        mat_root / "plasma/windowswitcher/org.kde.windowsmodern.alttab",
        share_root / "kwin/tabbox/org.kde.windowsmodern.alttab",
    )

    # 5. Localization (.mo) catalogs
    locale_src = build_dir / "locale"
    for mo in sorted(locale_src.rglob("*.mo")):
        rel = mo.relative_to(locale_src)
        _stage_file(mo, share_root / "locale" / rel, 0o644)

    # 6. Verified Windows 11 26H2 icons (dark + light with native default ink & AA viewBox), XCursor theme, wallpapers, sounds, fonts
    _run(
        [
            sys.executable,
            "-I",
            str(mat_root / "scripts/verify-bundled-assets.py"),
            "--stage-icon-themes",
            str(src_root / "icons/windows-modern"),
            str(src_root / "icons/windows-modern-light"),
            str(native_root / "core/icons"),
            str(native_root / "core/icons-light"),
            str(share_root / "icons/windows-modern"),
            str(share_root / "icons/windows-modern-light"),
        ],
        cwd=mat_root,
    )

    _copy_clean_tree(
        build_dir / "cursors/Windows-Modern-26H2",
        share_root / "icons/Windows-Modern-26H2",
    )

    for wp_name in ("Windows-modern", "Windows-modern-lock"):
        _copy_clean_tree(
            native_root / "core/wallpapers" / wp_name,
            share_root / "wallpapers" / wp_name,
        )

    for snd_name in ("windows-modern", "windows-modern-light"):
        _copy_clean_tree(
            native_root / "core/sounds" / snd_name,
            share_root / "sounds" / snd_name,
        )

    fonts_dst = share_root / "fonts/windows-modern-26h2"
    fonts_dst.mkdir(parents=True, exist_ok=True)
    for font_file in sorted((native_root / "core/fonts").glob("*.ttf")):
        _stage_file(font_file, fonts_dst / font_file.name, 0o644)

    # 7. Shared runtime support tree (<share>/windows-modern/*) with zero duplicate large assets
    wm_share = share_root / "windows-modern"
    wm_share.mkdir(parents=True, exist_ok=True)
    (wm_share / "VERSION").write_text(f"{version}\n", encoding="utf-8")

    _stage_file(
        mat_root / "color-schemes/WindowsModern.colors.in",
        wm_share / "color-schemes/WindowsModern.colors.in",
        0o644,
    )
    _copy_clean_tree(mat_root / "config", wm_share / "config", dereference=True)
    _copy_clean_tree(native_root / "shell-assets", wm_share / "shell-assets")

    # Populate <share>/windows-modern/native-assets using relative symlinks for wallpapers/sounds/fonts
    # so runtime QStandardPaths lookups and SHA-256 verifiers work with zero byte duplication.
    wm_native = wm_share / "native-assets"
    if wm_native.exists() or wm_native.is_symlink():
        shutil.rmtree(wm_native)
    wm_native.mkdir(parents=True, exist_ok=True)
    _stage_file(native_root / "core/manifest.json", wm_native / "manifest.json", 0o644)
    _copy_clean_tree(native_root / "core/icons", wm_native / "icons")
    _copy_clean_tree(native_root / "core/icons-light", wm_native / "icons-light")
    (wm_native / "wallpapers").symlink_to("../../wallpapers")
    (wm_native / "sounds").symlink_to("../../sounds")
    wm_native_fonts = wm_native / "fonts"
    wm_native_fonts.mkdir(parents=True, exist_ok=True)
    for font_file in sorted(fonts_dst.glob("*.ttf")):
        (wm_native_fonts / font_file.name).symlink_to(f"../../../fonts/windows-modern-26h2/{font_file.name}")

    for rel_script in RUNTIME_SCRIPTS:
        src_script = mat_root / "scripts" / rel_script
        if not src_script.exists():
            src_script = src_root / "packaging" / Path(rel_script).name
        has_shebang = src_script.is_file() and src_script.read_bytes()[:2] == b"#!"
        mode_bits = 0o755 if has_shebang else 0o644
        _stage_file(src_script, wm_share / "scripts" / rel_script, mode_bits, dereference=True)

    # 8. Licenses and documentation (system packages)
    if mode == "system":
        lic_dir = share_root / f"licenses/{DISTRO_MAP.PACKAGE_NAME}"
        doc_dir = share_root / f"doc/{DISTRO_MAP.PACKAGE_NAME}"
        for lic_name in ("LICENSE", "ATTRIBUTION.md"):
            if (src_root / lic_name).is_file():
                _stage_file(src_root / lic_name, lic_dir / lic_name, 0o644)
        if (src_root / "README.md").is_file():
            _stage_file(src_root / "README.md", doc_dir / "README.md", 0o644)

    # 9. Verify zero KDE official path collisions & validate staged native-assets integrity
    for forbidden in FORBIDDEN_KDE_PATHS:
        bad_path = share_root.parent / forbidden
        if bad_path.exists() or bad_path.is_symlink():
            raise RuntimeError(f"Forbidden official KDE package path staged: {bad_path}")

    _run(
        [
            sys.executable,
            "-I",
            str(wm_share / "scripts/check-native-icon-import.py"),
            "--check-light",
            str(wm_native),
            str(wm_share / "scripts/native-assets-map.json"),
        ]
    )

    if mode == "system":
        saved = _deduplicate_static_assets((
            share_root / "icons/windows-modern",
            share_root / "icons/windows-modern-light",
            wm_native / "icons", wm_native / "icons-light",
            share_root / "sounds/windows-modern", share_root / "sounds/windows-modern-light",
        ))
        _info(f"Shared {saved} bytes of identical staged icon/audio data")

    staged_files = sorted(
        p.relative_to(destdir).as_posix()
        for p in destdir.rglob("*")
        if (p.is_file() or p.is_symlink()) and p.name != "MANIFEST.json"
    )
    manifest_payload = {
        "package": DISTRO_MAP.PACKAGE_NAME,
        "version": version,
        "mode": mode,
        "prefix": prefix_rel,
        "qt_plugin_dir": qt_plug_root.relative_to(destdir).as_posix(),
        "file_count": len(staged_files),
    }
    (wm_share / "MANIFEST.json").write_text(json.dumps(manifest_payload, indent=2) + "\n", encoding="utf-8")
    _info(f"Staged {len(staged_files)} files cleanly into {destdir}")
    return 0


def cmd_build_plugin(args: argparse.Namespace) -> int:
    src_root = Path(args.source_dir).resolve()
    build_dir = Path(args.build_dir).resolve()
    build_dir.mkdir(parents=True, exist_ok=True)
    mat_root = ensure_materialized_root(src_root, build_dir)
    prebuilt_dir = Path(args.prebuilt_dir).resolve() if args.prebuilt_dir else None
    so_path = build_single_plugin(
        mat_root,
        build_dir,
        args.component,
        jobs=args.jobs or (os.cpu_count() or 2),
        prebuilt_dir=prebuilt_dir,
        run_ctest=args.run_ctest,
        check_links=not args.skip_link_check,
    )
    if args.output:
        out = Path(args.output).resolve()
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(so_path, out)
        out.chmod(0o755)
        print(out)
    else:
        print(so_path)
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    root = Path(args.root).resolve()
    if args.prefix == "/":
        share = root / "share"
        bin_dir = root / "bin"
        qt_plug_abs = args.qt_plugin_dir or DISTRO_MAP.detect_qt_plugin_dir(prefix="/usr", mode="system")
    else:
        prefix = args.prefix.rstrip("/") or "/usr"
        share = _target_under_destdir(root, f"{prefix}/share")
        bin_dir = _target_under_destdir(root, f"{prefix}/bin")
        qt_plug_abs = args.qt_plugin_dir or DISTRO_MAP.detect_qt_plugin_dir(prefix=prefix, mode="system")
    qt_plug = _target_under_destdir(root, qt_plug_abs)

    errors: list[str] = []

    def req_file(p: Path, label: str) -> None:
        if not p.is_file() or p.stat().st_size == 0:
            errors.append(f"Missing or empty {label}: {p}")

    def req_dir(p: Path, label: str) -> None:
        if not p.is_dir():
            errors.append(f"Missing directory {label}: {p}")

    req_file(bin_dir / "windows-11-kde-theme", "CLI binary")
    req_file(share / "windows-modern/VERSION", "version marker")

    if not args.skip_plugins:
        for comp, spec in PLUGIN_SPECS.items():
            plugin_root = share if spec.get("share_relative") else qt_plug
            so_dir = plugin_root / spec["subdir"]
            so_file = so_dir / spec["so_name"]
            if comp == "roundedcorners" and not so_file.is_file() and so_dir.is_dir():
                hashed = sorted(so_dir.glob("kwin_effect_windowsmodern_corners_*.so"))
                if len(hashed) == 1:
                    so_file = hashed[0]
            req_file(so_file, f"C++ plugin {comp}")
            if args.check_links and so_file.is_file():
                try:
                    verify_plugin_links(so_file)
                except RuntimeError as exc:
                    errors.append(str(exc))

    for flavor in ("dark", "light"):
        req_file(share / f"plasma/desktoptheme/Windows-modern-{flavor}/metadata.desktop", f"desktoptheme {flavor}")
        req_file(share / f"plasma/desktoptheme/Windows-modern-{flavor}/metadata.json", f"desktoptheme {flavor} metadata.json")
        req_file(share / f"plasma/desktoptheme/Windows-modern-{flavor}/plasmarc", f"desktoptheme {flavor} plasmarc")
        req_file(share / f"aurorae/themes/windows-modern-{flavor}-aurorae/decoration.svg", f"aurorae {flavor}")

    for cs in ("WindowsModernDark.colors", "WindowsModernLight.colors"):
        req_file(share / "color-schemes" / cs, f"color scheme {cs}")
    for kv in ("Windows-modern.kvconfig", "Windows-modernDark.kvconfig", "Windows-modern.svg", "Windows-modernDark.svg"):
        req_file(share / "Kvantum/Windows-modern" / kv, f"Kvantum {kv}")

    req_file(share / "plasma/look-and-feel/org.kde.windowsmodern.dark/metadata.json", "Global Theme metadata")
    req_file(share / "plasma/look-and-feel/org.kde.windowsmodern.dark/contents/scripts/switch-mode.sh", "Look-and-Feel switch-mode.sh")
    req_file(share / "plasma/layout-templates/org.kde.windowsmodern.panel/metadata.json", "Panel layout template")
    req_file(share / "plasma/shells/org.kde.windowsmodern.lockscreen/contents/lockscreen/LockScreenUi.qml", "Lockscreen shell")

    for applet_id in QML_APPLETS:
        req_file(share / "plasma/plasmoids" / applet_id / "metadata.json", f"QML applet {applet_id}")
    for compiled_id in ("org.kde.windowsmodern.icontasks", "org.kde.windowsmodern.systemtray"):
        if (share / "plasma/plasmoids" / compiled_id).exists():
            errors.append(f"Compiled applet {compiled_id} must not exist as KPackage directory in {share / 'plasma/plasmoids'}")

    for kscript_id in KWIN_SCRIPTS:
        req_file(share / "kwin/scripts" / kscript_id / "metadata.json", f"KWin script {kscript_id}")
    req_file(share / "kwin/tabbox/org.kde.windowsmodern.alttab/metadata.json", "Alt+Tab switcher")

    req_file(share / "icons/windows-modern/index.theme", "Dark icon theme")
    req_file(share / "icons/windows-modern-light/index.theme", "Light icon theme")
    req_file(share / "icons/Windows-Modern-26H2/index.theme", "26H2 cursor theme")

    cursor_dir = share / "icons/Windows-Modern-26H2/cursors"
    if cursor_dir.is_dir():
        symlinks = [p for p in cursor_dir.iterdir() if p.is_symlink()]
        if len(symlinks) < 90:
            errors.append(f"Expected >= 90 XCursor symlinks in {cursor_dir}, found {len(symlinks)}")
        broken = [p.name for p in symlinks if not (p.parent / os.readlink(p)).is_file()]
        if broken:
            errors.append(f"Broken XCursor symlinks in {cursor_dir}: {broken[:5]}")
    else:
        errors.append(f"Missing XCursor directory: {cursor_dir}")

    for wp_name in ("Windows-modern", "Windows-modern-lock"):
        req_file(share / "wallpapers" / wp_name / "metadata.json", f"Wallpaper {wp_name}")
    for snd_name in ("windows-modern", "windows-modern-light"):
        req_file(share / "sounds" / snd_name / "index.theme", f"Sound theme {snd_name}")
    for font_name in ("segoeui.ttf", "SegUIVar.ttf", "CascadiaMono.ttf", "consola.ttf"):
        req_file(share / "fonts/windows-modern-26h2" / font_name, f"Font {font_name}")

    req_file(share / "windows-modern/shell-assets/account/default.png", "Shell asset account/default.png")
    for lang in ("zh_CN", "zh_TW", "ja", "ko", "de", "fr", "es", "ru", "pt_BR", "it"):
        req_file(
            share / f"locale/{lang}/LC_MESSAGES/plasma_applet_org.kde.windowsmodern.startmenu.mo",
            f"Locale catalog {lang}",
        )

    if root != Path("/"):
        for forbidden in FORBIDDEN_KDE_PATHS:
            bad = share.parent / forbidden
            if bad.exists() or bad.is_symlink():
                errors.append(f"Staged root contains official KDE path: {bad}")

    if errors:
        for err in errors:
            print(f"VERIFY ERROR: {err}", file=sys.stderr)
        return 1

    print(
        f"Verified {DISTRO_MAP.PACKAGE_NAME} installation in {root} "
        f"(plugins={qt_plug}, dark+light assets, cursors, fonts, sounds, locales OK)"
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_build = sub.add_parser("build", help="Compile C++ plugins, appearance packages, translations, and verify assets")
    p_build.add_argument("--source-dir", default=str(REPO_ROOT))
    p_build.add_argument("--build-dir", required=True)
    p_build.add_argument("--jobs", type=int, default=0)
    p_build.add_argument("--prebuilt-dir", default="")
    p_build.add_argument("--components", default=",".join(PLUGIN_SPECS))
    p_build.add_argument("--skip-plugins", action="store_true")
    p_build.add_argument("--plugins-only", action="store_true")
    p_build.add_argument("--run-ctest", action="store_true")
    p_build.add_argument("--skip-link-check", action="store_true")

    p_stage = sub.add_parser("stage", help="Stage built artifacts into DESTDIR or user home")
    p_stage.add_argument("--source-dir", default=str(REPO_ROOT))
    p_stage.add_argument("--build-dir", required=True)
    p_stage.add_argument("--destdir", required=True)
    p_stage.add_argument("--prefix", default="/usr")
    p_stage.add_argument("--qt-plugin-dir", default="")
    p_stage.add_argument("--mode", choices=("system", "user"), default="system")
    p_stage.add_argument("--skip-plugins", action="store_true")
    p_stage.add_argument("--hash-corners-so", action="store_true")

    p_single = sub.add_parser("build-plugin", help="Compile or stage a single C++ plugin")
    p_single.add_argument("component", choices=tuple(PLUGIN_SPECS))
    p_single.add_argument("--source-dir", default=str(REPO_ROOT))
    p_single.add_argument("--build-dir", required=True)
    p_single.add_argument("--output", default="")
    p_single.add_argument("--jobs", type=int, default=0)
    p_single.add_argument("--prebuilt-dir", default="")
    p_single.add_argument("--run-ctest", action="store_true")
    p_single.add_argument("--skip-link-check", action="store_true")

    p_verify = sub.add_parser("verify", help="Verify a staged DESTDIR or live root")
    p_verify.add_argument("--root", default="/")
    p_verify.add_argument("--prefix", default="/usr")
    p_verify.add_argument("--qt-plugin-dir", default="")
    p_verify.add_argument("--skip-plugins", action="store_true")
    p_verify.add_argument("--check-links", action="store_true")

    args = parser.parse_args(argv)
    if args.cmd == "build":
        return cmd_build(args)
    if args.cmd == "stage":
        return cmd_stage(args)
    if args.cmd == "build-plugin":
        return cmd_build_plugin(args)
    if args.cmd == "verify":
        return cmd_verify(args)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
