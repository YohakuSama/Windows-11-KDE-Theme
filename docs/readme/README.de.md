<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Das Desktop-Erlebnis von Windows 11 26H2 für KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · **Deutsch** · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram--Gruppe%20beitreten-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram-Gruppe beitreten" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Fehler melden</a>
</p>

## Screenshots

| Hell | Dunkel |
| :---: | :---: |
| ![Desktop · Hell](../../docs/screenshots/desktop-light.png) | ![Desktop · Dunkel](../../docs/screenshots/desktop.png) |
| ![Startmenü · Hell](../../docs/screenshots/start-menu-light.png) | ![Startmenü · Dunkel](../../docs/screenshots/start-menu.png) |
| ![Suche · Hell](../../docs/screenshots/search-light.png) | ![Suche · Dunkel](../../docs/screenshots/search.png) |
| ![Schnelleinstellungen · Hell](../../docs/screenshots/quick-settings-light.png) | ![Schnelleinstellungen · Dunkel](../../docs/screenshots/quick-settings.png) |
| ![Benachrichtigungen · Hell](../../docs/screenshots/notifications-calendar-light.png) | ![Benachrichtigungen · Dunkel](../../docs/screenshots/notifications-calendar.png) |

## Funktionen

- Startmenü, Suche, Taskleiste und Systembereich
- Schnelleinstellungen, Benachrichtigungszentrale und Kalender
- Aufgabenansicht, Fensterwechsel, Sperrbildschirm und Desktop-Kontextmenü
- Mica, Acrylic, abgerundete Ecken und dynamische Akzentfarben
- Helle und dunkle Designs, Symbole, Zeiger, Schriften und Systemklänge
- 11 Oberflächensprachen

## Installation

**Systemumgebung:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Native Pakete (`windows-11-kde-theme`)

Installiere das einheitliche Paket `windows-11-kde-theme` (enthält helles und dunkles Design) aus der [aktuellen Version](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) oder aus dem Quellcode:

- **NixOS:** [Nix Profile / Flake / Installationsskript](REFERENCE.md#nixos)
- **Arch Linux:** [Natives Paket erstellen](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Aktiviere, wechsle oder stelle deine ursprüngliche KDE-Konfiguration anschließend als normaler Benutzer (niemals als `root`) wieder her:

```bash
windows-11-kde-theme apply --dark     # oder --light (sichert Originalkonfiguration)
windows-11-kde-theme upgrade          # Benutzer-Overlays nach Paket-Update aktualisieren
windows-11-kde-theme restore          # ursprünglichen KDE-Desktop wiederherstellen
```

Wechsle zwischen den Modi in den Systemeinstellungen → Farben → Windows 11 Light / Windows 11 Dark. Beide Modi sind im vollständigen Paket enthalten. Native Pakete stehen zum Download bereit, sobald die entsprechenden Dateien im Release veröffentlicht wurden.

### Universelles Installationsskript (weitere kompatible Distributionen)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # Deinstallation: bash uninstall.sh all
```

[Vollständige Anleitung zu Installation, Upgrade, Deinstallation & Tastenkürzeln (EN)](REFERENCE.md)

## Dokumentation

[Technische Dokumentation (EN)](../../docs/README.md)

Lizenz des Designcodes: [GPL-3.0](../../LICENSE) · [Urheberrechtshinweise Dritter](../../ATTRIBUTION.md)

[Änderungsprotokoll](../../CHANGELOG.md)
