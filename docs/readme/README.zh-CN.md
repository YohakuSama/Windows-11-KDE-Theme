<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">基于 KDE 原生服务，为 Plasma 打造 Windows 11 26H2 风格的完整桌面体验。</p>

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
  <a href="#故障排查">故障排查</a> ·
  <a href="../../CHANGELOG.md">更新日志</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">问题反馈</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-%E5%8A%A0%E5%85%A5%20%E4%BA%A4%E6%B5%81%E7%BE%A4-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="加入 Telegram 交流群" /></a>
</p>

![桌面](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma 是一套完整的桌面主题与壳层集成方案，包含原生插件、桌面组件和外观资源。系统功能仍由 KDE 和 KWin 提供。2.0.0 统一了多发行版的打包与发布流程，一个软件包同时包含深色和浅色模式。

## 主题包含什么

- **开始菜单与搜索：** 固定应用、推荐项目、所有应用、应用及文件搜索、账户菜单、电源菜单和右键操作。
- **任务栏：** 应用固定与运行状态、窗口分组、缩略图预览、进度与角标、媒体控制、跳转列表、任务视图和显示桌面。
- **系统托盘与快捷设置：** 隐藏图标、Wi-Fi、蓝牙、音量与麦克风、亮度、电池、媒体、输入法及可移动设备，复用 KDE 原生服务。
- **通知与日历：** 桌面通知、通知中心、通知操作与历史、铃铛状态、日历、时区、勿扰和专注模式。
- **桌面工具：** 剪贴板历史、表情选择器、运行对话框、桌面右键菜单。
- **窗口管理：** Alt+Tab、贴靠布局、贴靠快捷键、窗口装饰、圆角、阴影以及音量和亮度 OSD。
- **统一外观：** Plasma 与 Qt/Kvantum 样式、深浅色配色、壁纸动态强调色、云母与亚克力风格材质、系统操作字形、壁纸、光标、字体和系统提示音。保留应用和 KDE 系统设置的原生标识，只在受支持的 GTK 标题栏按钮上做有限适配。
- **会话外观：** 锁屏、全局主题的登录与会话启动画面资源。登录管理器和开机动画属于独立安装路径，NixOS 的 Plymouth 为可选配置。
- **原生集成：** Windows 风格快捷键，应用启动、网络、通知、媒体及设备管理继续使用 KDE 的原生功能。支持 11 种界面语言。

Dolphin 文件管理器和 Konsole 终端包含部分外观及配置适配，应用功能仍由原生 KDE 程序提供。

### 可选：Firefox 外观

Firefox 标题栏按钮属于独立的手动适配，不会自动修改浏览器。通过 `about:support` 打开 Firefox 配置文件目录，先备份原有 `chrome/userChrome.css`，再将[样式文件](../../modules/browser/firefox/userChrome.css)放入配置文件的 `chrome/` 目录。在 `about:config` 将 `toolkit.legacyUserProfileCustomizations.stylesheets` 设为 `true`，重启 Firefox。撤销时恢复原样式文件或只删除本主题添加的规则，再重启浏览器。

## 快捷键

主题会在对应组件可用时配置这些快捷键。若快捷键被其他应用占用，或相关 KDE 应用未安装，部分绑定不会生效。

| 按键 | 功能 |
| --- | --- |
| `Win (Meta)` | 开始菜单 |
| `Win + S` | 搜索 |
| `Win + A` | 快捷设置 |
| `Win + N` | 通知中心与日历 |
| `Win + V` | 剪贴板与表情选择 |
| `Win + R` | 运行 |
| `Win + L` | 锁屏 |
| `Win + Tab / Alt + Tab` | 任务视图 / 窗口切换 |
| `Win + Z` | 贴靠布局 |
| `Win + X` | 快捷链接菜单 |
| `Win + Up / Down` | 贴靠、最大化、还原或最小化 |
| `Win + D / Win + M` | 显示桌面 / 最小化所有窗口 |
| `Ctrl + Shift + Esc` | 系统监视器 |
| `PrtSc / Win + Shift + S` | 区域截图（Spectacle） |

## 安装前确认

目标环境为 KDE Plasma 6.8 和 Wayland。原生插件提供 KWin 6.6 至 6.8 的兼容路径，但编译时所用的 Plasma、KWin、Qt ABI 必须与当前系统匹配。请按发行版及 CPU 架构选择安装包。七个原生构建目标采用常规 x86_64 发行版环境，未覆盖所有衍生版、显卡或不可变系统。X11 不属于目标环境。Fedora Kinoite 等原子版不能照搬下方 DNF 命令，项目尚未验证 rpm-ostree 安装流程。

## 安装

推荐使用原生软件包。主题包含 C++ 原生插件，单独复制图标、QML 或全局主题无法提供完整功能。软件包管理器负责系统文件、依赖、升级及移除，`windows-11-kde-theme` 命令负责当前用户的桌面设置和备份。安装软件包后还需激活主题。不要将原生软件包和通用安装脚本混用。

从旧版脚本安装迁移到原生包时，先用对应旧版本卸载脚本恢复桌面并移除旧主题，再安装原生包。不要对已经激活的原生包运行旧卸载脚本。

### 1. 安装原生软件包

打开[最新发布页](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)，下载符合你系统的安装包和 `SHA256SUMS`，在下载目录打开终端，先核对文件完整性：

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

确认你下载的安装包显示 OK。校验失败就重新下载。下表为 2.0.0 的文件名示例，只执行对应发行版的一条命令。如实际发布文件名不同，以下载的文件名为准。

| 发行版 | 命令 |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

普通用户下载 `windows-11-kde-theme` 主软件包。带 `-debug` 或 `-dbgsym` 的文件用于调试，不能替代主软件包。

Debian、Ubuntu、KDE neon 三种 DEB 分开构建，不能混装。Fedora 44 和 45 的 RPM 也不能互换。缺少匹配的安装包时，按[完整安装指南](REFERENCE.md)本地构建，常规兼容发行版也可采用下面的源码脚本安装。不要强制跳过依赖检查。

### NixOS

NixOS 使用 Nix Profile 或声明式模块。通用脚本会主动拒绝在 NixOS 上运行。若选择 Nix Profile，在 Bash 中执行下面的命令，让插件使用当前系统对应的 nixpkgs 修订版本：

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

声明式安装时，在现有 Flake 中加入 `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` 输入，让它的 nixpkgs 跟随系统的 nixpkgs，并导入 `nixosModules.windows-modern`。使用 Home Manager 时导入 `homeModules.windows-modern`。在对应模块内设置：

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

按你现有的 NixOS 或 Home Manager 工作流重建系统。NixOS 系统包和 Nix Profile 安装后需激活主题，Home Manager 管理的设置由声明式配置负责，不要再混用命令式激活。NixOS 系统更新后，Nix Profile 应使用新的系统 nixpkgs 修订版本重建。详细选项见[完整指南](REFERENCE.md)。

### 备选：从源码安装

常规兼容发行版没有合适的软件包时，从正式版标签拉取源码并执行安装脚本。脚本会构建和安装相应组件，并应用主题。以普通桌面用户运行，系统组件按需请求权限。

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

浅色模式改用 `--light`。保留源码目录供卸载使用。如有组件报错，先解决报错再重试，或按下文恢复。部分组件安装成功不代表完整主题安装成功。NixOS 和不可变系统不要使用此方案。

### 2. 激活已安装的原生主题

在已经登录的 Plasma 桌面中，以普通用户执行一次以下命令，不使用 sudo。首次激活会备份原始桌面配置。

```bash
windows-11-kde-theme apply --dark
```

浅色模式使用 `--light`。如果不想重置面板布局，追加 `--no-layout-reset`。激活完成后注销并重新登录，加载原生 Plasma 和 KWin 插件。通用脚本已包含主题应用步骤，无需照搬原生包激活流程。

## 升级与日常使用

原生包升级时，先安装新的匹配版本，再执行 `upgrade` 同步当前用户的主题配置。原始备份会保留。以下命令均以普通用户执行：

| 命令 | 用途 |
| --- | --- |
| `windows-11-kde-theme upgrade` | 更新用户配置，保留面板布局和原始备份。 |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | 切换浅色或深色模式。 |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | 关闭或恢复主题管理的云母和亚克力透明效果。 |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | 查看安装版本、用户状态和插件路径。 |
| `windows-11-kde-theme deactivate` | 暂时切回 KDE Breeze，保留备份。 |
| `windows-11-kde-theme backups` | 查看保存的配置快照。 |

表中简写的子命令均需加上完整前缀 `windows-11-kde-theme`。你也能在系统设置 → 颜色中选择 Windows 11 Light 或 Windows 11 Dark。更新原生插件后注销并重新登录。声明式 NixOS 使用 `windowsModern.flavor` 和 `windowsModern.transparency.enable` 等选项，升级时更新 Flake 输入并重建。脚本安装的用户按所选正式版源码的安装流程升级，不要直接覆盖原生包。

## 故障排查

- **找不到安装包或提示依赖不足：** 核对发行版、架构、Plasma/KWin/Qt 版本和 Release 文件。使用匹配的软件源。缺少预编译包时，按安装指南对当前系统构建，不要忽略依赖检查。
- **安装后桌面没有变化：** 查看 `windows-11-kde-theme status`，以普通桌面用户激活，然后注销并重新登录。确认会话为 Wayland。如果只是任务栏布局不同，检查是否使用了 `--no-layout-reset`。
- **组件丢失、插件加载失败或升级后仍显示旧样式：** 排查原生插件 ABI 不匹配和旧版脚本与原生包混装问题。安装匹配的软件包，再执行 `windows-11-kde-theme upgrade` 并重新登录。NixOS 用户重新按当前 nixpkgs 版本构建。
- **弹窗透明、黑屏或材质显示异常：** 先运行 `windows-11-kde-theme transparency off`。仍有问题时使用 `deactivate` 或恢复原始桌面。不要删除整个 KDE 配置目录。
- **脚本安装中断：** 记录报错组件，保留源码和备份。修复报错后重试，或者使用同版本卸载脚本恢复。

反馈问题前，请在受影响的桌面会话中收集下列信息。CLI 的 status 命令适用于原生软件包安装：

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

在 [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) 中提供出错命令、完整报错、主题版本、发行版、桌面组件版本、显卡及驱动、分辨率与缩放比例、复现步骤和截图或日志。提交前删除隐私信息及凭据。无法进入桌面时，保留备份并反馈启动问题，不要直接清空 `~/.config`。

## 卸载与恢复原始桌面

原生包或 Nix Profile 安装的用户，先以普通桌面用户恢复原始配置，再移除软件包。需要选择快照时先列出备份：

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

确认恢复成功后，只执行与你安装方式相符的卸载命令：

| 发行版 | 命令 |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Nix Profile 先使用 `nix profile list` 核对实际条目名。声明式安装则移除或禁用对应模块并重建。若曾使用命令式激活，应在删除软件包前先恢复。Home Manager 管理的配置应通过声明式配置调整，不承诺自动还原其他用户设置。

若已先删除原生包，再尝试运行首次激活时保存的恢复脚本（仅在文件存在时）：

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

若通过 `install.sh` 安装，在对应版本的源码目录中执行卸载脚本，按提示恢复备份：

```bash
bash uninstall.sh all
```

如果卸载时保留了配置，或需要选择备份，再执行：

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

原生 CLI 也支持列出 `backups` 后使用 `restore BACKUP_ID` 恢复指定快照。恢复完成后注销并重新登录，确认原始桌面正常前保留备份。恢复失败或没有可用备份时，保留现有文件并提交问题反馈。

## 效果展示

| 浅色 | 深色 |
| :---: | :---: |
| ![桌面](../../docs/screenshots/desktop-light.png) | ![桌面](../../docs/screenshots/desktop.png) |
| ![开始菜单](../../docs/screenshots/start-menu-light.png) | ![开始菜单](../../docs/screenshots/start-menu.png) |
| ![搜索](../../docs/screenshots/search-light.png) | ![搜索](../../docs/screenshots/search.png) |
| ![快捷设置](../../docs/screenshots/quick-settings-light.png) | ![快捷设置](../../docs/screenshots/quick-settings.png) |
| ![通知中心与日历](../../docs/screenshots/notifications-calendar-light.png) | ![通知中心与日历](../../docs/screenshots/notifications-calendar.png) |

截图展示主题设计，实际材质受合成器、显卡和缩放比例影响。[2.0.0 发布准备基线](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) 已通过仓库健康检查及七个原生构建任务。构建通过不等同于所有环境的实机验收，NixOS 和不可变系统仍需独立验证。具体状态以发布资产及质量总账为准。

## 文档与社区

- [各发行版构建、升级及恢复指南（英文）](REFERENCE.md)
- [更新日志](../../CHANGELOG.md)
- [开发文档](../../docs/README.md)
- [项目质量总账](../../docs/PROJECT_QUALITY_LEDGER.md)
- [问题反馈](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

欢迎提交可复现的问题和改进建议。修改代码前请阅读[开发规范](../../AGENTS.md)与质量总账。

## 许可证与来源

主题代码使用 [GPL-3.0](../../LICENSE)。第三方资源及 Microsoft 的图形、字体和音频遵循各自的授权条款，见[来源与版权声明](../../ATTRIBUTION.md)和[上游声明](../UPSTREAM.md)。本项目独立维护，与 Microsoft、KDE 官方无隶属关系。
