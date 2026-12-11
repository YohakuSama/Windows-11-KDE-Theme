<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">L’esperienza desktop di Windows 11 26H2 per KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · **Italiano**

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Unisciti%20a%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Unisciti a Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Segnala un problema</a>
</p>

## Schermate

| Chiaro | Scuro |
| :---: | :---: |
| ![Desktop · Chiaro](../../docs/screenshots/desktop-light.png) | ![Desktop · Scuro](../../docs/screenshots/desktop.png) |
| ![Menu Start · Chiaro](../../docs/screenshots/start-menu-light.png) | ![Menu Start · Scuro](../../docs/screenshots/start-menu.png) |
| ![Ricerca · Chiaro](../../docs/screenshots/search-light.png) | ![Ricerca · Scuro](../../docs/screenshots/search.png) |
| ![Impostazioni rapide · Chiaro](../../docs/screenshots/quick-settings-light.png) | ![Impostazioni rapide · Scuro](../../docs/screenshots/quick-settings.png) |
| ![Notifiche · Chiaro](../../docs/screenshots/notifications-calendar-light.png) | ![Notifiche · Scuro](../../docs/screenshots/notifications-calendar.png) |

## Funzionalità

- Menu Start, ricerca, barra delle applicazioni e area di notifica
- Impostazioni rapide, centro notifiche e calendario
- Visualizzazione attività, cambio finestra, schermata di blocco e menu contestuale del desktop
- Materiali Mica e Acrylic, angoli arrotondati e colore di accento dinamico
- Temi chiaro e scuro, icone, cursori, caratteri e suoni di sistema
- 11 lingue dell’interfaccia

## Installazione

**Ambiente:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Pacchetti nativi (`windows-11-kde-theme`)

Installa il pacchetto unificato `windows-11-kde-theme` (include modalità chiara e scura) dall’[ultima versione](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) o compilalo dai sorgenti:

- **NixOS:** [Nix Profile / Flake / programma di installazione](REFERENCE.md#nixos)
- **Arch Linux:** [Compilazione del pacchetto nativo](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Attiva poi il tema, cambia modalità o ripristina la configurazione KDE originale come utente desktop normale (senza `sudo`):

```bash
windows-11-kde-theme apply --dark     # oppure --light (salva un backup iniziale)
windows-11-kde-theme upgrade          # aggiorna gli overlay utente dopo l’upgrade
windows-11-kde-theme restore          # ripristina il desktop KDE originale
```

Cambia modalità in Impostazioni di sistema → Colori → Windows 11 Light / Windows 11 Dark. Entrambe le modalità sono incluse nel pacchetto completo. I pacchetti nativi sono disponibili per il download quando vengono pubblicati i relativi file della release.

### Programma di installazione generico (altre distribuzioni compatibili)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # disinstallazione: bash uninstall.sh all
```

[Guida completa a installazione, aggiornamento, rimozione e scorciatoie (EN)](REFERENCE.md)

## Documentazione

[Documentazione tecnica (EN)](../../docs/README.md)

Licenza del codice del tema: [GPL-3.0](../../LICENSE) · [Avvisi sui diritti di terzi](../../ATTRIBUTION.md)

[Registro delle modifiche](../../CHANGELOG.md)
