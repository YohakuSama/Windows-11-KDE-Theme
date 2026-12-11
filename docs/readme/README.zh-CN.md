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
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">下载</a> ·
  <a href="#安装">安装</a> ·
  <a href="../../CHANGELOG.md">更新日志</a> ·
  <a href="REFERENCE.md">完整指南</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">反馈问题</a> ·
  <a href="https://t.me/PretendWin11">Telegram</a>
</p>

![Windows 11 风格 KDE Plasma 桌面](../screenshots/desktop.png)

## 功能

- 桌面组件：开始菜单、搜索、任务栏、系统托盘、快捷设置、通知中心、日历与剪贴板。
- 窗口管理：任务视图、Alt+Tab、贴靠布局、锁屏与桌面右键菜单。
- 外观：云母、亚克力风格材质、圆角、阴影、动态强调色与深浅色主题。
- 原生集成：保留 KDE 应用启动、通知、网络、音频和可移动设备服务。
- 安装与恢复：统一软件包、Nix 集成、配置备份、增量升级和原始桌面恢复。
- 本地化：11 种界面语言。

## 2.0.0 更新

2.0.0 完成了 1.2.6 引入的统一打包流程，保留已有桌面功能，修复多发行版构建和发布资产校验问题。

发布准备基线已通过仓库健康检查，以及 Fedora 44、Fedora 45、Arch Linux、openSUSE Tumbleweed、Debian、Ubuntu 和 KDE neon 七个构建任务。

[完整更新日志](../../CHANGELOG.md) · [构建验证](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036)

## 安装

目标环境：KDE Plasma 6.8、Wayland。原生插件提供 KWin 6.6 至 6.8 的兼容路径，请选择与当前 Plasma、KWin、Qt 版本及硬件架构匹配的软件包。X11 不属于目标环境。

### 1. 安装软件包

从[最新发布页](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)选择对应发行版的文件。下载后对照 Release 中的 `SHA256SUMS` 核对校验和。统一软件包名为 `windows-11-kde-theme`，包含深浅两种模式。

| 发行版 | 安装方式 |
| --- | --- |
| Fedora 44 / 45 | [RPM / DNF](REFERENCE.md#fedora-dnf--rpm) |
| Arch Linux | [原生软件包 / makepkg](REFERENCE.md#arch-linux-aur--makepkg) |
| openSUSE Tumbleweed | [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm) |
| Debian、Ubuntu、KDE neon | [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb) |
| NixOS | [Nix Profile 或声明式 Flake](REFERENCE.md#nixos) |
| 其他兼容发行版 | [从源码安装](#从源码安装) |

若发布页尚无对应软件包，请按完整指南从源码构建。NixOS 使用独立的 Nix 构建路径。

### 2. 激活主题

安装原生软件包后，以普通桌面用户执行，不使用 sudo：

```bash
windows-11-kde-theme apply --dark
```

浅色模式使用 `--light`。追加 `--no-layout-reset` 保留现有面板布局。首次激活会备份原始桌面配置。注销并重新登录以加载原生 Plasma 和 KWin 插件。

### 3. 升级与恢复

更新系统软件包后同步用户配置：

```bash
windows-11-kde-theme upgrade
```

卸载主题前恢复原始 KDE 桌面：

```bash
windows-11-kde-theme restore
```

升级或恢复涉及原生插件时，注销并重新登录。

### 外观控制

```bash
windows-11-kde-theme mode light
windows-11-kde-theme mode dark
windows-11-kde-theme transparency off
windows-11-kde-theme transparency on
```

声明式 NixOS 安装请在系统配置中调整对应选项。

### 从源码安装

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

其他模式使用 `--light`，卸载使用 `bash uninstall.sh all`。安装器会按需请求系统组件所需权限，请从普通桌面用户账户运行。

## 效果展示

| 浅色 | 深色 |
| :---: | :---: |
| ![开始菜单 · 浅色](../screenshots/start-menu-light.png) | ![开始菜单 · 深色](../screenshots/start-menu.png) |
| ![搜索 · 浅色](../screenshots/search-light.png) | ![搜索 · 深色](../screenshots/search.png) |
| ![快捷设置 · 浅色](../screenshots/quick-settings-light.png) | ![快捷设置 · 深色](../screenshots/quick-settings.png) |
| ![通知中心与日历 · 浅色](../screenshots/notifications-calendar-light.png) | ![通知中心与日历 · 深色](../screenshots/notifications-calendar.png) |

[浅色桌面](../screenshots/desktop-light.png) · [深色桌面](../screenshots/desktop.png)

## 兼容性与验收

七个发行版构建通过仅代表已验证的构建环境。2.0.0 标签会单独触发发布构建。NixOS 和桌面运行行为仍需独立验收。

项目使用 KDE 原生服务，在 Plasma 与 KWin 支持范围内还原 Windows 11 26H2 的外观与交互。开始菜单内亚克力材质仍为近似实现，深浅色、分数缩放及不同显卡环境的效果以实机验收为准。

## 文档

- [安装、升级、恢复及快捷键](REFERENCE.md)
- [版本更新日志](../../CHANGELOG.md)
- [开发文档](../README.md)
- [打包架构](../../packaging/README.md)
- [项目质量总账](../PROJECT_QUALITY_LEDGER.md)

反馈问题时请附上主题版本或提交、发行版、Plasma/KWin 版本、显示分辨率与缩放比例、复现步骤和相关截图或日志。

## 许可证

主题代码采用 [GPL-3.0](../../LICENSE)。上游组件与第三方资源遵循各自许可证，详见[版权与来源声明](../../ATTRIBUTION.md)和[上游声明](../UPSTREAM.md)。

本项目为独立 KDE 主题项目，与 Microsoft 和 KDE 官方无隶属关系。
