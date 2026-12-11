# Platform adapters / 平台适配

Canonical platform-bound source. Use existing native service interfaces
and version-specific adapters; do not replace the system backends.

| Directory | Ownership |
| --- | --- |
| plasma/systemtray/ | Native containment, D-Bus models, CMake and host |
| plasma/taskbar/ | Native tasks backend, launcher/tooltip and CMake |
| plasma/desktopmenu/ | Native containment action and CMake |
| plasma/appearance/ | Appearance generation, shell-session wallpaper monitoring, popup compositor effects, shared KDE/wallpaper host queries (`appearance-host.py`), host accent control (`accent-control.py`) and mode switching (`switch-mode.sh`) |
| plasma/popup/ | Panel-local popup focus, mutual exclusion, dismissal policy and containment-owned capability host |
| plasma/appearance/atlas/ | Single editable Plasma desktop theme SVG atlas and metadata |
| plasma/globaltheme/ | Global-theme metadata/defaults |
| plasma/shortcuts/ | Shell-session shortcut routing and native shortcut/context-menu integration |
| plasma/app-appearance.py | Host application configuration adapter |
| qt/konsole/ | Version-matched Konsole private-plugin adapter |
| qt/kvantum/ | Style templates and ABI-matched reload patch |
| nixos/ | Native transaction tools; [unique Nix expression locations](nixos/README.md) |

The [source map](../core/source-map.json) preserves native include,
package, Nix and Python paths during the migration. All mapped Plasma
native outputs, including C++ plugin sources and metadata, are generated
rather than tracked. The Konsole adapter is maintained in qt/konsole/ and
materialized at app-decorations/konsole/ for the version-matched Nix build
and static compiler check. The existing build and install entry points
prepare generated outputs before use. Edit global-theme metadata and Store
dependency overrides here. Run native
tools from their existing output paths; use --prepare before direct
lower-level commands.
The Plasma atlas is materialized to its historic native location; both
renderer modes continue to use that generated native input. Frame and
switch generators write the editable atlas by default.
Mapped Qt style/patch and application configuration outputs are now
generated-only. The documented isolated Dolphin Nix command reads canonical
patches when the source map exists. The only editable Nix expressions
remain in [nix/](../nix/) to preserve their original relative inputs and
recipe identity. Independent scripts retain native entry paths through
validated relative source aliases; installation archives carry real files.
Source ownership does not itself remove runtime coupling.

Any loaded native shell plugin (System Tray, Icon Tasks or Desktop Context
Menu) initializes the shell-session appearance monitor, shortcut router and
panel-popup manager as direct children of the existing Corona through
`QObject` lookup and `QMetaObject` slot invocation, avoiding cross-plugin
`staticMetaObject` identity mismatches. The monitor owns one wallpaper D-Bus
bridge, one watch set and one debounced asynchronous helper; the router owns
the unchanged Win+R/V action identities, claims any pre-existing user/migrated
bindings on tray-less cold starts for native KRunner/Klipper fallback, and
targets the ready primary tray (or a ready secondary tray) while skipping
containments in Plasma's undo-destruction state. Destroying or removing a
tray representation does not destroy these shell-session objects, and
standalone tray uninstallation releases both Win+R and Win+V back to their
native actions. No new process remains resident outside plasmashell. Popup
coordination and split blur are owned per panel containment by
`PanelPopupHost` (`windowsModernPanelPopups` internal action), which wraps
`PanelPopupController` and `PopupEffects` independently of the tray model so
Start, Digital Clock and System Tray share one panel-local focus group and
split-blur watcher even when no tray is present; full multi-screen, session
and ABI acceptance remains with the maintainer.

Host appearance synchronization loads its sibling algorithm, renderer, file
transaction and session-host modules explicitly through `importlib` rather than
`runpy` execution. `appearance-host.py` owns KDE configuration reads, active
mode/renderer checks and live wallpaper D-Bus bridge discovery for both
`accent-control.py` and `window-frames.py`. Non-Kvantum Qt styles (and
system-only Kvantum installations without `~/.config/Kvantum/Windows-modern`)
synchronize KDE `.colors` schemes, `[WindowsModernAccent]` state, Plasma
palette notifications, Aurorae window-frame tinting and Plasma popup/panel
transparency selectors cleanly; user-local Kvantum bindings, `StyleChanged`
notifications and `live-reload.json` receipts run whenever user-local Kvantum
assets / Kvantum style are active and fail closed on incomplete or externally
linked user Kvantum directories.
