<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">A Windows 11 26H2-inspired desktop for KDE Plasma 6, powered by native KDE services.</p>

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
  <a href="CHANGELOG.md">What's new</a> ·
  <a href="docs/readme/REFERENCE.md">Documentation</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Report an issue</a> ·
  <a href="https://t.me/PretendWin11">Telegram</a>
</p>

![Windows 11-inspired KDE Plasma desktop in dark mode](docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma brings together shell components, visual materials and desktop integration in one installable theme. It uses native KDE and KWin services.

## Features

- **Desktop shell:** Start, Search, taskbar, system tray, Quick Settings, Notification Center and calendar.
- **Window management:** Task View, Alt+Tab, Snap Layouts, lock screen and desktop context menus.
- **Appearance:** Mica- and Acrylic-inspired materials, rounded corners, shadows, dynamic accent colors, and coordinated light/dark themes.
- **Native integration:** KDE application launching, notifications, settings and device management; application-specific artwork is preserved where appropriate.
- **Installation and recovery:** Native packages and Nix integration, configuration backups, in-place upgrades and desktop restoration.
- **Localization:** 11 interface languages.

## Installation

### Requirements

KDE Plasma 6.8 on **Wayland** is the target desktop. Native plugins require a compatible Plasma, KWin and Qt build; the packaging targets KWin 6.6–6.8. X11 is not the supported target.

| Distribution | Package / installation path |
| --- | --- |
| NixOS | [Nix profile or declarative flake](docs/readme/REFERENCE.md#nixos) |
| Arch Linux | [PKGBUILD and makepkg](docs/readme/REFERENCE.md#arch-linux-aur--makepkg) |
| Fedora 44 / 45 | [RPM](docs/readme/REFERENCE.md#fedora-dnf--rpm) |
| openSUSE Tumbleweed | [RPM](docs/readme/REFERENCE.md#opensuse-tumbleweed-zypper--rpm) |
| Debian (forky / sid), Ubuntu (26.10+), KDE neon | [DEB](docs/readme/REFERENCE.md#debian-ubuntu--kde-neon-apt--deb) |
| Other compatible distributions | [Generic installer](#install-from-source) |

These are packaging targets. Desktop validation depends on the distribution, GPU and display configuration.

### Install a native package (recommended)

Download the package matching your distribution and architecture from [Releases](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest), when available, or build it using the [installation guide](docs/readme/REFERENCE.md). The unified package is called `windows-11-kde-theme` and includes both light and dark modes.

After installation, run as your normal desktop user, without `sudo`:

```bash
windows-11-kde-theme apply --dark
# Or use --light. Add --no-layout-reset to keep existing panels.
```

Log out and back in to load native Plasma and KWin plugins.

### Install from source

For compatible systems without a suitable native package:

```bash
git clone https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Use `--light` for light mode. The installer may need distribution-specific build dependencies and elevated privileges for system components; launch it from your desktop user account.

### Upgrade, switch appearance and restore

For native packages, upgrade the system package first, then use the user-space CLI:

```bash
windows-11-kde-theme upgrade
windows-11-kde-theme mode light
windows-11-kde-theme mode dark
windows-11-kde-theme transparency off
windows-11-kde-theme transparency on
```

To return to your original KDE configuration, run `windows-11-kde-theme restore` **before** removing the native package. For the generic installer, use `bash uninstall.sh all` and the restore options described in the [installation guide](docs/readme/REFERENCE.md).

## Showcase

| Light | Dark |
| :---: | :---: |
| ![Desktop · Light](docs/screenshots/desktop-light.png) | ![Desktop · Dark](docs/screenshots/desktop.png) |
| ![Start · Light](docs/screenshots/start-menu-light.png) | ![Start · Dark](docs/screenshots/start-menu.png) |
| ![Search · Light](docs/screenshots/search-light.png) | ![Search · Dark](docs/screenshots/search.png) |
| ![Quick Settings · Light](docs/screenshots/quick-settings-light.png) | ![Quick Settings · Dark](docs/screenshots/quick-settings.png) |
| ![Notifications and calendar · Light](docs/screenshots/notifications-calendar-light.png) | ![Notifications and calendar · Dark](docs/screenshots/notifications-calendar.png) |

Screenshots illustrate the theme; exact appearance depends on Plasma, display scale and compositor support.

## Documentation and releases

- [Installation, upgrades, recovery and keyboard shortcuts](docs/readme/REFERENCE.md)
- [Changelog](CHANGELOG.md) and [release downloads](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases)
- [Developer documentation](docs/README.md) and [packaging architecture](packaging/README.md)

## Feedback and contributions

Report reproducible problems through [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues). Include the theme version or commit, distribution, Plasma/KWin version, display resolution and scale, steps to reproduce, and a screenshot or relevant log when available. Remove personal information from logs.

Before contributing, review the [development guidelines](AGENTS.md) and [quality ledger](docs/PROJECT_QUALITY_LEDGER.md).

## License and attribution

Theme code is distributed under the [GNU General Public License v3.0](LICENSE). Upstream components and third-party assets retain their respective terms; see [ATTRIBUTION.md](ATTRIBUTION.md) and [upstream notices](docs/UPSTREAM.md).

This independent KDE project is not affiliated with or endorsed by Microsoft or the KDE project.
