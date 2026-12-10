#!/usr/bin/env python3
"""Recover legacy application layouts and isolate System Settings native icons."""
import argparse
import json
import os
from pathlib import Path
import subprocess

DATA = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
BACKUP = DATA / "windows-modern/backup/app-appearance.json"
SYSTEM_SETTINGS_ICONS = ("systemsettingsrc", "Icons", "Theme", "breeze")
MISSING = "__windows_modern_missing_7b6801__"
# Distro skeletons (e.g. Fedora KDE ~/.config/konsolerc) pre-set [UiSettings]
# ColorScheme=BreezeDark, which forces QGuiApplication::palette() to #FCFCFC
# white WindowText so KIconEngine renders white-on-white SVG icons inside
# Kvantum's Light-mode menus while Leaving terminal profiles untouched.
PER_APP_UI_COLOR_SCHEMES = tuple(
    (rc, "UiSettings", "ColorScheme", MISSING)
    for rc in ("konsolerc", "dolphinrc", "katerc", "kwriterc", "gwenviewrc", "arkrc", "okularrc")
)

LEGACY_FILES = (
    "kxmlgui5/dolphin/dolphinui.rc",
    "kxmlgui5/konsole/konsoleui.rc",
    "kxmlgui5/konsole/sessionui.rc",
    "konsole/WindowsModern.profile",
    "konsole/WindowsModern-tabs.css",
)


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
    """Restore any legacy Dolphin/Konsole overrides and preserve native System Settings icons."""
    restore()
    state = {"keys": {}, "files": {}}
    changed = False
    file, group, key, _ = SYSTEM_SETTINGS_ICONS
    scheme = read("kdeglobals", "General", "ColorScheme")
    breeze_dark_exists = any(
        (Path(d) / "icons/breeze-dark/index.theme").is_file()
        for d in [str(DATA), *os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")]
        if d
    )
    value = "breeze" if scheme == "WindowsModernLight" or not breeze_dark_exists else "breeze-dark"
    # KIconTheme reads an application-local Icons/Theme before the global
    # theme. Keep the shell and other KDE applications on their own paths,
    # and never inject custom KXMLGUI files into Konsole or Dolphin.
    if (CONFIG / file).is_symlink():
        print("Keeping managed System Settings configuration:", file)
    else:
        old = read(file, group, key)
        if old != value:
            state["keys"]["/".join((file, group, key))] = {"original": old, "applied": value}
            write(file, group, key, value)
            changed = True

    for rc_file, rc_group, rc_key, rc_target in PER_APP_UI_COLOR_SCHEMES:
        rc_path = CONFIG / rc_file
        if not rc_path.is_file() or rc_path.is_symlink():
            continue
        old = read(rc_file, rc_group, rc_key)
        if old != MISSING and not old.startswith("WindowsModern"):
            state["keys"]["/".join((rc_file, rc_group, rc_key))] = {
                "original": old,
                "applied": rc_target,
            }
            write(rc_file, rc_group, rc_key, rc_target)
            changed = True

    if changed:
        save(state)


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

    for file, group, key, _ in [*settings(), SYSTEM_SETTINGS_ICONS, *PER_APP_UI_COLOR_SCHEMES]:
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
    for relative in LEGACY_FILES:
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
    if parser.parse_args().action in ("apply", "apply-menu"):
        apply()
    else:
        restore()
