# SPDX-License-Identifier: GPL-3.0-or-later
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("app_appearance", ROOT / "scripts/app-appearance.py")
app = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(app)

class AppAppearanceTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        app.DATA = Path(self.temp.name) / "share"
        app.CONFIG = Path(self.temp.name) / "config"
        app.STATE = Path(self.temp.name) / "state"
        app.BACKUP = app.DATA / "windows-modern/backup/app-appearance.json"
        version = patch.object(app, "konsole_menu_version_supported", return_value=False)
        self.version = version.start()
        self.addCleanup(version.stop)
        self.values = {("konsolerc", "Desktop Entry", "DefaultProfile"): "My.profile"}
        app.read = lambda *args: self.values.get(args, app.MISSING)
        def write(file, group, key, value):
            if value == app.MISSING:
                self.values.pop((file, group, key), None)
            else:
                self.values[file, group, key] = value
        app.write = write

    def test_native_activation_does_not_write_application_config(self):
        original = dict(self.values)
        path = app.DATA / "kxmlgui5/konsole/konsoleui.rc"
        path.parent.mkdir(parents=True)
        path.write_text("<gui name='custom'/>")
        app.restore()
        app.apply_native_menu_icons()
        self.assertEqual(self.values, original)
        self.assertEqual(path.read_text(), "<gui name='custom'/>")
        self.assertFalse(app.BACKUP.exists())

    def test_restore_regenerated_legacy_toolbar_state(self):
        legacy_xml = b"<gui name='konsole'><MenuBar/></gui>"
        files = {}
        keys = {}
        for relative in ("kxmlgui5/konsole/konsoleui.rc", "kxmlgui5/konsole/sessionui.rc",
                         "kxmlgui5/dolphin/dolphinui.rc"):
            p = app.DATA / relative
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(legacy_xml)
            files[relative] = {"original": None, "applied": legacy_xml.hex()}
        for file in ("konsolerc", "dolphinrc",
                     str(app.STATE / "konsolestaterc"), str(app.STATE / "dolphinstaterc")):
            keys["/".join((file, "MainWindow", "State"))] = {
                "original": "native-toolbar-state", "applied": app.MISSING
            }
            self.values[file, "MainWindow", "State"] = "qt-regenerated-themed-toolbar-state"
        app.save({"keys": keys, "files": files})
        app.restore()
        for file in ("konsolerc", "dolphinrc",
                     str(app.STATE / "konsolestaterc"), str(app.STATE / "dolphinstaterc")):
            self.assertEqual(self.values[file, "MainWindow", "State"], "native-toolbar-state")
        self.assertFalse(app.BACKUP.exists())

    def test_restore_keeps_state_for_user_modified_native_layout(self):
        key = (str(app.STATE / "konsolestaterc"), "MainWindow", "State")
        path = app.DATA / "kxmlgui5/konsole/konsoleui.rc"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("<gui name='user-custom-layout'/>")
        self.values[key] = "user-custom-toolbar-state"
        app.save({
            "keys": {"/".join(key): {"original": "pre-theme-toolbar-state", "applied": app.MISSING}},
            "files": {"kxmlgui5/konsole/konsoleui.rc": {"original": None, "applied": b"<gui/>".hex()}},
        })
        app.restore()
        self.assertEqual(path.read_text(), "<gui name='user-custom-layout'/>")
        self.assertEqual(self.values[key], "user-custom-toolbar-state")

    def test_restore_legacy_menu_override_without_installing_another(self):
        relative = "kxmlgui5/konsole/konsoleui.rc"
        path = app.DATA / relative
        path.parent.mkdir(parents=True)
        applied = b"<gui name='konsole'><MenuBar/></gui>"
        path.write_bytes(applied)
        app.save({"keys": {}, "files": {
            relative: {"original": None, "applied": applied.hex()}
        }})
        app.apply_native_menu_icons()
        self.assertFalse(path.exists())
        self.assertFalse(app.BACKUP.exists())

    def test_unsupported_konsole_does_not_create_menu_overrides(self):
        app.apply_native_menu_icons()
        for name in ("konsoleui.rc", "sessionui.rc"):
            self.assertFalse((app.DATA / "kxmlgui5/konsole" / name).exists())
        self.assertFalse(app.BACKUP.exists())

    def test_verified_konsole_only_adds_split_icon_and_restores(self):
        self.version.return_value = True
        original = dict(self.values)
        session = app.DATA / "kxmlgui5/konsole/sessionui.rc"
        stock = app.source_file("config/kxmlgui5/konsole/stock-26.08-sessionui.rc").read_bytes()
        session.parent.mkdir(parents=True)
        custom = stock.replace(b"<text>Split View</text>", b"<text>Split View</text><!-- user -->", 1)
        session.write_bytes(custom)
        expected = custom.replace(b'<Menu name="view-split">',
                                  b'<Menu name="view-split" icon="view-split-auto">', 1)
        app.apply_native_menu_icons()
        self.assertEqual(session.read_bytes(), expected)
        app.apply_native_menu_icons()
        self.assertEqual(session.read_bytes(), expected)
        self.assertEqual(self.values, original)
        app.restore()
        self.assertEqual(session.read_bytes(), custom)
        self.assertFalse((session.parent / "konsoleui.rc").exists())
        self.assertFalse(app.BACKUP.exists())

    def test_verified_konsole_patches_newer_custom_xml_and_preserves_layout(self):
        self.version.return_value = True
        session = app.DATA / "kxmlgui5/konsole/sessionui.rc"
        stock = app.source_file("config/kxmlgui5/konsole/stock-26.08-sessionui.rc").read_bytes()
        session.parent.mkdir(parents=True)
        custom = stock.replace(b'version="36"', b'version="37"').replace(
            b'<Menu name="view-split">', b"<Menu  name='view-split' >")
        session.write_bytes(custom)
        expected = custom.replace(b"<Menu  name='view-split' >",
                                  b"<Menu  name='view-split'  icon=\"view-split-auto\">")
        app.apply_native_menu_icons()
        self.assertEqual(session.read_bytes(), expected)
        app.restore()
        self.assertEqual(session.read_bytes(), custom)

    def test_verified_konsole_preserves_explicit_custom_split_icon(self):
        self.version.return_value = True
        session = app.DATA / "kxmlgui5/konsole/sessionui.rc"
        stock = app.source_file("config/kxmlgui5/konsole/stock-26.08-sessionui.rc").read_bytes()
        session.parent.mkdir(parents=True)
        legacy = stock.replace(b'<Menu name="view-split">',
                               b'<Menu name="view-split" icon="view-split-left-right">')
        session.write_bytes(legacy)
        app.apply_native_menu_icons()
        self.assertEqual(session.read_bytes(),
                         stock.replace(b'<Menu name="view-split">',
                                       b'<Menu name="view-split" icon="view-split-auto">'))
        app.restore()
        custom = stock.replace(b'<Menu name="view-split">',
                               b'<Menu icon="my-custom-icon" name="view-split">')
        session.write_bytes(custom)
        app.apply_native_menu_icons()
        self.assertEqual(session.read_bytes(), custom)
        app.restore()
        self.assertEqual(session.read_bytes(), custom)

    def test_activation_preserves_modified_menu_override(self):
        relative = "kxmlgui5/konsole/sessionui.rc"
        path = app.DATA / relative
        path.parent.mkdir(parents=True)
        applied = b"<gui name='konsole'><MenuBar/></gui>"
        original = b"<gui name='custom'/>"
        path.write_bytes(original)
        app.save({"keys": {}, "files": {
            relative: {"original": None, "applied": applied.hex()}
        }})
        app.apply_native_menu_icons()
        self.assertEqual(path.read_bytes(), original)
        self.assertFalse(app.BACKUP.exists())

    def test_terminal_and_discover_icon_aliases(self):
        icons = ROOT / "native-assets/core/icons/apps"
        terminal = (icons / "konsole.svg").read_bytes()
        ET.fromstring(terminal)
        for alias in ("org.kde.konsole", "utilities-terminal", "terminal", "yakuake", "org.kde.yakuake"):
            self.assertEqual(terminal, (icons / (alias + ".svg")).read_bytes())
        discover = (icons / "discover.svg").read_bytes()
        ET.fromstring(discover)
        for alias in ("org.kde.discover", "plasmadiscover", "software-store", "system-software-install"):
            self.assertEqual(discover, (icons / (alias + ".svg")).read_bytes())
