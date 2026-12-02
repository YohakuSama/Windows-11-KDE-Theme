# Build Instructions: Windows Modern Icon Tasks

## Prerequisites

This applet requires C++ compilation (forked from `org.kde.plasma.taskmanager`
in plasma-desktop, with full backend functionality preserved).

### Install Build Dependencies

**Fedora:**
```bash
sudo dnf install gcc-c++ cmake extra-cmake-modules \
  qt6-qtbase-devel qt6-qtdeclarative-devel \
  kf6-kpackage-devel kf6-kconfig-devel kf6-ki18n-devel kf6-kcoreaddons-devel \
  kf6-kwindowsystem-devel kf6-kio-devel kf6-kservice-devel kf6-kxmlgui-devel kf6-kglobalaccel-devel \
  kf6-knotifications-devel \
  plasma-activities-devel plasma-activities-stats-devel \
  libplasma-devel plasma-workspace-devel \
  libksysguard-devel
```

**Arch Linux:**
```bash
sudo pacman -S cmake extra-cmake-modules qt6-base qt6-declarative \
  kpackage kconfig ki18n kwindowsystem kio kservice kxmlgui kglobalaccel knotifications \
  plasma-activities plasma-activities-stats \
  plasma-framework plasma-workspace \
  libksysguard
```

**Debian/Ubuntu:**
```bash
sudo apt install cmake extra-cmake-modules \
  qt6-base-dev qt6-declarative-dev \
  libkf6package-dev libkf6config-dev libkf6i18n-dev \
  libkf6windowsystem-dev libkf6kio-dev libkf6service-dev libkf6xmlgui-dev libkf6globalaccel-dev \
  libkf6notifications-dev \
  libplasma-dev plasma-workspace-dev \
  libplasmaactivities-dev libplasmaactivitiesstats-dev \
  libksysguard-dev
```

## Build

```bash
cd plasma/applets/org.kde.windowsmodern.icontasks

cmake -B build -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build --parallel $(nproc)
```

## Install

On NixOS, use `flake.nix` (`nix build .#windows-11-kde-theme` / `nixosModules.windows-modern`) or `bash install.sh` from the theme root.

On Arch Linux, Fedora, openSUSE, Debian, Ubuntu, and KDE neon, install the native `windows-11-kde-theme` package (which compiles and stages `org.kde.windowsmodern.icontasks.so` via `scripts/stage-install.py`) and activate as your desktop user with `windows-11-kde-theme apply --dark`.

On generic compatible distributions, use the repository-wide installer from the theme root:

```bash
bash install.sh icontasks
```

## Local plugin shadowing

If you have an old copy of the plugin at
`~/.local/lib64/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so`
(or `~/.local/lib/qt6/plugins/...`), Qt will load that local copy instead of
the system one. Both `windows-11-kde-theme apply` / `migrate-legacy` and
`./install.sh icontasks` remove stale `~/.local` shadow copies automatically.

## Pre-compiled Binary Distribution & Plugin ID

After building, the runtime artifact is installed to your distro's Qt 6 plugin directory (`qtpaths6 -query QT_INSTALL_PLUGINS`):

```
<QT_INSTALL_PLUGINS>/plasma/applets/org.kde.windowsmodern.icontasks.so
```

(e.g. `/usr/lib64/qt6/plugins/...` on Fedora/openSUSE, `/usr/lib/qt6/plugins/...` on Arch, `/usr/lib/x86_64-linux-gnu/qt6/plugins/...` on Debian/Ubuntu/KDE neon.)

The QML and config files are compiled into the `.so` via `ecm_target_qml_sources`, and the plugin registers under its own canonical ID **`org.kde.windowsmodern.icontasks`**. Official KDE `plasma-desktop` files (`/usr/share/plasma/plasmoids/org.kde.plasma.icontasks/`) are never modified, displaced, or overwritten. Panel layouts use `org.kde.windowsmodern.icontasks` directly, and `windows-11-kde-theme` migrates existing panel configurations cleanly on activation and deactivation.

## File Summary

### C++ Source (from upstream plasma-desktop, unchanged)
```
backend.cpp/.h                  - Jump lists, places, recent docs, app categories, parent PID
smartlauncherbackend.cpp/.h     - Smart launcher badge backend
smartlauncheritem.cpp/.h        - Per-app badge count items
kactivitymanagerd_plugins_settings.kcfg   - Activity manager config schema
kactivitymanagerd_plugins_settings.kcfgc  - KCFG code generation settings
```

### QML UI (from upstream, with Win11 customizations)
```
contents/ui/main.qml                    - Root plasmoid
contents/ui/Task.qml                    - Task button + tooltip trigger
contents/ui/ToolTipDelegate.qml         - Tooltip content loader
contents/ui/ToolTipInstance.qml         - Single-window tooltip (Win11-styled)
contents/ui/ToolTipWindowMouseArea.qml  - Tooltip hover mouse area
contents/ui/ToolTipDialog.qml           - Custom PlasmaCore.Dialog (translucency)
contents/ui/ConfigAppearance.qml        - Appearance settings (+ translucency)
contents/ui/ConfigBehavior.qml          - Behavior settings
contents/ui/ContextMenu.qml             - Right-click context menu
contents/ui/GroupDialog.qml             - Grouped task popup
contents/ui/code/theme.js               - Translucency constants
contents/ui/code/LayoutMetrics.js       - Layout calculations
contents/ui/code/TaskTools.js           - Shared task utilities
contents/config/main.xml                - KConfig schema
```
