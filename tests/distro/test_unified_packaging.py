# SPDX-License-Identifier: GPL-3.0-or-later
"""Hermetic unit and lifecycle integration tests for unified multi-distro packaging."""
from __future__ import annotations

import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]


def _load_module(name: str, rel_path: str):
    path = ROOT / rel_path
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


distro_map = _load_module("test_distro_map", "packaging/distro-map.py")
tarball_tool = _load_module("test_tarball_tool", "packaging/build-source-tarball.py")
stage_tool = _load_module("test_stage_tool", "packaging/stage-install.py")
materializer = _load_module("test_materializer", "scripts/materialize-modules.py")


class MaterializedSourceTests(unittest.TestCase):
    def test_archive_nested_in_checkout_uses_no_parent_index(self):
        with tempfile.TemporaryDirectory() as tmp:
            outer = Path(tmp)
            (outer / ".git").mkdir()
            root = outer / ".rpm-build/BUILD/source"
            for name in materializer.SOURCE_ROOTS:
                (root / name).mkdir(parents=True)
            source = "modules/metadata.json"
            output = "plasma/applets/example/metadata.json"
            guide = "plasma/applets/example/BUILD.md"
            (root / source).write_text("{}", encoding="utf-8")
            (root / guide).parent.mkdir(parents=True)
            (root / guide).write_text("Build instructions", encoding="utf-8")
            (root / "core/source-map.json").write_text(json.dumps({
                "schema_version": 4,
                "trees": {},
                "files": {source: [output]},
                "rendered": {},
                "generated_roots": [output],
                "linked_files": [],
            }), encoding="utf-8")

            with patch.object(materializer, "ROOT", root), patch.object(
                    materializer.subprocess, "check_output", return_value=b"") as git:
                expected, generated, linked = materializer.source_plan(root)
                git.assert_not_called()
                self.assertEqual(set(expected), {root / output})
                self.assertEqual(generated, {root / output})
                self.assertFalse(linked)

                # A genuine linked worktree still checks tracked siblings.
                (root / ".git").write_text("gitdir: /example/worktree", encoding="utf-8")
                git.return_value = os.fsencode(guide) + b"\0"
                materializer.source_plan(root)
                git.assert_called_once()
                (root / guide).with_name("obsolete.qml").write_text("Item {}", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "Unmapped native output: .*obsolete.qml"):
                    materializer.source_plan(root)


