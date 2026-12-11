<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">在 KDE Plasma 上重現 Windows 11 26H2 的桌面體驗。</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/%E5%8A%A0%E5%85%A5%20Telegram%20%E7%BE%A4%E7%B5%84-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="加入 Telegram 群組" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">回報問題</a>
</p>

## 效果展示

| 淺色 | 深色 |
| :---: | :---: |
| ![桌面 · 淺色](../../docs/screenshots/desktop-light.png) | ![桌面 · 深色](../../docs/screenshots/desktop.png) |
| ![開始功能表 · 淺色](../../docs/screenshots/start-menu-light.png) | ![開始功能表 · 深色](../../docs/screenshots/start-menu.png) |
| ![搜尋 · 淺色](../../docs/screenshots/search-light.png) | ![搜尋 · 深色](../../docs/screenshots/search.png) |
| ![快速設定 · 淺色](../../docs/screenshots/quick-settings-light.png) | ![快速設定 · 深色](../../docs/screenshots/quick-settings.png) |
| ![通知中心 · 淺色](../../docs/screenshots/notifications-calendar-light.png) | ![通知中心 · 深色](../../docs/screenshots/notifications-calendar.png) |

## 功能

- 開始功能表、搜尋、工作列與系統匣
- 快速設定、通知中心與行事曆
- 工作檢視、視窗切換、鎖定畫面與桌面右鍵選單
- Mica、Acrylic 材質、視窗圓角與動態輔色
- 深淺色主題、圖示、游標、字型與系統音效
- 11 種介面語言

## 安裝

**系統環境:** KDE Plasma 6.8（KWin >= 6.6）· Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### 原生套件（`windows-11-kde-theme`）

從[最新發行版](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)下載對應發行版套件或本機建置安裝（統一包含深色與淺色模式）：

- **NixOS：** [Nix Profile / Flake / 安裝指令碼](REFERENCE.md#nixos)
- **Arch Linux：** [原生套件建置](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora：** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE：** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon：** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

接著以**一般桌面使用者**身分（切勿使用 `sudo`）啟用、切換深淺色、升級同步或還原原始桌面設定：

```bash
windows-11-kde-theme apply --dark     # 或 --light（首次啟用自動備份原始設定）
windows-11-kde-theme upgrade          # 套件更新後同步使用者層設定
windows-11-kde-theme restore          # 還原原始 KDE 桌面設定
```

深淺色切換：系統設定 → 色彩 → Windows 11 Light / Windows 11 Dark。完整套件包含兩種模式。各發行版原生套件以 Release 中實際提供的檔案為準。

### 通用安裝腳本（其他相容發行版）

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # 解除安裝：bash uninstall.sh all
```

[完整安裝、升級、解除安裝與快速鍵指南（英文）](REFERENCE.md)

## 文件

[開發文件（英文）](../../docs/README.md)

主題程式碼授權： [GPL-3.0](../../LICENSE) · [第三方著作權聲明](../../ATTRIBUTION.md)

[更新日誌](../../CHANGELOG.md)
