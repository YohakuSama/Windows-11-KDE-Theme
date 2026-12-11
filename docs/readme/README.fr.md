<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">L’expérience de bureau Windows 11 26H2 pour KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · **Français** · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Rejoindre%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Rejoindre Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Signaler un problème</a>
</p>

## Captures d’écran

| Clair | Sombre |
| :---: | :---: |
| ![Bureau · Clair](../../docs/screenshots/desktop-light.png) | ![Bureau · Sombre](../../docs/screenshots/desktop.png) |
| ![Menu Démarrer · Clair](../../docs/screenshots/start-menu-light.png) | ![Menu Démarrer · Sombre](../../docs/screenshots/start-menu.png) |
| ![Recherche · Clair](../../docs/screenshots/search-light.png) | ![Recherche · Sombre](../../docs/screenshots/search.png) |
| ![Paramètres rapides · Clair](../../docs/screenshots/quick-settings-light.png) | ![Paramètres rapides · Sombre](../../docs/screenshots/quick-settings.png) |
| ![Notifications · Clair](../../docs/screenshots/notifications-calendar-light.png) | ![Notifications · Sombre](../../docs/screenshots/notifications-calendar.png) |

## Fonctionnalités

- Menu Démarrer, recherche, barre des tâches et zone de notification
- Paramètres rapides, centre de notifications et calendrier
- Vue des tâches, changement de fenêtre, écran de verrouillage et menu contextuel du bureau
- Matériaux Mica et Acrylic, coins arrondis et couleur d’accent dynamique
- Thèmes clair et sombre, icônes, curseurs, polices et sons système
- 11 langues d’interface

## Installation

**Environnement :** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Paquets natifs (`windows-11-kde-theme`)

Installez le paquet unifié `windows-11-kde-theme` (modes clair et sombre inclus) depuis la [dernière version](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) ou depuis les sources :

- **NixOS :** [Nix Profile / Flake / installateur](REFERENCE.md#nixos)
- **Arch Linux :** [Construction du paquet natif](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora :** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE :** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon :** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Activez ensuite le thème, changez de mode ou restaurez votre bureau KDE d’origine en tant qu’utilisateur standard (sans `sudo`) :

```bash
windows-11-kde-theme apply --dark     # ou --light (sauvegarde la config initiale)
windows-11-kde-theme upgrade          # synchroniser après mise à jour du paquet
windows-11-kde-theme restore          # restaurer la configuration KDE d’origine
```

Changez de mode dans la Configuration du système → Couleurs → Windows 11 Light / Windows 11 Dark. Les deux modes sont inclus dans le paquet complet. Les paquets natifs sont disponibles au téléchargement dès la publication des fichiers correspondants dans la version.

### Installateur générique (autres distributions compatibles)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # désinstallation : bash uninstall.sh all
```

[Guide complet d’installation, mise à jour, désinstallation et raccourcis (EN)](REFERENCE.md)

## Documentation

[Documentation technique (EN)](../../docs/README.md)

Licence du code du thème : [GPL-3.0](../../LICENSE) · [Mentions des droits de tiers](../../ATTRIBUTION.md)

[Journal des modifications](../../CHANGELOG.md)
