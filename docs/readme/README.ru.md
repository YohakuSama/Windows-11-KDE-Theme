<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Рабочий стол в стиле Windows 11 26H2 для KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · **Русский** · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/%D0%92%D1%81%D1%82%D1%83%D0%BF%D0%B8%D1%82%D1%8C%20%D0%B2%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Вступить в Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Сообщить об ошибке</a>
</p>

## Скриншоты

| Светлая | Тёмная |
| :---: | :---: |
| ![Рабочий стол · Светлая](../../docs/screenshots/desktop-light.png) | ![Рабочий стол · Тёмная](../../docs/screenshots/desktop.png) |
| ![Меню «Пуск» · Светлая](../../docs/screenshots/start-menu-light.png) | ![Меню «Пуск» · Тёмная](../../docs/screenshots/start-menu.png) |
| ![Поиск · Светлая](../../docs/screenshots/search-light.png) | ![Поиск · Тёмная](../../docs/screenshots/search.png) |
| ![Быстрые настройки · Светлая](../../docs/screenshots/quick-settings-light.png) | ![Быстрые настройки · Тёмная](../../docs/screenshots/quick-settings.png) |
| ![Уведомления · Светлая](../../docs/screenshots/notifications-calendar-light.png) | ![Уведомления · Тёмная](../../docs/screenshots/notifications-calendar.png) |

## Возможности

- Меню «Пуск», поиск, панель задач и системный лоток
- Быстрые настройки, центр уведомлений и календарь
- Обзор задач, переключение окон, экран блокировки и контекстное меню рабочего стола
- Материалы Mica и Acrylic, скругления и динамический акцентный цвет
- Светлая и тёмная темы, значки, курсоры, шрифты и звуки
- 11 языков интерфейса

## Установка

**Среда:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Нативные пакеты (`windows-11-kde-theme`)

Установите единый пакет `windows-11-kde-theme` (включает светлый и тёмный режимы) из [последнего релиза](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) или соберите из исходников:

- **NixOS:** [Nix Profile / Flake / установщик](REFERENCE.md#nixos)
- **Arch Linux:** [Сборка нативного пакета](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Затем активируйте тему, переключайте режим или восстанавливайте исходные настройки KDE от имени обычного пользователя (без `sudo`):

```bash
windows-11-kde-theme apply --dark     # или --light (сохраняет резервную копию)
windows-11-kde-theme upgrade          # обновление пользовательских файлов после апгрейда пакета
windows-11-kde-theme restore          # восстановление исходного рабочего стола KDE
```

Переключайте режимы в параметрах системы → Цвета → Windows 11 Light / Windows 11 Dark. Оба режима входят в полный пакет. Нативные пакеты доступны для скачивания после публикации соответствующих файлов релиза.

### Универсальный установщик (другие совместимые дистрибутивы)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # удаление: bash uninstall.sh all
```

[Полное руководство по установке, обновлению, удалению и клавишам (EN)](REFERENCE.md)

## Документация

[Техническая документация (EN)](../../docs/README.md)

Лицензия кода темы: [GPL-3.0](../../LICENSE) · [Авторские права сторонних компонентов](../../ATTRIBUTION.md)

[История изменений](../../CHANGELOG.md)
