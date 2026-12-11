<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">KDE Plasma で Windows 11 26H2 のデスクトップ体験を再現。</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · **日本語** · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram%20%E3%82%B0%E3%83%AB%E3%83%BC%E3%83%97%E3%81%AB%E5%8F%82%E5%8A%A0-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram グループに参加" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">不具合を報告</a>
</p>

## スクリーンショット

| ライト | ダーク |
| :---: | :---: |
| ![デスクトップ · ライト](../../docs/screenshots/desktop-light.png) | ![デスクトップ · ダーク](../../docs/screenshots/desktop.png) |
| ![スタートメニュー · ライト](../../docs/screenshots/start-menu-light.png) | ![スタートメニュー · ダーク](../../docs/screenshots/start-menu.png) |
| ![検索 · ライト](../../docs/screenshots/search-light.png) | ![検索 · ダーク](../../docs/screenshots/search.png) |
| ![クイック設定 · ライト](../../docs/screenshots/quick-settings-light.png) | ![クイック設定 · ダーク](../../docs/screenshots/quick-settings.png) |
| ![通知 · ライト](../../docs/screenshots/notifications-calendar-light.png) | ![通知 · ダーク](../../docs/screenshots/notifications-calendar.png) |

## 機能

- スタートメニュー、検索、タスクバー、システムトレイ
- クイック設定、通知センター、カレンダー
- タスクビュー、ウィンドウ切り替え、ロック画面、デスクトップのコンテキストメニュー
- Mica と Acrylic、角丸、動的アクセントカラー
- ライト・ダークテーマ、アイコン、カーソル、フォント、システムサウンド
- 11 言語のインターフェース

## インストール

**動作環境:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### ネイティブパッケージ (`windows-11-kde-theme`)

[最新リリース](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)またはソースから統合パッケージ `windows-11-kde-theme`（ライト・ダーク両モード同梱）をインストールします。

- **NixOS:** [Nix Profile / Flake / インストーラー](REFERENCE.md#nixos)
- **Arch Linux:** [ネイティブパッケージのビルド](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

その後、通常のデスクトップユーザーとして（`sudo` を使わずに）有効化・モード切替・更新・復元を実行します。

```bash
windows-11-kde-theme apply --dark     # または --light（元の設定を自動バックアップ）
windows-11-kde-theme upgrade          # パッケージ更新後のユーザー設定同期
windows-11-kde-theme restore          # 元の KDE デスクトップ設定を復元
```

モードの切り替えは、システム設定 → 色 → Windows 11 Light / Windows 11 Dark で行います。完全版パッケージには両方のモードが含まれます。ネイティブパッケージは、対応するリリースファイルが公開され次第ダウンロードできます。

### 汎用インストーラー（その他の互換ディストリビューション）

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # アンインストール: bash uninstall.sh all
```

[インストール・更新・削除・ショートカット完全ガイド（英語）](REFERENCE.md)

## ドキュメント

[開発ドキュメント（英語）](../../docs/README.md)

テーマコードのライセンス： [GPL-3.0](../../LICENSE) · [第三者の著作権表示](../../ATTRIBUTION.md)

[変更履歴](../../CHANGELOG.md)