class NativeAssetDeduplicationTests(unittest.TestCase):
    def test_archive_keeps_alias_paths_and_deterministic_bytes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            paths = ["native-assets/core/icons/actions/a.svg",
                     "native-assets/core/icons/actions/b.svg",
                     "native-assets/core/sounds/t/stereo/a.wav"]
            for name in paths:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"identical")
            with patch.object(tarball_tool, "tracked_source_paths", return_value=paths):
                first, second = io.BytesIO(), io.BytesIO()
                self.assertEqual(tarball_tool.write_deterministic_tarball(root, "1.0", first),
                                 tarball_tool.write_deterministic_tarball(root, "1.0", second))
            self.assertEqual(first.getvalue(), second.getvalue())
            with tarfile.open(fileobj=io.BytesIO(first.getvalue()), mode="r:") as archive:
                members = archive.getmembers()
                self.assertTrue(members[0].isfile())
                self.assertTrue(members[1].islnk())
                self.assertTrue(members[2].islnk())
                for member in members:
                    self.assertEqual(archive.extractfile(member).read(), b"identical")

    def test_staged_aliases_share_only_identical_data(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            a, b, c = (root / name for name in ("a.svg", "b.svg", "c.svg"))
            a.write_bytes(b"identical")
            b.write_bytes(b"identical")
            c.write_bytes(b"different")
            self.assertEqual(stage_tool._deduplicate_static_assets((root,)), len(b"identical"))
            self.assertTrue(a.samefile(b))
            self.assertFalse(a.samefile(c))
            self.assertEqual(b.read_bytes(), b"identical")
            self.assertEqual(c.read_bytes(), b"different")
            self.assertFalse(b.is_symlink())


def _write_fake_kde_tools(bin_dir: Path) -> None:
    """Provide minimal kreadconfig6/kwriteconfig6 shims when testing outside a KDE PATH."""
    shim = """#!/usr/bin/env python3
import configparser, os, pathlib, sys

args = sys.argv[1:]
mode = "write" if "kwriteconfig6" in pathlib.Path(sys.argv[0]).name else "read"
file_arg = "kdeglobals"
groups = []
key = ""
default = ""
delete = False
val = ""
i = 0
while i < len(args):
    a = args[i]
    if a == "--file":
        file_arg = args[i + 1]; i += 2
    elif a == "--group":
        groups.append(args[i + 1]); i += 2
    elif a == "--key":
        key = args[i + 1]; i += 2
    elif a == "--default":
        default = args[i + 1]; i += 2
    elif a == "--type":
        i += 2
    elif a == "--notify":
        i += 1
    elif a == "--delete":
        delete = True; i += 1
    else:
        val = a; i += 1

cfg_home = pathlib.Path(os.environ.get("XDG_CONFIG_HOME", pathlib.Path.home() / ".config"))
target = pathlib.Path(file_arg) if os.path.isabs(file_arg) else (cfg_home / file_arg)
section = "][".join(groups) if groups else "General"
header = f"[{section}]"

lines = target.read_text(encoding="utf-8").splitlines() if target.is_file() else []
if mode == "read":
    in_sec = False
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            in_sec = (s == header)
        elif in_sec and "=" in line:
            k, v = line.split("=", 1)
            if k.strip() == key:
                print(v.strip())
                raise SystemExit(0)
    print(default)
    raise SystemExit(0)

target.parent.mkdir(parents=True, exist_ok=True)
out = []
in_sec = False
found_sec = False
written = False
for line in lines:
    s = line.strip()
    if s.startswith("[") and s.endswith("]"):
        if in_sec and not written and not delete:
            out.append(f"{key}={val}")
            written = True
        in_sec = (s == header)
        if in_sec:
            found_sec = True
        out.append(line)
    elif in_sec and "=" in line and line.split("=", 1)[0].strip() == key:
        if not delete and not written:
            out.append(f"{key}={val}")
            written = True
    else:
        out.append(line)
if not found_sec and not delete:
    if out and out[-1] != "":
        out.append("")
    out.append(header)
    out.append(f"{key}={val}")
elif in_sec and not written and not delete:
    out.append(f"{key}={val}")
target.write_text("\\n".join(out) + "\\n", encoding="utf-8")
"""
    for name in ("kreadconfig6", "kwriteconfig6"):
        p = bin_dir / name
        p.write_text(shim, encoding="utf-8")
        p.chmod(0o755)


class PluginAbiGuardTests(unittest.TestCase):
    def test_verify_plugin_links_rejects_qt_private_abi_tags(self):
        fake_so = Path("/tmp/org.kde.windowsmodern.systemtray.so")

        def _make_runner(version_out: str):
            def _runner(cmd, **kwargs):
                exe = Path(cmd[0]).name
                if exe == "ldd":
                    return subprocess.CompletedProcess(cmd, 0, stdout="\tlibQt6Qml.so.6 => /lib64/libQt6Qml.so.6\n", stderr="")
                return subprocess.CompletedProcess(cmd, 0, stdout=version_out, stderr="")
            return _runner

        def _which(name: str):
            return f"/usr/bin/{name}" if name in ("ldd", "readelf") else None

        with patch.object(stage_tool.shutil, "which", side_effect=_which):
            with patch.object(
                stage_tool.subprocess,
                "run",
                side_effect=_make_runner("  0x0190:   Name: Qt_6  Flags: none  Version: 4\n  0x01b0:   Name: Qt_6.12  Flags: none  Version: 17\n"),
            ):
                stage_tool.verify_plugin_links(fake_so)

            with patch.object(
                stage_tool.subprocess,
                "run",
                side_effect=_make_runner("  0x0190:   Name: Qt_6.11_PRIVATE_API  Flags: none  Version: 17\n"),
            ):
                with self.assertRaisesRegex(RuntimeError, r"Forbidden private Qt ABI dependency.*Qt_6\.11_PRIVATE_API"):
                    stage_tool.verify_plugin_links(fake_so)


class DistroMapTests(unittest.TestCase):
    def test_detects_all_target_distro_families(self):
        cases = (
            ("ID=nixos\nVERSION_ID=\"26.11\"\n", "nixos"),
            ("ID=arch\n", "arch"),
            ("ID=fedora\nVERSION_ID=45\n", "fedora"),
            ("ID=\"opensuse-tumbleweed\"\nID_LIKE=\"opensuse suse\"\n", "opensuse"),
            ("ID=debian\nVERSION_CODENAME=forky\n", "debian"),
            ("ID=ubuntu\nID_LIKE=debian\nVERSION_ID=\"26.04\"\n", "ubuntu"),
            ("ID=neon\nID_LIKE=\"ubuntu debian\"\nVERSION_ID=\"24.04\"\n", "neon"),
        )
        with tempfile.TemporaryDirectory() as tmp:
            os_rel = Path(tmp) / "os-release"
            for content, expected in cases:
                with self.subTest(expected=expected):
                    os_rel.write_text(content, encoding="utf-8")
                    detected = distro_map.detect_distro(os_rel)
                    self.assertEqual(detected["family"], expected)

    def test_canonical_package_name_and_version(self):
        self.assertEqual(distro_map.PACKAGE_NAME, "windows-11-kde-theme")
        ver = distro_map.resolve_version(ROOT)
        self.assertRegex(ver, r"^\d+\.\d+\.\d+$")
        for fam in ("fedora", "opensuse", "arch", "debian", "ubuntu", "neon"):
            self.assertTrue(distro_map.DISTRO_PACKAGES[fam]["runtime"])
            self.assertTrue(distro_map.DISTRO_PACKAGES[fam]["build"])

    def test_distro_source_tarball_metadata_in_sync(self):
        subprocess.run(
            [sys.executable, "-I", str(ROOT / "packaging/build-source-tarball.py"), "--check"],
            check=True,
        )


class StagingAndLifecycleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._tmp = tempfile.TemporaryDirectory(prefix="wm-unified-test-")
        base = Path(cls._tmp.name)
        cls.build_dir = base / "build"
        cls.destdir = base / "destdir"
        cls.fake_plugins = base / "fake-plugins"
        cls.fake_plugins.mkdir(parents=True)
        for so in (
            "org.kde.windowsmodern.icontasks.so",
            "org.kde.windowsmodern.systemtray.so",
            "org.kde.windowsmodern.contextmenu.so",
            "kwin_effect_windowsmodern_corners.so",
            "libwindowsmodernlockescape.so",
        ):
            (cls.fake_plugins / so).write_bytes(b"\x7fELF-mock-plugin-payload")

        subprocess.run(
            [
                sys.executable,
                "-I",
                str(ROOT / "packaging/stage-install.py"),
                "build",
                "--source-dir",
                str(ROOT),
                "--build-dir",
                str(cls.build_dir),
                "--prebuilt-dir",
                str(cls.fake_plugins),
                "--skip-link-check",
            ],
            check=True,
        )
        subprocess.run(
            [
                sys.executable,
                "-I",
                str(ROOT / "packaging/stage-install.py"),
                "stage",
                "--source-dir",
                str(ROOT),
                "--build-dir",
                str(cls.build_dir),
                "--destdir",
                str(cls.destdir),
                "--prefix",
                "/usr",
                "--qt-plugin-dir",
                "/usr/lib64/qt6/plugins",
            ],
            check=True,
        )

    @classmethod
    def tearDownClass(cls):
        cls._tmp.cleanup()

    def test_staged_destdir_passes_strict_verification_without_kde_conflicts(self):
        subprocess.run(
            [
                sys.executable,
                "-I",
                str(ROOT / "packaging/stage-install.py"),
                "verify",
                "--root",
                str(self.destdir),
                "--prefix",
                "/usr",
                "--qt-plugin-dir",
                "/usr/lib64/qt6/plugins",
            ],
            check=True,
        )
        # Zero official KDE files touched
        self.assertFalse((self.destdir / "usr/share/plasma/plasmoids/org.kde.plasma.icontasks").exists())
        self.assertFalse((self.destdir / "usr/share/plasma/shells/org.kde.plasma.desktop").exists())
        # Zero duplicate font/wallpaper/sound bytes in windows-modern/native-assets
        na = self.destdir / "usr/share/windows-modern/native-assets"
        self.assertTrue((na / "wallpapers").is_symlink())
        self.assertTrue((na / "sounds").is_symlink())
        self.assertTrue((na / "fonts/segoeui.ttf").is_symlink())

    def test_user_lifecycle_backup_upgrade_migration_deactivate_and_post_uninstall_recovery(self):
        cli = self.destdir / "usr/bin/windows-11-kde-theme"
        share = self.destdir / "usr/share"

        with tempfile.TemporaryDirectory(prefix="wm-home-") as home_str:
            home = Path(home_str)
            bin_dir = home / "mock-bin"
            bin_dir.mkdir()
            _write_fake_kde_tools(bin_dir)

            # Create mock stock Plasma desktop shell for lockscreen overlay staging
            stock_shell = home / "mock-sys-shell/org.kde.plasma.desktop"
            (stock_shell / "contents/lockscreen").mkdir(parents=True)
            (stock_shell / "contents/logout").mkdir(parents=True)
            (stock_shell / "contents/views").mkdir(parents=True)
            (stock_shell / "metadata.json").write_text('{"KPlugin":{"Id":"org.kde.plasma.desktop"}}\n', encoding="utf-8")
            (stock_shell / "contents/logout/Logout.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (stock_shell / "contents/lockscreen/config.xml").write_text("<kcfg/>\n", encoding="utf-8")

            # Seed pre-existing user KDE desktop configuration + legacy script artifacts
            cfg = home / ".config"
            data = home / ".local/share"
            cfg.mkdir(parents=True)
            (cfg / "kdeglobals").write_text(
                "[General]\nColorScheme=CustomOriginalScheme\n\n[Icons]\nTheme=breeze-dark\n",
                encoding="utf-8",
            )
            (cfg / "kcminputrc").write_text("[Mouse]\ncursorTheme=Adwaita\n", encoding="utf-8")

            # Independently installed assets are not owned by this theme.
            for relative in ("icons/Bibata-Modern-Ice", "icons/Win10OS-cursors", "fonts/selawik"):
                independent = data / relative
                independent.mkdir(parents=True)
                (independent / "keep").write_text("user-owned", encoding="utf-8")
            (cfg / "kvantum.kvconfig").write_text("user-owned", encoding="utf-8")

            # Seed legacy install.sh shadow artifacts that must be migrated away
            legacy_so = home / ".local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so"
            legacy_so.parent.mkdir(parents=True)
            legacy_so.write_text("stale", encoding="utf-8")
            legacy_applet = data / "plasma/plasmoids/org.kde.windowsmodern.startmenu"
            legacy_applet.mkdir(parents=True)
            (legacy_applet / "metadata.json").write_text("{}", encoding="utf-8")

            runtime_dir = home / "run"
            runtime_dir.mkdir(mode=0o700)
            env = {
                **os.environ,
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(cfg),
                "XDG_DATA_HOME": str(data),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_RUNTIME_DIR": str(runtime_dir),
                "XDG_DATA_DIRS": f"{share}:/usr/share",
                "WM_RUNTIME_SHARE": str(share),
                "WM_SYSTEM_SHELL": str(stock_shell),
                "PATH": f"{bin_dir}:{os.environ.get('PATH', '')}",
            }
            env.pop("DISPLAY", None)
            env.pop("WAYLAND_DISPLAY", None)
            env.pop("DBUS_SESSION_BUS_ADDRESS", None)

            # 1. Initial apply --dark: backs up original config and migrates legacy ~/.local artifacts
            subprocess.run(["bash", str(cli), "apply", "--dark"], env=env, check=True)
            self.assertFalse(legacy_so.exists(), "Legacy stock-ID .so must be removed on migration")
            self.assertFalse(legacy_applet.exists(), "Legacy user plasmoid shadow must be removed")
            for relative in ("icons/Bibata-Modern-Ice", "icons/Win10OS-cursors", "fonts/selawik"):
                self.assertEqual((data / relative / "keep").read_text(), "user-owned")
            self.assertEqual((cfg / "kvantum.kvconfig").read_text(), "user-owned")
            self.assertTrue((data / "plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreenUi.qml").is_file())

            status_1 = json.loads(
                subprocess.check_output(["bash", str(cli), "status", "--json"], env=env, text=True)
            )
            self.assertTrue(status_1["active"])
            self.assertEqual(status_1["mode"], "dark")
            orig_backup = status_1["original_backup_id"]
            self.assertTrue(orig_backup)

            # 2. Switch to light mode & toggle transparency
            subprocess.run(["bash", str(cli), "mode", "light"], env=env, check=True)
            self.assertIn("ColorScheme=WindowsModernLight", (cfg / "kdeglobals").read_text(encoding="utf-8"))
            self.assertIn("Theme=windows-modern-light", (cfg / "kdeglobals").read_text(encoding="utf-8"))

            subprocess.run(["bash", str(cli), "transparency", "off"], env=env, check=True)
            self.assertTrue((data / "windows-modern/transparency-off").is_file())
            subprocess.run(["bash", str(cli), "transparency", "on"], env=env, check=True)
            self.assertFalse((data / "windows-modern/transparency-off").exists())

            # 3. Incremental upgrade preserves the original backup, light mode
            # and an explicitly selected sound theme.
            subprocess.run(["kwriteconfig6", "--file", "kdeglobals", "--group", "Sounds",
                            "--key", "Theme", "user-selected"], env=env, check=True)
            subprocess.run(["bash", str(cli), "upgrade"], env=env, check=True)
            self.assertEqual(subprocess.check_output(
                ["kreadconfig6", "--file", "kdeglobals", "--group", "Sounds", "--key", "Theme"],
                env=env, text=True).strip(), "user-selected")
            status_2 = json.loads(
                subprocess.check_output(["bash", str(cli), "status", "--json"], env=env, text=True)
            )
            self.assertEqual(status_2["original_backup_id"], orig_backup)
            self.assertEqual(status_2["mode"], "light")

            # 4. Deactivate switches cleanly to Breeze and migrates appletsrc back to stock IDs
            subprocess.run(["bash", str(cli), "deactivate"], env=env, check=True)
            self.assertIn("LookAndFeelPackage=org.kde.breeze.desktop", (cfg / "kdeglobals").read_text(encoding="utf-8"))
            self.assertFalse((data / "plasma/shells/org.kde.plasma.desktop").exists())
            applets_text = (cfg / "plasma-org.kde.plasma.desktop-appletsrc").read_text(encoding="utf-8")
            self.assertIn("plugin=org.kde.plasma.icontasks", applets_text)
            self.assertNotIn("plugin=org.kde.windowsmodern.icontasks", applets_text)

            # 5. Re-apply and simulate native package removal BEFORE running restore-desktop.sh
            subprocess.run(["bash", str(cli), "apply", "--dark"], env=env, check=True)
            recovery_script = data / "windows-modern/recovery/restore-desktop.sh"
            self.assertTrue(recovery_script.is_file())

            env_after_pkg_remove = dict(env)
            env_after_pkg_remove.pop("WM_RUNTIME_SHARE", None)
            env_after_pkg_remove["XDG_DATA_DIRS"] = "/nonexistent/share"
            subprocess.run(["bash", str(recovery_script)], env=env_after_pkg_remove, check=True)

            restored_globals = (cfg / "kdeglobals").read_text(encoding="utf-8")
            self.assertIn("ColorScheme=CustomOriginalScheme", restored_globals)
            self.assertIn("Theme=breeze-dark", restored_globals)
            self.assertNotIn("WindowsModern", restored_globals)
            self.assertIn("cursorTheme=Adwaita", (cfg / "kcminputrc").read_text(encoding="utf-8"))

    def test_user_mode_staging_and_lifecycle_without_self_copy(self) -> None:
        with tempfile.TemporaryDirectory(prefix="wm-usermode-test-") as tmp:
            user_home = Path(tmp) / "home"
            user_home.mkdir(parents=True)
            cfg = user_home / ".config"
            data = user_home / ".local/share"
            cfg.mkdir(parents=True)
            (cfg / "kdeglobals").write_text("[General]\nColorScheme=UserOriginalScheme\n", encoding="utf-8")

            subprocess.run(
                [
                    sys.executable,
                    "-I",
                    str(ROOT / "packaging/stage-install.py"),
                    "stage",
                    "--source-dir",
                    str(ROOT),
                    "--build-dir",
                    str(self.build_dir),
                    "--destdir",
                    str(user_home),
                    "--mode",
                    "user",
                    "--hash-corners-so",
                ],
                check=True,
            )

            cli = user_home / ".local/bin/windows-11-kde-theme"
            self.assertTrue(cli.is_file())
            bin_dir = Path(tmp) / "mock-bin"
            bin_dir.mkdir()
            _write_fake_kde_tools(bin_dir)
            stock_shell = Path(tmp) / "stock-shell/org.kde.plasma.desktop"
            (stock_shell / "contents/lockscreen").mkdir(parents=True)
            (stock_shell / "contents/logout").mkdir(parents=True)
            (stock_shell / "metadata.json").write_text('{"KPlugin":{"Id":"org.kde.plasma.desktop"}}\n', encoding="utf-8")
            (stock_shell / "contents/lockscreen/qmldir").write_text("module lock\n", encoding="utf-8")

            runtime_dir = user_home / "run"
            runtime_dir.mkdir(mode=0o700)
            env = {
                **os.environ,
                "HOME": str(user_home),
                "XDG_CONFIG_HOME": str(cfg),
                "XDG_DATA_HOME": str(data),
                "XDG_CACHE_HOME": str(user_home / ".cache"),
                "XDG_STATE_HOME": str(user_home / ".local/state"),
                "XDG_RUNTIME_DIR": str(runtime_dir),
                "WM_SYSTEM_SHELL": str(stock_shell),
                "PATH": f"{bin_dir}:{os.environ.get('PATH', '')}",
            }
            env.pop("DISPLAY", None)
            env.pop("WAYLAND_DISPLAY", None)
            env.pop("DBUS_SESSION_BUS_ADDRESS", None)

            orig_bg = (data / "plasma/desktoptheme/Windows-modern-dark/dialogs/background.svg").read_bytes()
            solid_bg = (data / "plasma/desktoptheme/Windows-modern-dark/solid/dialogs/background.svg").read_bytes()

            subprocess.run(["bash", str(cli), "apply", "--dark"], env=env, check=True)
            self.assertIn("ColorScheme=WindowsModernDark", (cfg / "kdeglobals").read_text(encoding="utf-8"))

            subprocess.run(["bash", str(cli), "transparency", "off"], env=env, check=True)
            self.assertEqual(
                (data / "plasma/desktoptheme/Windows-modern-dark/dialogs/background.svg").read_bytes(),
                solid_bg,
            )

            subprocess.run(["bash", str(cli), "transparency", "on"], env=env, check=True)
            self.assertEqual(
                (data / "plasma/desktoptheme/Windows-modern-dark/dialogs/background.svg").read_bytes(),
                orig_bg,
            )


if __name__ == "__main__":
    unittest.main()
