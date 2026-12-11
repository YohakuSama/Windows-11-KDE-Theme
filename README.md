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

![Windows 11-inspired KDE Plasma desktop](docs/screenshots/desktop.png)

A complete desktop experience for Plasma, from the Start menu and taskbar to window materials and system controls. Built on KDE and KWin rather than a separate desktop shell.

## Highlights

- **A familiar desktop:** Start, Search, taskbar, Quick Settings, Notification Center, calendar and clipboard.
- **Integrated window management:** Task View, Alt+Tab, Snap Layouts, lock screen and desktop context menus.
- **Coordinated appearance:** Mica- and Acrylic-inspired materials, rounded corners, shadows, dynamic accent colors and light/dark modes.
- **Real desktop services:** Native KDE application launching, notifications, networking, audio and removable-device management.
- **One installation lifecycle:** Native packages, Nix integration, configuration backups, in-place upgrades and desktop recovery.
- **Localization:** 11 interface languages.

### What's new in 2.0.0

Version 2.0.0 completes the packaging transition introduced in 1.2.6. It retains the existing desktop features and fixes the release pipeline, including source generation, distribution dependencies and integrity verification. The release preparation baseline passed the repository health check and all seven native-package build targets.

[Read the changelog](CHANGELOG.md) · [Release downloads](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) · [Build validation](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036)

## Installation

### Requirements

- KDE Plasma 6.8 on Wayland.
- A matching Plasma, KWin and Qt stack. Native KWin compatibility paths cover 6.6–6.8.
- A package built for your distribution, desktop stack and architecture. X11 is not the target session.

### 1. Install the theme

Choose the installation method for your system. For native packages, download the matching file from the [latest release](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest). Compare its SHA-256 hash with the published `SHA256SUMS` file.

| Distribution | Installation |
| --- | --- |
| Fedora 44 / 45 | [RPM · DNF](docs/readme/REFERENCE.md#fedora-dnf--rpm) |
| Arch Linux | [Package · makepkg](docs/readme/REFERENCE.md#arch-linux-aur--makepkg) |
| openSUSE Tumbleweed | [RPM · Zypper](docs/readme/REFERENCE.md#opensuse-tumbleweed-zypper--rpm) |
| Debian (forky / sid), Ubuntu (rolling), KDE neon | [DEB · APT](docs/readme/REFERENCE.md#debian-ubuntu--kde-neon-apt--deb) |
| NixOS | [Nix profile or declarative flake](docs/readme/REFERENCE.md#nixos) |
| Other compatible distributions | [Install from source](#install-from-source) |

The native package is named `windows-11-kde-theme` and includes both light and dark modes. Prebuilt binaries are available only when attached to the release; use the linked build instructions if the matching asset is absent. NixOS uses its separate Nix build path.

### 2. Activate the theme

After installing the native package, run as your normal desktop user, not root:

```bash
windows-11-kde-theme apply --dark
```

Use `--light` for light mode or add `--no-layout-reset` to keep your existing panels. First activation backs up your original desktop configuration. Log out and back in to load the native Plasma and KWin plugins.

### 3. Upgrade or restore

After updating the system package, refresh the user-space configuration:

```bash
windows-11-kde-theme upgrade
```

To restore your original desktop before uninstalling the system package:

```bash
windows-11-kde-theme restore
```

Log out and back in after updating or restoring native desktop plugins. See the [installation and recovery guide](docs/readme/REFERENCE.md) for package removal and post-uninstall recovery.

### Appearance controls

Run these commands as your desktop user:

```bash
windows-11-kde-theme mode light
windows-11-kde-theme mode dark
windows-11-kde-theme transparency off
windows-11-kde-theme transparency on
```

Declarative NixOS users manage the corresponding options in their configuration.

### Install from source

For compatible systems without a native package, use the stable release tag:

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Use `--light` to activate light mode. The installer may need elevated privileges for system components and distribution-specific dependencies. Start it from your normal desktop account. To uninstall, use `bash uninstall.sh all`.

## Showcase

| Light | Dark |
| :---: | :---: |
| ![Start · Light](docs/screenshots/start-menu-light.png) | ![Start · Dark](docs/screenshots/start-menu.png) |
| ![Search · Light](docs/screenshots/search-light.png) | ![Search · Dark](docs/screenshots/search.png) |
| ![Quick Settings · Light](docs/screenshots/quick-settings-light.png) | ![Quick Settings · Dark](docs/screenshots/quick-settings.png) |
| ![Notifications and calendar · Light](docs/screenshots/notifications-calendar-light.png) | ![Notifications and calendar · Dark](docs/screenshots/notifications-calendar.png) |

[Light desktop preview](docs/screenshots/desktop-light.png) · [Dark desktop preview](docs/screenshots/desktop.png)

Screenshots illustrate the design. Appearance depends on the Plasma version, compositor, display scale and transparency settings.

## Compatibility and validation

The release preparation baseline passed the repository health check and native builds for Fedora 44/45, Arch Linux, openSUSE Tumbleweed, Debian, Ubuntu and KDE neon. See [CI run 48790357036](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036). These results establish build compatibility for the checked configurations; they do not establish runtime behavior on every desktop or GPU. The release tag runs its own build and asset publication workflow.

The project uses KDE's native services and aims for Windows 11 26H2 visual and interaction fidelity within the limits of Plasma and KWin. The final inline Acrylic menu treatment is an approximation and still requires desktop validation, particularly in light/dark modes and at fractional scale.

## Documentation

| Resource | Contents |
| --- | --- |
| [Installation and recovery](docs/readme/REFERENCE.md) | Distribution-specific setup, upgrades, removal and shortcuts |
| [Changelog](CHANGELOG.md) | Release highlights, changes and fixes |
| [Releases](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases) | Versioned downloads and checksums |
| [Developer documentation](docs/README.md) | Architecture and development guidance |
| [Packaging](packaging/README.md) | Build and installation architecture |
| [Quality ledger](docs/PROJECT_QUALITY_LEDGER.md) | Source status, compatibility and desktop acceptance |

## Contributing

Use [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) for reproducible bugs and feature proposals. Include your theme version or commit, distribution, Plasma/KWin versions, display resolution and scale, reproduction steps, and a relevant screenshot or log. Remove personal information from logs.

Review [AGENTS.md](AGENTS.md) and the [quality ledger](docs/PROJECT_QUALITY_LEDGER.md) before submitting changes. Community discussion is available on [Telegram](https://t.me/PretendWin11).

## License and attribution

Theme code is distributed under the [GNU General Public License v3.0](LICENSE). Upstream components and third-party assets retain their respective terms; see [ATTRIBUTION.md](ATTRIBUTION.md) and [upstream notices](docs/UPSTREAM.md).

This independent KDE project is not affiliated with or endorsed by Microsoft or the KDE project.
