<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">以 KDE 原生服務為基礎，為 Plasma 帶來 Windows 11 26H2 風格的完整桌面體驗。</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">下載</a> ·
  <a href="#安裝">安裝</a> ·
  <a href="#疑難排解">疑難排解</a> ·
  <a href="../../CHANGELOG.md">版本更新記錄</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">回報問題</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-%E5%8A%A0%E5%85%A5%20%E4%BA%A4%E6%B5%81%E7%BE%A4%E7%B5%84-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="加入 Telegram 交流群組" /></a>
</p>

![桌面](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma 整合桌面元件、原生外掛程式及視覺資源，並沿用 KDE 與 KWin 的系統功能。2.0.0 統一各發行版的套件建置與發佈流程。單一套件包含淺色及深色外觀，不必分開安裝。

## 內含功能

- **開始功能表與搜尋：** 釘選項目、推薦項目、所有應用程式、應用程式與檔案搜尋、帳戶及電源選單、右鍵操作。
- **工作列：** 應用程式釘選、視窗群組、縮圖預覽、進度及徽章、媒體控制、捷徑清單、工作檢視及顯示桌面。
- **系統匣與快速設定：** 隱藏圖示、Wi-Fi、藍牙、音量、麥克風、亮度、電池、媒體、輸入法及卸除式裝置，沿用 KDE 原生服務。
- **通知與行事曆：** 桌面通知、通知記錄與動作、通知鈴鐺、行事曆、時區、勿擾及專注工作階段。
- **桌面工具：** 剪貼簿歷程記錄、表情符號選擇器、執行對話框及桌面右鍵選單。
- **視窗管理：** Alt+Tab、貼齊版面配置及快捷鍵、視窗裝飾、圓角、陰影、音量與亮度畫面顯示（OSD）。
- **統一外觀：** Plasma 與 Qt/Kvantum 樣式、深淺色配色、依桌布變更的輔色、雲母及壓克力風格材質、系統操作圖示、桌布、游標、字型及音效。保留應用程式與 KDE 系統設定的原生圖示，只對受支援的 GTK 標題列按鈕進行有限的外觀調整。
- **工作階段：** 鎖定畫面、全域主題的登入與啟動畫面資源。登入管理員及開機動畫需要各自的安裝方式；NixOS 的 Plymouth 為選用項目。
- **原生整合：** Windows 風格快捷鍵，並保留 KDE 的應用程式啟動、網路、通知、媒體及裝置管理服務。介面支援 11 種語言。

Dolphin 檔案管理員與 Konsole 終端機也有部分外觀及設定調整，應用程式功能仍由 KDE 原生程式提供。

### 選用：Firefox 外觀

Firefox 標題列按鈕為獨立的手動調整項目，不會自動修改瀏覽器。在 `about:support` 開啟 Firefox 設定檔目錄，先備份原有 `chrome/userChrome.css`，將[樣式檔](../../modules/browser/firefox/userChrome.css)放入設定檔的 `chrome/` 目錄。在 `about:config` 將 `toolkit.legacyUserProfileCustomizations.stylesheets` 設為 `true`，重新啟動 Firefox。復原時還原原樣式檔或僅移除本主題新增的規則，再重新啟動。

## 快捷鍵

對應元件可用時，主題會設定下列快捷鍵。若按鍵已被其他程式使用，或缺少相關 KDE 應用程式，部分設定不會生效。

| 按鍵 | 功能 |
| --- | --- |
| `Win (Meta)` | 開始功能表 |
| `Win + S` | 搜尋 |
| `Win + A` | 快速設定 |
| `Win + N` | 通知與行事曆 |
| `Win + V` | 剪貼簿與表情符號 |
| `Win + R` | 執行 |
| `Win + L` | 鎖定畫面 |
| `Win + Tab / Alt + Tab` | 工作檢視 / 切換視窗 |
| `Win + Z` | 貼齊版面配置 |
| `Win + X` | 快速連結選單 |
| `Win + Up / Down` | 貼齊、最大化、還原或最小化 |
| `Win + D / Win + M` | 顯示桌面 / 最小化所有視窗 |
| `Ctrl + Shift + Esc` | 系統監視器 |
| `PrtSc / Win + Shift + S` | 區域擷取（Spectacle） |

## 安裝需求

建議使用 KDE Plasma 6.8、Wayland 工作階段。原生外掛提供 KWin 6.6 至 6.8 的相容路徑，編譯時的 Plasma、KWin 與 Qt ABI 必須符合目前系統。請選擇正確的發行版及處理器架構。七項原生建置以一般 x86_64 發行版為目標，並未驗證所有衍生版、顯示卡或不可變系統。X11 不在目標範圍。Fedora Kinoite 等原子化系統不能直接套用下列 DNF 指令，rpm-ostree 安裝尚未驗證。

## 安裝

優先使用原生套件。主題除了圖示與外觀，也包含編譯後的 Plasma/KWin 外掛程式。套件管理員負責系統檔案、相依性、更新及移除；`windows-11-kde-theme` 負責個人的桌面設定與備份。套件裝好後仍須啟用主題。請勿同時使用原生套件與通用安裝指令碼。

若要從舊版指令碼安裝遷移至原生套件，先使用原版本的解除安裝指令碼復原桌面及移除主題，再安裝套件。不要對已啟用的原生套件執行舊版移除指令碼。

### 1. 安裝原生套件

從[最新發佈頁面](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)下載適合系統的套件及 `SHA256SUMS`。在下載目錄開啟終端機，檢查檔案完整性：

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

確認下載的套件顯示 OK。若檢查碼不符，請重新下載。以下是 2.0.0 的檔名範例，只執行對應發行版的指令；實際檔名以發佈頁面為準。

| 發行版 | 指令 |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

一般安裝請選擇 `windows-11-kde-theme` 主套件。帶有 `-debug` 或 `-dbgsym` 的檔案是除錯符號套件，不能取代主套件。

Debian、Ubuntu、KDE neon 的 DEB 是各自建置的套件，不能互換；Fedora 44 與 45 亦同。若沒有合適的套件，請依[完整安裝指南](REFERENCE.md)在本機建置。一般相容發行版亦可使用下列原始碼安裝方式。勿略過相依性檢查。

### NixOS

NixOS 請使用 Nix Profile 或宣告式模組，通用安裝指令碼會拒絕在 NixOS 執行。使用 Nix Profile 時，在 Bash 執行以下指令，使外掛程式依目前系統的 nixpkgs 修訂版本建置：

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

採用宣告式設定時，將 `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` 加入現有 Flake 的輸入，讓其 nixpkgs 跟隨系統版本。匯入 `nixosModules.windows-modern`，或在 Home Manager 匯入 `homeModules.windows-modern`，並於對應模組設定：

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

依原有的 NixOS 或 Home Manager 流程重建。NixOS 系統套件及 Nix Profile 安裝後須啟用主題；Home Manager 管理的設定則應由宣告式設定控制，請勿混用命令式啟用。系統升級後，以目前的 nixpkgs 修訂版本重建 Profile 套件。詳細選項見[完整指南](REFERENCE.md)。

### 替代方式：從原始碼安裝

一般相容發行版缺少適用的套件時，請取得正式版標籤的原始碼。指令碼負責建置、安裝及套用主題。使用一般桌面帳號執行，系統元件才依需要要求管理員權限。

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

淺色模式請改用 `--light`。保留原始碼目錄，以便後續移除。若任何元件安裝失敗，先排除錯誤再重試，或依下方步驟復原。不要將部分安裝視為完成。NixOS 及不可變系統不適用此方式。

### 2. 啟用原生套件安裝的主題

在已登入的 Plasma 工作階段中，以一般使用者身分執行下列指令，不要使用 sudo。首次啟用時會備份原本的桌面設定。

```bash
windows-11-kde-theme apply --dark
```

淺色模式使用 `--light`；若要保留原有面板配置，加入 `--no-layout-reset`。完成後登出並重新登入，讓 Plasma 與 KWin 載入外掛。通用指令碼已包含套用主題的步驟。

## 更新與日常操作

使用原生套件時，先透過套件管理員安裝適用的新版本，再執行 `upgrade` 同步個人設定，原始備份會保留。下列指令均以一般使用者執行：

| 指令 | 用途 |
| --- | --- |
| `windows-11-kde-theme upgrade` | 同步更新後的設定，保留面板配置及原始備份。 |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | 切換淺色或深色外觀。 |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | 關閉或重新啟用主題的雲母與壓克力透明效果。 |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | 檢視安裝版本、設定狀態及外掛路徑。 |
| `windows-11-kde-theme deactivate` | 暫時切回 Breeze，保留備份。 |
| `windows-11-kde-theme backups` | 列出桌面設定快照。 |

表中省略的指令前綴均為 `windows-11-kde-theme`。也可在系統設定 → 色彩中選擇 Windows 11 Light/Dark。原生外掛更新後請登出再登入。宣告式 NixOS 使用 `windowsModern.flavor`、`windowsModern.transparency.enable` 等選項；更新 Flake 輸入後重建。以指令碼安裝的使用者請沿用選定版本的指令碼安裝方式，勿疊裝原生套件。

## 疑難排解

- **找不到套件或相依性錯誤：** 檢查發行版、架構及 Plasma/KWin/Qt 版本，使用相符的套件來源。若無相容的預編譯套件，依指南在本機建置。勿停用相依性檢查。
- **安裝後外觀沒有改變：** 執行 `windows-11-kde-theme status`，在桌面帳號下啟用主題並重新登入。確認工作階段為 Wayland。若只有面板配置不同，檢查是否使用了 `--no-layout-reset`。
- **元件遺失、外掛載入失敗或更新後仍是舊外觀：** 檢查 ABI 是否相符、是否混裝舊指令碼及原生套件。安裝相容套件後執行 `windows-11-kde-theme upgrade` 並重新登入。NixOS 請按目前 nixpkgs 修訂版本重建。
- **彈出視窗透明、黑畫面或材質異常：** 先執行 `windows-11-kde-theme transparency off`。若仍有問題，使用 `deactivate` 或復原原本的桌面。不要刪除整個 KDE 設定目錄。
- **指令碼安裝中斷：** 記下失敗的元件，保留原始碼及備份。排除錯誤後重試，或使用相同版本的解除安裝指令碼。

回報前請在發生問題的桌面工作階段中收集下列資訊（status 指令適用於原生套件安裝）：

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

透過 [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) 提供失敗指令及錯誤訊息、主題版本、發行版、桌面版本、顯示卡與驅動程式、解析度與縮放比例、重現步驟及畫面擷圖或記錄。先移除私人資訊及憑證。若無法進入桌面，請保留備份並回報啟動問題，不要清空 `~/.config`。

## 解除安裝與復原桌面

原生套件及 Nix Profile 的使用者，請在 CLI 尚可使用時，以桌面帳號先復原原始設定。若需要選擇快照，先列出備份：

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

確認復原成功後，執行與安裝方式相符的移除指令：

| 發行版 | 指令 |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Nix Profile 請先用 `nix profile list` 確認項目名稱。宣告式安裝請移除或停用設定中的模組並重建。若曾命令式啟用主題，先復原再移除套件。Home Manager 管理的設定請透過宣告式設定調整。

若已先移除原生套件，且啟用時建立了復原指令碼，可嘗試執行：

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

若原先使用 `install.sh`，請在同版本的原始碼目錄中執行解除安裝指令碼，依提示復原備份：

```bash
bash uninstall.sh all
```

若解除安裝時保留了備份，或須指定快照：

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

原生 CLI 也支援列出 `backups` 後執行 `restore BACKUP_ID`。復原後登出再登入，確認原始桌面正常前保留備份。若復原失敗或沒有可用備份，保留現有檔案並回報問題。

## 畫面展示

| 淺色 | 深色 |
| :---: | :---: |
| ![桌面](../../docs/screenshots/desktop-light.png) | ![桌面](../../docs/screenshots/desktop.png) |
| ![開始功能表](../../docs/screenshots/start-menu-light.png) | ![開始功能表](../../docs/screenshots/start-menu.png) |
| ![搜尋](../../docs/screenshots/search-light.png) | ![搜尋](../../docs/screenshots/search.png) |
| ![快速設定](../../docs/screenshots/quick-settings-light.png) | ![快速設定](../../docs/screenshots/quick-settings.png) |
| ![通知與行事曆](../../docs/screenshots/notifications-calendar-light.png) | ![通知與行事曆](../../docs/screenshots/notifications-calendar.png) |

畫面擷圖用於呈現設計；實際效果視合成器、顯示卡與縮放比例而異。[2.0.0 發佈準備基線](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) 通過健康檢查與七項原生套件建置，並不代表所有桌面環境均已完成實機驗收。NixOS 及不可變系統仍須個別驗證。

## 文件與社群

- [各發行版建置、更新及復原指南（英文）](REFERENCE.md)
- [版本更新記錄](../../CHANGELOG.md)
- [開發文件](../../docs/README.md)
- [專案品質記錄](../../docs/PROJECT_QUALITY_LEDGER.md)
- [回報問題](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

歡迎回報可重現的問題及提出改善建議。修改程式碼前請閱讀[開發規範](../../AGENTS.md)與品質記錄。

## 授權與來源

主題程式碼依 [GPL-3.0](../../LICENSE) 發佈。第三方資源與 Microsoft 圖像、字型及音訊遵循各自的授權，詳見[著作權與來源聲明](../../ATTRIBUTION.md)及[上游聲明](../UPSTREAM.md)。本專案獨立維護，與 Microsoft 或 KDE 官方無隸屬關係。
