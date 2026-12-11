<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">A Windows 11 26H2-inspired desktop experience for KDE Plasma, built on native KDE services.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

**English** · [简体中文](docs/readme/README.zh-CN.md) · [繁體中文](docs/readme/README.zh-TW.md) · [Русский](docs/readme/README.ru.md) · [日本語](docs/readme/README.ja.md) · [한국어](docs/readme/README.ko.md) · [Deutsch](docs/readme/README.de.md) · [Français](docs/readme/README.fr.md) · [Español](docs/readme/README.es.md) · [Português (Brasil)](docs/readme/README.pt-BR.md) · [Italiano](docs/readme/README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Download</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#troubleshooting">Troubleshooting</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Report an issue</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-Join%20the%20community-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Join the Telegram community" /></a>
</p>

![Desktop](docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma is a complete desktop theme and shell integration, not just an icon pack. It brings a familiar Windows 11-inspired experience to Plasma while keeping KDE applications, system services and KWin in charge. Version 2.0.0 consolidates the native packaging workflow. Both light and dark modes are included in one package.

## What's included

- **Start and Search:** pinned, recommended and all-app views, application and file search, account and power menus, and contextual actions.
- **Taskbar:** pinned and running apps, window groups, previews, progress and badges, media controls, jump-list actions, Task View and Show Desktop.
- **System tray and Quick Settings:** hidden icons, Wi-Fi, Bluetooth, audio and microphone, brightness, battery, media, input methods and removable devices, using the native KDE services.
- **Notifications and calendar:** desktop toasts, notification history and actions, notification indicator, calendar, time zones, Do Not Disturb and focus sessions.
- **Desktop tools:** clipboard history, emoji picker, Run dialog and desktop context menu.
- **Window management:** Alt+Tab, Snap Layouts, snap shortcuts, window decorations, rounded corners, shadows and volume/brightness OSDs.
- **Appearance:** coordinated Plasma and Qt/Kvantum styles, light/dark color schemes, wallpaper-based accent colors, Mica- and Acrylic-inspired materials, shell glyphs, wallpapers, cursors, fonts and sounds. Application and System Settings identities remain native where appropriate; selected GTK title-bar buttons receive a limited appearance treatment.
- **Session:** the native KDE lock screen and KSplash welcome animation after successful login. The distribution's login manager, early-boot splash and browser profiles remain untouched.
- **Integration:** Windows-style shortcuts, native KDE launching, networking, notifications, media and device operations; 11 interface languages. The theme does not replace KDE's services.

Selected Dolphin and Konsole settings are adapted to the theme; their functionality and application-specific behavior remain native.

## Keyboard shortcuts

The theme configures these shortcuts when the corresponding component is available. Existing conflicting bindings or missing KDE applications can prevent registration.

| Shortcut | Action |
| --- | --- |
| `Win (Meta)` | Start menu |
| `Win + S` | Search |
| `Win + A` | Quick Settings |
| `Win + N` | Notifications and calendar |
| `Win + V` | Clipboard and emoji |
| `Win + R` | Run |
| `Win + L` | Lock screen |
| `Win + Tab / Alt + Tab` | Task View / window switcher |
| `Win + Z` | Snap Layouts |
| `Win + X` | Quick links |
| `Win + Up / Down` | Snap, maximize, restore or minimize |
| `Win + D / Win + M` | Show desktop / minimize all windows |
| `Ctrl + Shift + Esc` | System Monitor |
| `PrtSc / Win + Shift + S` | Region screenshot (Spectacle) |

## Before installing

Target: KDE Plasma 6.8 on Wayland. Native plugins have KWin 6.6–6.8 compatibility paths, but their compiled ABI must match the running Plasma, KWin and Qt versions. Use a package built for your distribution and CPU architecture. The seven CI builds target conventional x86_64 distributions; they do not certify every derivative, GPU or immutable desktop. X11 is not the target. Fedora Kinoite and other atomic systems are not covered by the ordinary DNF instructions; no rpm-ostree installation has been validated here.

## Installation

Native packages are recommended because the theme includes compiled Plasma/KWin plugins in addition to artwork. Your package manager installs system files, resolves dependencies and owns upgrades/removal. The `windows-11-kde-theme` CLI separately manages your own KDE configuration and backups. Installing a package alone does not activate the theme. Do not install the same theme using both a native package and the generic script.

Moving from a legacy script install? Restore and remove the old theme using its matching uninstaller before switching to a native package. Do not run the old uninstaller over an active native-package installation.

### 1. Install the native package

Open the [latest release](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest), download the package for your distribution and architecture plus `SHA256SUMS`, then open a terminal in their download directory. Verify the downloaded file before installation:

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Check that the selected package is reported as OK. A missing or mismatched checksum means you should download the file again. Run only the command for your system; the filenames below are 2.0.0 examples. Use the exact published filename if it differs.

| Distribution | Command |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

For normal installation, select the package named `windows-11-kde-theme`. The `-debug` and `-dbgsym` assets contain debugging symbols and are not substitutes for the main package.

The three DEB variants are not interchangeable. Do not install a Fedora 44 RPM on Fedora 45, an Ubuntu DEB on Debian, or force installation with dependency checks disabled. If the matching asset is unavailable, use the build instructions in the [installation guide](docs/readme/REFERENCE.md) or the source option below on a compatible conventional distribution.

### NixOS

NixOS must use the Nix package or declarative module: the generic installer deliberately refuses to run on NixOS. For an imperative user profile, run the following in Bash; matching your running nixpkgs revision avoids loading native plugins built against another system generation:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

For declarative configuration, add `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` as a flake input, let its nixpkgs input follow your system's nixpkgs, and import `nixosModules.windows-modern` (or `homeModules.windows-modern` for Home Manager). Set the following in the appropriate module:

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Rebuild using your existing NixOS/Home Manager workflow. A NixOS system package or profile needs user activation; Home Manager manages its own configuration, so do not combine its managed settings with imperative CLI activation. Rebuild the profile against the new running nixpkgs revision after a system upgrade. For module integration and further build options see the [installation guide](docs/readme/REFERENCE.md).

### Alternative: install from source

For compatible conventional distributions without a suitable package, use the tagged source checkout. This installer builds/installs the required components and applies the theme. Start from your normal desktop account, not root; it requests privileges for system components only as needed.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Use `--light` for light mode. Keep the checkout for the matching uninstaller. If any component reports a failure, resolve that error and retry the installation or use the recovery commands below; do not treat partial installation as success. This is not the NixOS or immutable-system installation path.

### 2. Activate after native-package installation

Run this once from a logged-in Plasma desktop as your normal user (never with sudo). The first activation saves a backup of the original configuration.

```bash
windows-11-kde-theme apply --dark
```

Use `--light` instead of `--dark` for light mode. Add `--no-layout-reset` to retain your current panels instead of installing the Windows-style layout. Log out and back in so Plasma and KWin load the native plugins. The generic installer already applies its selected appearance.

## Upgrade and everyday controls

For native packages, install the newer matching package using your distribution's package manager, then refresh your user settings with `upgrade`. The original backup is retained. Use these commands without sudo:

| Command | What it does |
| --- | --- |
| `windows-11-kde-theme upgrade` | Refresh after updating the system package; preserve layout and original backup. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Switch appearance without rebuilding the package. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Disable or re-enable theme-managed Mica/Acrylic transparency. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Show the installed version, configuration state and plugin path. |
| `windows-11-kde-theme deactivate` | Temporarily return to stock Breeze, keeping the backup. |
| `windows-11-kde-theme backups` | List configuration snapshots. |

For the alternate commands, use the full prefix `windows-11-kde-theme`. You can also select Windows 11 Light/Dark in System Settings → Colors. Log out/in after updating native plugins. For declarative NixOS use `windowsModern.flavor` and `windowsModern.transparency.enable`; update your flake input and rebuild. For script installations, follow the script path from the intended tag rather than installing a native package over it.

## Troubleshooting

- **No package or dependency error:** confirm the release asset and your distribution, architecture and Plasma/KWin versions. Use the matching repositories; if the binary is absent or incompatible, build against your installed desktop. Do not bypass dependency checks.
- **Package installed but appearance is unchanged:** check `windows-11-kde-theme status`, activate as the desktop user and log out/in. Confirm the session is Wayland. If only the panel layout differs, check whether you chose `--no-layout-reset`.
- **Missing applets, failed plugin loading or old appearance after an update:** check for a mismatched native ABI or mixed legacy/native installations. Install a compatible package, run `windows-11-kde-theme upgrade` and log out/in. On NixOS rebuild against the running nixpkgs revision.
- **Transparent, black or incorrectly rendered popups:** try `windows-11-kde-theme transparency off`. If the problem remains, use `deactivate` or restore the original desktop. Do not delete your entire KDE configuration.
- **Interrupted script install:** note the failed component and keep the source directory and backup. Retry only after correcting the reported error, or use the matching script uninstaller.

For a bug report, collect the following from the affected desktop session (the CLI status command applies to native-package installations):

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

Report the exact failed command/error, theme version, distribution, desktop versions, GPU/driver, resolution and scale, reproduction steps and a screenshot/log in [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues). Remove personal data and credentials from logs. If you cannot reach the desktop, preserve the backup and report the startup failure; do not erase `~/.config`.

## Uninstall and recover your desktop

For native-package and imperative Nix Profile installations, first restore the original configuration as the desktop user while the CLI is still installed. List the available snapshots before restoring if needed:

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Only after restore succeeds, remove the system package with the command matching your installation:

| Distribution | Command |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

For a Nix profile, check `nix profile list` and use the actual entry name if different. For declarative installations, remove/disable the module in your configuration and rebuild; if you used imperative activation, restore before removing the package. Home Manager-managed settings must be changed in your configuration. Do not assume removal automatically reverts unrelated settings.

If you removed the native package before restoring, try the saved recovery script (if it was created during activation):

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

If you installed using `install.sh`, instead run the matching uninstaller from that release's source directory and follow the restoration prompt:

```bash
bash uninstall.sh all
```

If you kept the backup or need to choose a snapshot:

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

The native CLI also accepts `restore BACKUP_ID` after listing `backups`. Keep backups until you confirm the original desktop is back. Log out and in after restoration. If restoration fails or no backup exists, retain the files and report the failure.

### Migration from older optional components

If you previously installed the optional patched PLM greeter, restore your distribution's original login-manager package using the explicit [legacy recovery procedure](docs/readme/REFERENCE.md#legacy-component-recovery). Remove `windowsModern.login.enable` and `windowsModern.boot.plymouth.enable` from any Nix configuration before switching to this source; choose your distribution's original Plymouth settings. If you manually installed the former Firefox stylesheet, restore your own `chrome/userChrome.css` backup or remove only the rules you added, then restart Firefox. Normal theme activation and removal never modify these system or browser components.

## Screenshots

| Light | Dark |
| :---: | :---: |
| ![Desktop](docs/screenshots/desktop-light.png) | ![Desktop](docs/screenshots/desktop.png) |
| ![Start menu](docs/screenshots/start-menu-light.png) | ![Start menu](docs/screenshots/start-menu.png) |
| ![Search](docs/screenshots/search-light.png) | ![Search](docs/screenshots/search.png) |
| ![Quick Settings](docs/screenshots/quick-settings-light.png) | ![Quick Settings](docs/screenshots/quick-settings.png) |
| ![Notifications and calendar](docs/screenshots/notifications-calendar-light.png) | ![Notifications and calendar](docs/screenshots/notifications-calendar.png) |

Screenshots show the design; exact rendering varies with the compositor, GPU and display scaling. The [2.0.0 preparation baseline](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) passed health checks and seven native builds. Build results are not proof of runtime parity or NixOS/atomic-system compatibility. See the release assets and quality ledger for current validation.

## Documentation and community

- [Detailed distribution build and lifecycle guide (English)](docs/readme/REFERENCE.md)
- [Changelog](CHANGELOG.md)
- [Developer documentation](docs/README.md)
- [Quality ledger](docs/PROJECT_QUALITY_LEDGER.md)
- [Report an issue](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Contributions are welcome. Review [AGENTS.md](AGENTS.md) and the quality ledger before changing code; report reproducible issues with the environment details above.

## License and attribution

Theme code is distributed under [GPL-3.0](LICENSE). Third-party assets and Microsoft artwork/fonts/sounds retain their own terms; see [ATTRIBUTION.md](ATTRIBUTION.md) and [upstream notices](docs/UPSTREAM.md). This independent project is not affiliated with or endorsed by Microsoft or KDE.
