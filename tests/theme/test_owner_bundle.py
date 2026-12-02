# SPDX-License-Identifier: GPL-3.0-or-later
from pathlib import Path
from zipfile import ZipFile
import hashlib
import json
import runpy
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
checker = runpy.run_path(str(ROOT / "scripts/verify-owner-bundle.py"))
verify = checker["verify"]
verify_native_assets_bundle = checker["verify_native_assets_bundle"]
SHA = "a" * 40


class OwnerBundleTests(unittest.TestCase):
    def test_incomplete_bundle_fails_regardless_of_size(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "owner.zip"
            with ZipFile(path, "w") as z:
                z.writestr("theme/INTEGRATION-BUILD", SHA)
            with self.assertRaisesRegex(ValueError, "Missing/empty bundle payload"):
                verify(SHA, path)

    def test_large_size_alone_cannot_pass(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "owner.zip"
            with ZipFile(path, "w") as z:
                z.writestr("theme/INTEGRATION-BUILD", SHA)
                z.writestr("theme/filler", "not a resource")
            with self.assertRaisesRegex(ValueError, "Missing/empty bundle payload"):
                verify(SHA, path)

    def test_unsafe_paths_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "owner.zip"
            with ZipFile(path, "w") as z:
                z.writestr("theme/../escape", "x")
            with self.assertRaisesRegex(ValueError, "Invalid archive paths"):
                verify(SHA, path)

    def test_native_assets_bundle_checks_hashes_and_rejects_unused_files(self):
        payload = b"sample asset bytes"
        digest = hashlib.sha256(payload).hexdigest()
        mapping = {
            "icons": {"e700": "actions/example"},
            "icons_light": {"png:store": "apps/discover"},
        }
        core_files = {
            "icons/actions/example.svg": {"sha256": digest},
            "icons-light/apps/discover.svg": {"sha256": digest},
            "fonts/segoeui.ttf": {"sha256": digest},
            "fonts/SegUIVar.ttf": {"sha256": digest},
            "fonts/consola.ttf": {"sha256": digest},
            "fonts/CascadiaMono.ttf": {"sha256": digest},
            "sounds/windows-modern/index.theme": {"sha256": digest},
            "sounds/windows-modern-light/index.theme": {"sha256": digest},
            "wallpapers/Windows-modern/metadata.json": {"sha256": digest},
            "wallpapers/Windows-modern-lock/metadata.json": {"sha256": digest},
        }
        cursor_files = {
            "Windows-Modern-26H2/index.theme": {"sha256": digest},
            "Windows-Modern-26H2/cursors/left_ptr": {"sha256": digest},
            "Windows-Modern-26H2/cursors/xterm": {"sha256": digest},
            "Windows-Modern-26H2/cursors/watch": {"sha256": digest},
            "Windows-Modern-26H2/cursors/context-menu": {"sha256": digest},
        }
        shell_files = {
            "account/default.png": {"sha256": digest},
        }
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "assets.zip"
            for case in ("complete", "wrong bytes", "missing icon", "extra file"):
                with self.subTest(case=case):
                    with ZipFile(path, "w") as z:
                        cur_core = dict(core_files)
                        if case == "missing icon":
                            cur_core.pop("icons-light/apps/discover.svg")
                        z.writestr("pkg/native-assets/core/manifest.json",
                                   json.dumps({"outputs": cur_core}))
                        for rel in cur_core:
                            z.writestr("pkg/native-assets/core/" + rel,
                                       b"tampered" if (case == "wrong bytes" and rel == "fonts/segoeui.ttf") else payload)
                        if case == "extra file":
                            z.writestr("pkg/native-assets/core/unused.svg", payload)
                        z.writestr("pkg/native-assets/cursors/manifest.json",
                                   json.dumps({"format": "windows-modern-cursor-assets-v1", "outputs": cursor_files}))
                        for rel in cursor_files:
                            z.writestr("pkg/native-assets/cursors/" + rel, payload)
                        z.writestr("pkg/native-assets/shell-assets/manifest.json",
                                   json.dumps({"format": "windows-modern-shell-assets-v1", "outputs": shell_files}))
                        for rel in shell_files:
                            z.writestr("pkg/native-assets/shell-assets/" + rel, payload)
                    with ZipFile(path) as z:
                        if case == "complete":
                            self.assertEqual(verify_native_assets_bundle(z, "pkg/", mapping),
                                             len(core_files) + len(cursor_files) + len(shell_files))
                        else:
                            with self.assertRaisesRegex(ValueError, "hash mismatch|Missing mapped|Unused native"):
                                verify_native_assets_bundle(z, "pkg/", mapping)

    def test_development_payload_rejected(self):
        for name in ("26H2/Windows/explorer.exe", "tests/run-qml-tests.sh",
                     "plasma/applets/demo/tests/test.cpp",
                     "docs/WINDOWS11_FIDELITY.md", "scripts/ci-build.sh", "View-1.png",
                     ".gitmodules", "debian/rules", "distro/arch/PKGBUILD",
                     "plasma/applets/org.kde.windowsmodern.systemtray/verify.sh",
                     "plasma/applets/org.kde.windowsmodern.icontasks/verify.sh"):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temp:
                path = Path(temp) / "owner.zip"
                with ZipFile(path, "w") as z:
                    z.writestr("theme/INTEGRATION-BUILD", SHA)
                    z.writestr("theme/" + name, "development only")
                with self.assertRaisesRegex(ValueError, "Development payload"):
                    verify(SHA, path)
