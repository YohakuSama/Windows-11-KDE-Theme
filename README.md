<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">The Windows 11 26H2 desktop experience, built for KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

**English** · [简体中文](docs/readme/README.zh-CN.md) · [繁體中文](docs/readme/README.zh-TW.md) · [Русский](docs/readme/README.ru.md) · [日本語](docs/readme/README.ja.md) · [한국어](docs/readme/README.ko.md) · [Deutsch](docs/readme/README.de.md) · [Français](docs/readme/README.fr.md) · [Español](docs/readme/README.es.md) · [Português (Brasil)](docs/readme/README.pt-BR.md) · [Italiano](docs/readme/README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Join%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Join Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Report a bug</a>
</p>

## Showcase

| Light | Dark |
| :---: | :---: |
| ![Desktop · Light](docs/screenshots/desktop-light.png) | ![Desktop · Dark](docs/screenshots/desktop.png) |
| ![Start menu · Light](docs/screenshots/start-menu-light.png) | ![Start menu · Dark](docs/screenshots/start-menu.png) |
| ![Search · Light](docs/screenshots/search-light.png) | ![Search · Dark](docs/screenshots/search.png) |
| ![Quick Settings · Light](docs/screenshots/quick-settings-light.png) | ![Quick Settings · Dark](docs/screenshots/quick-settings.png) |
| ![Notifications · Light](docs/screenshots/notifications-calendar-light.png) | ![Notifications · Dark](docs/screenshots/notifications-calendar.png) |

## Features

- Start menu, Search, taskbar and system tray
- Quick Settings, Notification Center and calendar
- Task View, window switching, lock screen and desktop context menu
- Mica and Acrylic, rounded corners and dynamic accent colors
- Light and dark themes, icons, cursors, fonts and system sounds
- 11 interface languages

## Installation

**System environment:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Native Packages (`windows-11-kde-theme`)

Install the unified `windows-11-kde-theme` package (includes both Light and Dark modes) from the [latest release](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) or build from source:

- **NixOS:** [Nix Profile / Flake / installer](docs/readme/REFERENCE.md#nixos)
- **Arch Linux:** [native package build](docs/readme/REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** `sudo dnf install ./windows-11-kde-theme-*.fc*.rpm`
- **openSUSE:** `sudo zypper install ./windows-11-kde-theme-*.suse.*.rpm`
- **Debian / Ubuntu / KDE neon:** `sudo apt install ./windows-11-kde-theme_*.deb`

Then activate, switch modes, refresh after upgrades, or restore your original KDE configuration as your desktop user (never as `root`):

```bash
windows-11-kde-theme apply --dark     # or --light (backs up original config)
windows-11-kde-theme upgrade          # refresh user overlays after package update
windows-11-kde-theme restore          # restore original KDE desktop before/after uninstall
```

Switch modes in System Settings → Colors → Windows 11 Light / Windows 11 Dark. Both modes are included in the complete package. Native packages are available when the corresponding Release assets are published.

### Transparency effects

To switch all theme-managed Mica and Acrylic materials to solid backgrounds, run `windows-11-kde-theme transparency off` as your desktop user. Restore the effects with `windows-11-kde-theme transparency on`. Both commands preserve your light/dark mode.

### Generic Installer (Other Compatible Distributions)

```bash
git clone https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # uninstall: bash uninstall.sh all
```

[Full installation, upgrade, uninstall & shortcuts guide](docs/readme/REFERENCE.md)

## Documentation

[Developer documentation](docs/README.md)

Theme code: [GPL-3.0](LICENSE) · [Third-party notices](ATTRIBUTION.md)
