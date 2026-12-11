#!/usr/bin/env python3
"""Recover legacy layouts, isolate native Settings icons and style GTK caption controls."""
import argparse
import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile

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

# GTK client-side headerbars do not use KWin/Aurorae. Add an owned,
# reversible CSS section; never replace the user's GTK theme or application.
GTK_CAPTION_BEGIN = b"\n/* Windows Modern caption controls: begin */\n"
GTK_CAPTION_END = b"/* Windows Modern caption controls: end */\n"
CAPTION_ROLES = ("minimize", "maximize", "restore", "close")


def gtk_caption_assets():
    roots = [DATA]
    if os.environ.get("WM_RUNTIME_SHARE"):
        roots.append(Path(os.environ["WM_RUNTIME_SHARE"]))
    roots.extend(Path(d) for d in os.environ.get(
        "XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":") if d)
    for root in roots:
        for icons in (root / "windows-modern/native-assets/icons/actions",
                      root / "icons/windows-modern/actions"):
            assets = {role: icons / f"window-{role}-symbolic.svg" for role in CAPTION_ROLES}
            if all(path.is_file() for path in assets.values()):
                return assets
    return None


def gtk_caption_css(version, assets):
    node = "button.titlebutton" if version == 3 else "windowcontrols button"
    def selectors(role, state="", maximized=False, child=""):
        prefix = ".maximized " if maximized else ""
        return ", ".join(f"{prefix}{bar} {node}.{role}{state}{child}"
                         for bar in ("headerbar", ".titlebar"))
    roles = ("minimize", "maximize", "close")
    def group(state="", child=""):
        return ", ".join(selectors(role, state, child=child) for role in roles)
    rules = [
        group() + """ {
  min-width: 46px;
  min-height: 30px;
  margin: 0;
  padding: 0;
  border: 0;
  border-radius: 0;
  box-shadow: none;
  text-shadow: none;
  background-color: transparent;
  background-position: center;
  background-repeat: no-repeat;
  background-size: 10px 10px;
  color: inherit;
}
""",
        group(child=" image") + " { opacity: 0; }\n",
        group(":hover") + " { background-color: alpha(currentColor, 0.10); }\n",
        group(":active") + " { background-color: alpha(currentColor, 0.06); }\n",
        group(":disabled") + " { opacity: 0.4; }\n",
    ]
    for role in roles:
        uri = assets[role].absolute().as_uri()
        rules.append(selectors(role) + f' {{ background-image: -gtk-recolor(url("{uri}")); }}\n')
    uri = assets["restore"].absolute().as_uri()
    rules.append(selectors("maximize", maximized=True)
                 + f' {{ background-image: -gtk-recolor(url("{uri}")); }}\n')
    rules.append(selectors("close", ":hover")
                 + " { background-color: #C42B1C; color: #FFFFFF; }\n")
    rules.append(selectors("close", ":active")
                 + " { background-color: shade(#C42B1C, 0.85); color: #FFFFFF; }\n")
    return "".join(rules).encode("utf-8")


def update_gtk_caption_block(version, css=None):
    path = CONFIG / f"gtk-{version}.0/gtk.css"
    if os.geteuid() == 0 or path.is_symlink() or path.parent.is_symlink():
        return
    if path.exists() and (not path.is_file() or path.stat().st_uid != os.getuid()):
        print("Keeping externally managed GTK stylesheet:", path)
        return
    if not path.parent.resolve().is_relative_to(CONFIG.resolve()):
        return
    old = path.read_bytes() if path.is_file() else b""
    start = old.find(GTK_CAPTION_BEGIN)
    end = old.find(GTK_CAPTION_END)
    if start >= 0 or end >= 0:
        if (start < 0 or end < start or old.count(GTK_CAPTION_BEGIN) != 1
                or old.count(GTK_CAPTION_END) != 1):
            print("Keeping GTK stylesheet with ambiguous theme markers:", path)
            return
        base = old[:start] + old[end + len(GTK_CAPTION_END):]
    else:
        base = old
    new = base if css is None else base + GTK_CAPTION_BEGIN + css + GTK_CAPTION_END
    if new == old:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o644
    fd, name = tempfile.mkstemp(prefix=".wm-caption-", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as out:
            os.fchmod(out.fileno(), mode)
            out.write(new)
        current = path.read_bytes() if path.is_file() else b""
        if path.is_symlink() or current != old:
            print("Keeping GTK stylesheet changed during update:", path)
            return
        os.replace(name, path)
    finally:
        Path(name).unlink(missing_ok=True)


def update_gtk_captions(enabled):
    assets = gtk_caption_assets() if enabled else None
    if enabled and assets is None:
        print("GTK caption assets unavailable; leaving native controls unchanged.")
    for version in (3, 4):
        update_gtk_caption_block(version, gtk_caption_css(version, assets) if assets else None)


def apply():
    """Restore legacy layouts and apply only the owned appearance controls."""
    restore(gtk_captions=False)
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
    update_gtk_captions(scheme in ("WindowsModernDark", "WindowsModernLight"))


def restore(*, gtk_captions=True):
    if gtk_captions:
        update_gtk_captions(False)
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
