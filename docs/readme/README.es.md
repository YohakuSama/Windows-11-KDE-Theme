<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">La experiencia de escritorio de Windows 11 26H2 para KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · **Español** · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/%C3%9Anete%20a%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Únete a Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Informar de un problema</a>
</p>

## Capturas

| Claro | Oscuro |
| :---: | :---: |
| ![Escritorio · Claro](../../docs/screenshots/desktop-light.png) | ![Escritorio · Oscuro](../../docs/screenshots/desktop.png) |
| ![Inicio · Claro](../../docs/screenshots/start-menu-light.png) | ![Inicio · Oscuro](../../docs/screenshots/start-menu.png) |
| ![Búsqueda · Claro](../../docs/screenshots/search-light.png) | ![Búsqueda · Oscuro](../../docs/screenshots/search.png) |
| ![Ajustes rápidos · Claro](../../docs/screenshots/quick-settings-light.png) | ![Ajustes rápidos · Oscuro](../../docs/screenshots/quick-settings.png) |
| ![Notificaciones · Claro](../../docs/screenshots/notifications-calendar-light.png) | ![Notificaciones · Oscuro](../../docs/screenshots/notifications-calendar.png) |

## Funciones

- Menú Inicio, búsqueda, barra de tareas y bandeja del sistema
- Ajustes rápidos, centro de notificaciones y calendario
- Vista de tareas, cambio de ventanas, pantalla de bloqueo y menú contextual del escritorio
- Materiales Mica y Acrylic, esquinas redondeadas y color de acento dinámico
- Temas claro y oscuro, iconos, cursores, fuentes y sonidos del sistema
- 11 idiomas de interfaz

## Instalación

**Entorno:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Paquetes nativos (`windows-11-kde-theme`)

Instala el paquete unificado `windows-11-kde-theme` (incluye modos claro y oscuro) desde la [última versión](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) o compílalo desde el código fuente:

- **NixOS:** [Nix Profile / Flake / instalador](REFERENCE.md#nixos)
- **Arch Linux:** [Compilación del paquete nativo](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Después activa el tema, cambia de modo o restaura tu escritorio KDE original como usuario normal (sin `sudo`):

```bash
windows-11-kde-theme apply --dark     # o --light (respalda la configuración original)
windows-11-kde-theme upgrade          # actualizar tras renovar el paquete
windows-11-kde-theme restore          # restaurar la configuración original de KDE
```

Cambia de modo en Preferencias del sistema → Colores → Windows 11 Light / Windows 11 Dark. Ambos modos están incluidos en el paquete completo. Los paquetes nativos se pueden descargar cuando se publican los archivos correspondientes en el lanzamiento.

### Instalador genérico (otras distribuciones compatibles)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # desinstalar: bash uninstall.sh all
```

[Guía completa de instalación, actualización, desinstalación y atajos (EN)](REFERENCE.md)

## Documentación

[Documentación técnica (EN)](../../docs/README.md)

Licencia del código del tema: [GPL-3.0](../../LICENSE) · [Avisos de derechos de terceros](../../ATTRIBUTION.md)

[Registro de cambios](../../CHANGELOG.md)
