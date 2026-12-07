#!/usr/bin/env python3
"""Recover legacy layouts and add the verified native Konsole menu icon."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET

_SELF_DIR = Path(__file__).resolve().parent
ROOT = _SELF_DIR.parents[1] if (_SELF_DIR.parents[1] / "core/source-map.json").is_file() else _SELF_DIR.parent
DATA = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
BACKUP = DATA / "windows-modern/backup/app-appearance.json"
SYSTEM_SETTINGS_ICONS = ("systemsettingsrc", "Icons", "Theme", "breeze")
OLD_DOLPHIN_BLOBS = {
    "5dfeecc37067f7c8a7bcbc0aa229f7b0e36728c2",
    "91f0611fac219f896ab231ec7b6e3864edbf94af",
}
STOCK_DOLPHIN_TOOLBAR_ACTIONS = {
    "go_back", "go_forward", "go_up", "go_home", "redisplay", "stop", "icons",
    "compact", "details", "view_mode", "view_settings", "url_navigators",
    "split_view", "split_stash", "toggle_search", "toggle_filter",
    "edit_cut", "edit_copy", "edit_paste", "new_tab", "hamburger_menu",
}
MISSING = "__windows_modern_missing_7b6801__"

def blob(content):
    return hashlib.sha1(b"blob " + str(len(content)).encode() + b"\0" + content).hexdigest()


def is_stock_kxmlgui(relative, content):
    """Detect unmodified upstream KXMLGUI files auto-saved by KDE."""
    if relative == "kxmlgui5/dolphin/dolphinui.rc" and blob(content) in OLD_DOLPHIN_BLOBS:
        return True
    expected = {
        "kxmlgui5/dolphin/dolphinui.rc": ("dolphin", 50, {"mainToolBar", "searchToolBar"}),
        "kxmlgui5/konsole/konsoleui.rc": ("konsole", 25, {"mainToolBar"}),
        "kxmlgui5/konsole/sessionui.rc": ("session", 40, {"sessionToolbar"}),
    }.get(relative)
    if expected is None:
        return False
    gui_name, max_version, allowed_bars = expected
    try:
        root = ET.fromstring(content)
    except ET.ParseError:
        return False
    version = root.get("version", "")
    if root.tag != "gui" or root.get("name") != gui_name or not version.isdigit():
        return False
    if int(version) > max_version or root.find("MenuBar") is None:
        return False
    bars = root.findall("ToolBar")
    if {bar.get("name") for bar in bars} - allowed_bars:
        return False
    if gui_name == "dolphin":
        for bar in bars:
            if bar.get("name") == "mainToolBar":
                actions = {a.get("name") for a in bar.findall("Action") if a.get("name")}
                if not actions or (actions - STOCK_DOLPHIN_TOOLBAR_ACTIONS):
                    return False
    return True

FILES = {
    "kxmlgui5/dolphin/dolphinui.rc": "config/kxmlgui5/dolphin/dolphinui.rc",
    "kxmlgui5/konsole/konsoleui.rc": "config/kxmlgui5/konsole/konsoleui.rc",
    "kxmlgui5/konsole/sessionui.rc": "config/kxmlgui5/konsole/sessionui.rc",
    "konsole/WindowsModern.profile": "config/konsole/WindowsModern.profile",
    "konsole/WindowsModern-tabs.css": "config/konsole/WindowsModern-tabs.css",
}


def source_file(relative):
    """Use the editable configuration without requiring generated mirrors."""
    manifest = ROOT / "core/source-map.json"
    if not manifest.is_file():
        return ROOT / relative
    trees = json.loads(manifest.read_text(encoding="utf-8"))["trees"]
    for source, destination in trees.items():
        prefix = destination + "/"
        if relative.startswith(prefix):
            return ROOT / source / relative[len(prefix):]
    raise ValueError("Unmapped application appearance input: " + relative)


def settings():
    return [
        ("dolphinrc", "General", "AlwaysShowTabBar", "true"),
        ("dolphinrc", "General", "EditableUrl", "false"),
        ("dolphinrc", "General", "ShowCloseButtonOnTabs", "true"),
        ("dolphinrc", "General", "ShowZoomSlider", "false"),
        ("dolphinrc", "General", "ShowStatusBar", "FullWidth"),
        ("dolphinrc", "General", "TabStyle", "AutoSize"),
        ("dolphinrc", "General", "OpenNewTabAfterLastTab", "true"),
        ("dolphinrc", "MainWindow", "MenuBar", "Disabled"),
        ("dolphinrc", "MainWindow", "ToolBarsMovable", "Disabled"),
        ("dolphinrc", "MainWindow", "State", MISSING),
        (str(STATE / "dolphinstaterc"), "MainWindow", "State", MISSING),
        ("konsolerc", "Desktop Entry", "DefaultProfile", "WindowsModern.profile"),
        ("konsolerc", "KonsoleWindow", "ShowWindowTitleOnTitleBar", "false"),
        ("konsolerc", "MainWindow", "MenuBar", "Disabled"),
        ("konsolerc", "MainWindow", "ToolBarsMovable", "Disabled"),
        ("konsolerc", "MainWindow", "State", MISSING),
        # KF6 stores QMainWindow state separately, including toolbar visibility.
        (str(STATE / "konsolestaterc"), "MainWindow", "State", MISSING),
        ("konsolerc", "Main Toolbar", "Hidden", "true"),
        ("konsolerc", "Toolbar mainToolBar", "Hidden", "true"),
        ("konsolerc", "TabBar", "ExpandTabWidth", "false"),
        ("konsolerc", "TabBar", "TabBarVisibility", "AlwaysShowTabBar"),
        ("konsolerc", "TabBar", "TabBarPosition", "Top"),
        ("konsolerc", "TabBar", "NewTabButton", "true"),
        ("konsolerc", "TabBar", "SearchTabsButton", "HideSearchTabsButton"),
        ("konsolerc", "TabBar", "CloseTabButton", "OnEachTab"),
        ("konsolerc", "TabBar", "TabBarUseUserStyleSheet", "true"),
        ("konsolerc", "TabBar", "TabBarUserStyleSheetFile",
         (DATA / "konsole/WindowsModern-tabs.css").absolute().as_uri()),
    ]

def read(file, group, key):
    return subprocess.check_output(["kreadconfig6", "--file", file, "--group", group,
                                    "--key", key, "--default", MISSING], text=True).rstrip("\n")

def write(file, group, key, value):
    args = ["kwriteconfig6", "--file", file, "--group", group, "--key", key]
    subprocess.run(args + (["--delete"] if value == MISSING else [value]), check=True)

def save(state):
    BACKUP.parent.mkdir(parents=True, exist_ok=True)
    temporary = BACKUP.with_suffix(".tmp")
    temporary.write_text(json.dumps(state, indent=2), encoding="utf-8")
    temporary.replace(BACKUP)

def apply():
    state = json.loads(BACKUP.read_text()) if BACKUP.is_file() else {"keys": {}, "files": {}}
    layout_changed = set()
    for relative, source in FILES.items():
        path = DATA / relative
        if path.is_symlink() or not path.parent.resolve().is_relative_to(DATA.resolve()):
            print("Keeping managed app file:", path)
            continue
        old = path.read_bytes() if path.is_file() else None
        new = source_file(source).read_bytes()
        record = state["files"].get(relative)
        if record is None:
            if old is not None and old != new and not is_stock_kxmlgui(relative, old):
                print("Keeping custom app file:", path)
                continue
            record = {"original": old.hex() if old is not None else None, "applied": new.hex()}
            state["files"][relative] = record
        elif old is not None and old.hex() != record["applied"]:
            print("Keeping modified app file:", path)
            continue
        record["applied"] = new.hex()
        save(state)
        if old != new:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(new)
            if relative.startswith("kxmlgui5/"):
                layout_changed.add(relative.split("/")[1])

    def installed_by_theme(relative):
        path = DATA / relative
        return (relative in state["files"] and path.is_file() and not path.is_symlink()
                and path.read_bytes() == source_file(FILES[relative]).read_bytes())

    for file, group, key, value in settings():
        if file in ("dolphinrc", str(STATE / "dolphinstaterc")):
            relative = "kxmlgui5/dolphin/dolphinui.rc"
            if not installed_by_theme(relative):
                continue
        if file == "konsolerc" or file == str(STATE / "konsolestaterc"):
            required = ("konsole/WindowsModern.profile", "konsole/WindowsModern-tabs.css",
                        "kxmlgui5/konsole/konsoleui.rc", "kxmlgui5/konsole/sessionui.rc")
            if not all(installed_by_theme(relative) for relative in required):
                continue
        if (CONFIG / file).is_symlink():
            print("Keeping managed app config:", file)
            continue
        name = "/".join((file, group, key))
        old = read(file, group, key)
        record = state["keys"].get(name)
        if value == MISSING and old == MISSING and record is None:
            continue
        if record is None:
            record = {"original": old, "applied": value}
            state["keys"][name] = record
        elif old != record["applied"]:
            # QMainWindow writes a fresh State after every application run.
            # Reset it once when our own XML layout revision changes, not
            # on every reinstall, and keep the pre-theme rollback value.
            name_of_app = "dolphin" if "dolphin" in Path(file).name else "konsole"
            if not (key == "State" and value == MISSING and name_of_app in layout_changed):
                continue
        record["applied"] = value
        save(state)
        write(file, group, key, value)

def konsole_menu_version_supported():
    executable = shutil.which("konsole")
    if not executable:
        return False
    try:
        result = subprocess.run([executable, "--version"], capture_output=True, text=True,
                                env={**os.environ, "LC_ALL": "C"}, timeout=10, check=False)
    except (OSError, subprocess.TimeoutExpired) as exc:
        print("Keeping native Konsole menus: cannot determine version:", exc)
        return False
    version = result.stdout.strip()
    supported = result.returncode == 0 and re.fullmatch(
        r"konsole\s+26\.0?8\.[0-3]", version, re.IGNORECASE) is not None
    if not supported:
        print("Keeping native Konsole menus: unverified version:", version or result.stderr.strip())
    return supported


def apply_native_menu_icons():
    """Restore legacy layouts, preserve native Settings icons and fix the stock menu icon."""
    restore()
    state = {"keys": {}, "files": {}}
    file, group, key, value = SYSTEM_SETTINGS_ICONS
    # KIconTheme reads an application-local Icons/Theme before the global
    # theme. Keep the shell and other KDE applications on their own paths.
    if (CONFIG / file).is_symlink():
        print("Keeping managed System Settings configuration:", file)
    else:
        old = read(file, group, key)
        if old != value:
            state["keys"]["/".join((file, group, key))] = {"original": old, "applied": value}
            save(state)
            write(file, group, key, value)
    if not konsole_menu_version_supported():
        return
    # These stock documents are identical in the verified upstream releases
    # 26.08.0 through 26.08.3. Keep their original KXMLGUI version so a
    # newer upstream document can supersede this user-local icon fix.
    for name in ("konsoleui.rc", "sessionui.rc"):
        relative = "kxmlgui5/konsole/" + name
        path = DATA / relative
        if path.is_symlink() or not path.parent.resolve().is_relative_to(DATA.resolve()):
            print("Keeping managed Konsole menu:", path)
            continue
        stock_path = source_file("config/kxmlgui5/konsole/stock-26.08-" + name)
        if not stock_path.is_file():
            print("Keeping native Konsole menu: stock reference unavailable:", name)
            continue
        stock = stock_path.read_bytes()
        old = path.read_bytes() if path.is_file() else None
        original = stock if old is None else old
        try:
            stock_root = ET.fromstring(stock)
            current_root = ET.fromstring(original)
        except ET.ParseError:
            print("Keeping unrecognized Konsole XML:", path)
            continue
        version = current_root.get("version", "")
        if (current_root.tag != stock_root.tag or current_root.get("name") != stock_root.get("name")
                or not version.isdecimal() or int(version) < int(stock_root.get("version"))):
            print("Keeping incompatible or superseded Konsole XML:", path)
            continue

        # Match the native split actions, including KDE-saved XML with
        # a newer local revision, different whitespace or attribute order.
        menus = current_root.findall(".//Menu[@name='view-split']")
        if len(menus) != 1 or not {"split-view-left-right", "split-view-top-bottom"} <= {
                action.get("name") for action in menus[0].findall("Action")}:
            print("Keeping unrecognized Split View menu:", path)
            continue
        menu = menus[0]
        existing_icon = menu.get("icon")
        if existing_icon and existing_icon != "view-split-left-right":
            print("Split View already has an icon:", path, existing_icon)
            continue
        tags = [match for match in re.finditer(rb'<Menu(?=\s|>)[^>]*>', original)
                if re.search(rb"""\sname\s*=\s*(["'])view-split\1""", match.group())]
        if len(tags) != 1:
            print("Keeping ambiguous Split View menu:", path)
            continue
        tag = tags[0]
        old_tag = tag.group()
        if "icon" in menu.attrib:
            new_tag, count = re.subn(rb"""\sicon\s*=\s*(["'])(?:view-split-left-right)?\1""",
                                     b' icon="view-split-auto"', old_tag)
            if count != 1:
                print("Keeping unrecognized icon attribute:", path)
                continue
        else:
            new_tag = old_tag[:-1] + b' icon="view-split-auto">'
        new = original[:tag.start()] + new_tag + original[tag.end():]
        # Verify that the edit changes only the intended XML attribute.
        menu.set("icon", "view-split-auto")
        try:
            new_root = ET.fromstring(new)
        except ET.ParseError:
            print("Keeping invalid Split View XML:", path)
            continue
        if ET.tostring(new_root) != ET.tostring(current_root):
            print("Keeping unexpected Split View XML:", path)
            continue
        state["files"][relative] = {"original": old.hex() if old is not None else None,
                                    "applied": new.hex()}
        save(state)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(new)
        print("Added native Split View menu icon:", path)


