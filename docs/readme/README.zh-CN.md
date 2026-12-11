<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">在 KDE Plasma 上还原 Windows 11 26H2 的桌面体验。</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · **简体中文** · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/%E5%8A%A0%E5%85%A5%20Telegram%20%E7%BE%A4%E7%BB%84-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="加入 Telegram 群组" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">反馈问题</a>
</p>

## 效果展示

| 浅色 | 深色 |
| :---: | :---: |
| ![桌面 · 浅色](../../docs/screenshots/desktop-light.png) | ![桌面 · 深色](../../docs/screenshots/desktop.png) |
| ![开始菜单 · 浅色](../../docs/screenshots/start-menu-light.png) | ![开始菜单 · 深色](../../docs/screenshots/start-menu.png) |
| ![搜索 · 浅色](../../docs/screenshots/search-light.png) | ![搜索 · 深色](../../docs/screenshots/search.png) |
| ![快速设置 · 浅色](../../docs/screenshots/quick-settings-light.png) | ![快速设置 · 深色](../../docs/screenshots/quick-settings.png) |
| ![通知中心 · 浅色](../../docs/screenshots/notifications-calendar-light.png) | ![通知中心 · 深色](../../docs/screenshots/notifications-calendar.png) |

## 功能

- 开始菜单、搜索、任务栏与系统托盘
- 快速设置、通知中心与日历
- 任务视图、窗口切换、锁屏与桌面右键菜单
- 云母（Mica）、亚克力（Acrylic）、窗口圆角与动态强调色
- 深浅色主题、图标、光标、字体与系统提示音
- 11 种界面语言

## 安装

**系统环境:** KDE Plasma 6.8（KWin >= 6.6）· Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### 原生软件包（`windows-11-kde-theme`）

从[最新发布页](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)下载对应发行版软件包或本地构建安装（统一包含深色与浅色模式）：

- **NixOS：** [Nix Profile / Flake / 安装脚本](REFERENCE.md#nixos)
- **Arch Linux：** [原生软件包构建](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora：** `sudo dnf install ./windows-11-kde-theme-*.fc*.rpm`
- **openSUSE：** `sudo zypper install ./windows-11-kde-theme-*.suse.*.rpm`
- **Debian / Ubuntu / KDE neon：** `sudo apt install ./windows-11-kde-theme_*.deb`

随后以**普通桌面用户**身份（切勿使用 `sudo`）激活、切换深浅色、升级同步或恢复原始桌面配置：

```bash
windows-11-kde-theme apply --dark     # 或 --light（首次激活自动备份原始配置）
windows-11-kde-theme upgrade          # 软件包更新后同步用户层配置（保留原始备份）
windows-11-kde-theme restore          # 卸载前恢复原始 KDE 桌面（卸载后可运行 ~/.local/share/windows-modern/recovery/restore-desktop.sh）
```

深浅色切换：系统设置 → 颜色 → Windows 11 Light / Windows 11 Dark。完整软件包包含两种模式。各发行版原生软件包以 Release 中实际提供的文件为准。

### 透明效果

以普通桌面用户身份运行 `windows-11-kde-theme transparency off`，统一关闭主题管理的云母和亚克力材质。运行 `windows-11-kde-theme transparency on` 恢复效果。深浅色模式保持不变。

### 通用安装脚本（其他兼容发行版）

```bash
git clone https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # 卸载：bash uninstall.sh all
```

[完整安装、升级、卸载、恢复与快捷键指南（英文）](REFERENCE.md)

## 文档

[开发文档（英文）](../../docs/README.md)

主题代码许可证： [GPL-3.0](../../LICENSE) · [第三方版权声明](../../ATTRIBUTION.md)

[更新日志](../../CHANGELOG.md)