def restore():
    if not BACKUP.is_file():
        return
    state = json.loads(BACKUP.read_text())

    def owns_legacy_layout(relative):
        record = state["files"].get(relative)
        path = DATA / relative
        return bool(record and path.is_file() and not path.is_symlink()
                    and path.parent.resolve().is_relative_to(DATA.resolve())
                    and path.read_bytes().hex() == record["applied"])

    for file, group, key, _ in [*settings(), SYSTEM_SETTINGS_ICONS]:
        record = state["keys"].get("/".join((file, group, key)))
        if not record or (CONFIG / file).is_symlink():
            continue
        current = read(file, group, key)
        # Qt regenerates State from the old themed toolbars. Force its
        # rollback only if the relevant legacy XML is still theme-owned.
        # If a user has subsequently changed the layout, preserve that state.
        app = "dolphin" if "dolphin" in Path(file).name else "konsole"
        layout_files = ("kxmlgui5/dolphin/dolphinui.rc",) if app == "dolphin" else (
            "kxmlgui5/konsole/konsoleui.rc", "kxmlgui5/konsole/sessionui.rc")
        generated_layout_state = (key == "State" and record["applied"] == MISSING
                                  and all(owns_legacy_layout(relative) for relative in layout_files))
        if current == record["applied"] or generated_layout_state:
            write(file, group, key, record["original"])
    for relative in FILES:
        record = state["files"].get(relative)
        path = DATA / relative
        if (record and not path.is_symlink() and path.is_file()
                and path.parent.resolve().is_relative_to(DATA.resolve())
                and path.read_bytes().hex() == record["applied"]):
            if record["original"] is None:
                path.unlink()
            else:
                path.write_bytes(bytes.fromhex(record["original"]))
    BACKUP.unlink()

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("apply", "apply-menu", "restore"))
    action = parser.parse_args().action
    if action == "apply":
        apply()
    elif action == "apply-menu":
        apply_native_menu_icons()
    else:
        restore()
