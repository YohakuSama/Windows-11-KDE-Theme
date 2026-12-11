<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">KDE のネイティブ機能を活かし、Windows 11 26H2 に着想を得たデスクトップ体験を Plasma に。</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · **日本語** · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">ダウンロード</a> ·
  <a href="#インストール">インストール</a> ·
  <a href="#トラブルシューティング">トラブルシューティング</a> ·
  <a href="../../CHANGELOG.md">変更履歴</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">不具合の報告</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-%E3%82%B0%E3%83%AB%E3%83%BC%E3%83%97%E3%81%AB%E5%8F%82%E5%8A%A0-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram グループに参加" /></a>
</p>

![デスクトップ](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma は、外観だけでなくデスクトップの各種コンポーネントやネイティブプラグインを統合したテーマです。アプリケーションやシステム機能は引き続き KDE と KWin が提供します。2.0.0 では各ディストリビューション向けのパッケージ作成・公開手順を統一しました。ライトとダークの両モードが一つのパッケージに含まれます。

## 主な機能

- **スタートメニューと検索：** ピン留め、 おすすめ、すべてのアプリ、アプリ・ファイル検索、アカウント・電源メニュー、コンテキスト操作。
- **タスクバー：** アプリのピン留め、実行状態、ウィンドウのグループ化、プレビュー、進行状況、バッジ、メディア操作、ジャンプリスト、タスクビュー、デスクトップの表示。
- **システムトレイとクイック設定：** 隠れているアイコン、Wi-Fi、Bluetooth、音量、マイク、明るさ、バッテリー、メディア、入力方式、リムーバブルデバイス。KDE の既存サービスを利用します。
- **通知とカレンダー：** デスクトップ通知、通知履歴と操作、通知インジケーター、カレンダー、タイムゾーン、応答不可モード、集中セッション。
- **デスクトップツール：** クリップボード履歴、絵文字ピッカー、「ファイル名を指定して実行」、デスクトップの右クリックメニュー。
- **ウィンドウ管理：** Alt+Tab、スナップレイアウトとショートカット、ウィンドウ装飾、角丸、影、音量・明るさの OSD。
- **外観：** Plasma と Qt/Kvantum の統一されたスタイル、ライト・ダーク配色、壁紙に応じたアクセントカラー、Mica・Acrylic 風の質感、システム操作用グリフ、壁紙、カーソル、フォント、効果音。アプリや KDE システム設定の固有のアイコンは維持し、対応する GTK タイトルバーのボタンのみ限定的に調整します。
- **セッション：** KDE のネイティブロック画面と認証後の KSplash ウェルカムアニメーション。ディストリビューションのログインマネージャー、起動アニメーション、ブラウザープロファイルは変更しません。
- **統合機能：** Windows 風のキーボードショートカット。アプリ起動、ネットワーク、メディア、通知、デバイス操作には KDE の機能を使用します。インターフェースは11言語に対応します。

Dolphin と Konsole の一部の外観設定もテーマに合わせて調整します。各アプリの機能は KDE 本来のものです。

## キーボードショートカット

対応するコンポーネントが利用できる場合、次のショートカットが設定されます。既存の割り当てとの競合や KDE アプリの不足により設定できない場合があります。

| キー | 操作 |
| --- | --- |
| `Win (Meta)` | スタートメニュー |
| `Win + S` | 検索 |
| `Win + A` | クイック設定 |
| `Win + N` | 通知とカレンダー |
| `Win + V` | クリップボードと絵文字 |
| `Win + R` | ファイル名を指定して実行 |
| `Win + L` | ロック画面 |
| `Win + Tab / Alt + Tab` | タスクビュー／ウィンドウ切り替え |
| `Win + Z` | スナップレイアウト |
| `Win + X` | クイックリンクメニュー |
| `Win + Up / Down` | スナップ、最大化、元に戻す、最小化 |
| `Win + D / Win + M` | デスクトップの表示／すべてのウィンドウを最小化 |
| `Ctrl + Shift + Esc` | システムモニター |
| `PrtSc / Win + Shift + S` | 範囲指定スクリーンショット（Spectacle） |

## 動作環境

対象は Wayland セッションの KDE Plasma 6.8 です。ネイティブプラグインには KWin 6.6〜6.8 との互換処理がありますが、ビルド時と実行時の Plasma、KWin、Qt の ABI が一致している必要があります。ディストリビューションと CPU アーキテクチャに合ったパッケージを選んでください。CI の7種類のビルドは一般的な x86_64 ディストリビューションが対象であり、すべての派生環境、GPU、イミュータブル環境での動作を保証するものではありません。X11 は対象外です。Fedora Kinoite などのアトミック環境に以下の通常版 DNF の手順は適用できません。rpm-ostree での導入は未検証です。

## インストール

原則としてネイティブパッケージを推奨します。このテーマには画像や配色に加えて、コンパイル済みの Plasma/KWin プラグインが含まれます。パッケージマネージャーはシステムファイルと依存関係、更新、削除を管理し、`windows-11-kde-theme` はユーザーの設定とバックアップを管理します。パッケージの導入だけではテーマは有効になりません。パッケージ版と汎用スクリプト版を重ねて導入しないでください。

旧スクリプト版からパッケージ版に移行する際は、旧バージョンのアンインストーラーで元の設定を復元してテーマを削除した後、パッケージを導入します。有効なパッケージ版に対して旧アンインストーラーを実行しないでください。

### 1. ネイティブパッケージを導入する

[最新リリース](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest)から環境に合うパッケージと `SHA256SUMS` をダウンロードします。保存先で端末を開き、ファイルを確認してください。

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

対象パッケージが OK と表示されることを確認してください。チェックサムが異なる場合は再ダウンロードします。以下は 2.0.0 のファイル名の例です。実際に公開されているファイル名が異なる場合は読み替え、該当する環境のコマンドだけを実行します。

| ディストリビューション | コマンド |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

通常の導入ではメインパッケージ `windows-11-kde-theme` を選択してください。`-debug` や `-dbgsym` のファイルはデバッグ用シンボルであり、メインパッケージの代わりにはなりません。

Debian、Ubuntu、KDE neon 用の DEB はそれぞれ別物です。Fedora 44 と 45 の RPM も互換とは限りません。適切なパッケージが公開されていない場合は[詳細ガイド](REFERENCE.md)に従ってビルドするか、対応する通常のディストリビューションでソースから導入してください。依存関係の確認を無効にしないでください。

### NixOS

NixOS では Nix Profile または宣言的モジュールを使います。汎用インストーラーは NixOS では動作しないようになっています。ユーザープロファイルで導入する場合は Bash で次を実行し、現在のシステムの nixpkgs リビジョンに合わせてビルドします。

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

宣言的に導入するには、既存の Flake に `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` を入力として追加し、その nixpkgs をシステム側の nixpkgs に追従させます。`nixosModules.windows-modern`、Home Manager なら `homeModules.windows-modern` をインポートし、該当モジュールで設定します。

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

普段の手順で NixOS または Home Manager を再構築します。NixOS のシステムパッケージと Nix Profile ではユーザーによる有効化が必要です。Home Manager が管理する設定には命令型の有効化を併用しないでください。システム更新後は最新のシステムの nixpkgs に合わせてプロファイルを再ビルドします。詳細は[ガイド](REFERENCE.md)を参照してください。

### 代替手段：ソースからインストール

対応する通常のディストリビューションで適切なパッケージがない場合は、安定版タグのソースを取得します。スクリプトが各コンポーネントのビルド、導入、テーマの適用を行います。普段のデスクトップユーザーで実行し、必要なシステム操作だけ権限を許可します。

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

ライトモードは `--light` を指定します。アンインストールに備えてソースディレクトリを残してください。コンポーネントの導入に失敗した場合は原因を解消してから再実行するか、バックアップから復元します。一部のみの導入を成功とみなさないでください。NixOS やイミュータブルシステムにはこの手順を使用しません。

### 2. パッケージ導入後にテーマを有効化

Plasma にログインした状態で、通常のユーザーとして次を一度実行します。sudo は使用しません。初回有効化時に元のデスクトップ設定がバックアップされます。

```bash
windows-11-kde-theme apply --dark
```

ライトモードには `--light` を使用します。既存のパネルを維持するには `--no-layout-reset` を追加します。プラグインを読み込ませるため、一度ログアウトして再ログインしてください。ソース版のインストーラーはテーマの適用まで行います。

## 更新と日常の操作

パッケージ版では先に環境に合う新しいパッケージを導入し、`upgrade` でユーザー設定を同期します。元のバックアップは維持されます。以下は sudo なしで実行します。

| コマンド | 操作内容 |
| --- | --- |
| `windows-11-kde-theme upgrade` | パッケージ更新後の同期。レイアウトと元のバックアップを保持。 |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | ライト／ダークの切り替え。 |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | テーマの Mica・Acrylic 風透過効果の無効化／有効化。 |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | 導入バージョン、ユーザー設定の状態、プラグインパスを確認。 |
| `windows-11-kde-theme deactivate` | バックアップを残して一時的に Breeze に戻す。 |
| `windows-11-kde-theme backups` | 設定のスナップショットを一覧表示。 |

省略したサブコマンドも先頭に `windows-11-kde-theme` を付けます。システム設定 → 色から Windows 11 Light/Dark を選択することもできます。ネイティブプラグインの更新後は再ログインしてください。宣言的 NixOS では `windowsModern.flavor`、`windowsModern.transparency.enable` などを設定し、Flake 入力を更新して再構築します。スクリプト版は目的のバージョンの導入手順に従い、パッケージ版を上書きしないでください。

## トラブルシューティング

- **パッケージが見つからない／依存関係のエラー：** ディストリビューション、アーキテクチャ、Plasma/KWin/Qt のバージョン、ファイル名を確認します。対応するリポジトリを使用し、必要なら現環境でビルドしてください。依存関係の確認を無効にしないでください。
- **導入後も外観が変わらない：** `windows-11-kde-theme status` で確認し、デスクトップユーザーとして有効化して再ログインします。Wayland であることを確認します。パネル配置だけが変わらない場合は `--no-layout-reset` の指定を確認してください。
- **コンポーネントが欠けている、プラグインが読み込めない、更新前の表示が残る：** ABI の不一致や旧スクリプト版との混在を確認します。対応パッケージを導入し、`windows-11-kde-theme upgrade` を実行して再ログインしてください。NixOS は稼働中の nixpkgs に合わせてビルドします。
- **ポップアップが黒い、透過表示がおかしい：** `windows-11-kde-theme transparency off` を試してください。解消しない場合は `deactivate` または復元を利用します。KDE の設定ディレクトリ全体を削除しないでください。
- **スクリプトが途中で失敗：** エラーが出たコンポーネントを記録し、ソースとバックアップを保持します。原因を解消してから再実行するか、同じバージョンのアンインストーラーを使用します。

不具合報告のため、問題が発生したデスクトップセッションで次の情報を収集してください（status はパッケージ版向けです）。

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

[GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) に失敗したコマンドとエラー、テーマのバージョン、ディストリビューション、デスクトップのバージョン、GPU とドライバー、解像度とスケール、再現手順、スクリーンショットやログを添えて報告してください。個人情報や認証情報は除去します。ログインできない場合もバックアップを保持し、`~/.config` を消去せず起動時の問題を報告してください。

## アンインストールと設定の復元

ネイティブパッケージまたは命令型 Nix Profile の場合は、CLI が利用できるうちに通常のユーザーで元の設定を復元してください。必要に応じて先にバックアップ一覧を確認します。

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

復元が成功してから、導入方式に対応した削除コマンドだけを実行します。

| ディストリビューション | コマンド |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Nix Profile では `nix profile list` で実際のエントリー名を確認してください。宣言的導入は構成からモジュールを無効化・削除して再構築します。CLI で有効化した場合はパッケージ削除前に復元します。Home Manager の管理対象はその設定ファイルで変更してください。

先にパッケージを削除した場合は、有効化時に保存された復元スクリプトが残っていれば試してください。

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

`install.sh` で導入した場合は、同じバージョンのソースディレクトリでアンインストーラーを実行し、復元の確認に従います。

```bash
bash uninstall.sh all
```

バックアップを残した場合や別のスナップショットを選ぶ場合は次を実行します。

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

ネイティブ CLI は `backups` で確認した ID を `restore BACKUP_ID` に指定できます。復元後に再ログインし、元のデスクトップが正常に動作するまでバックアップを残してください。復元に失敗した場合やバックアップがない場合は、現在のファイルを保持して報告します。

### 旧オプション機能からの移行

以前の改変版 PLM を導入していた場合は、[復元ガイド](REFERENCE.md#legacy-component-recovery)に従い、ディストリビューションの純正パッケージへ戻してください。このソースに移行する前に Nix の設定から `windowsModern.login.enable` と `windowsModern.boot.plymouth.enable` を削除し、元の Plymouth 設定に戻します。旧 Firefox スタイルシートを手動で追加していた場合は、`chrome/userChrome.css` のバックアップを復元するか、追加したルールだけを削除し、Firefox を再起動してください。通常のテーマ有効化・アンインストールではこれらのシステム機能やブラウザープロファイルは変更されません。

## スクリーンショット

| ライト | ダーク |
| :---: | :---: |
| ![デスクトップ](../../docs/screenshots/desktop-light.png) | ![デスクトップ](../../docs/screenshots/desktop.png) |
| ![スタートメニュー](../../docs/screenshots/start-menu-light.png) | ![スタートメニュー](../../docs/screenshots/start-menu.png) |
| ![検索](../../docs/screenshots/search-light.png) | ![検索](../../docs/screenshots/search.png) |
| ![クイック設定](../../docs/screenshots/quick-settings-light.png) | ![クイック設定](../../docs/screenshots/quick-settings.png) |
| ![通知とカレンダー](../../docs/screenshots/notifications-calendar-light.png) | ![通知とカレンダー](../../docs/screenshots/notifications-calendar.png) |

画像は外観の例です。描画はコンポジター、GPU、画面のスケーリング設定に依存します。[2.0.0 のリリース準備ビルド](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) ではリポジトリの健全性チェックと7種類のパッケージビルドが成功しました。すべての実機環境や NixOS、アトミックシステムでの動作検証を意味するものではありません。

## ドキュメントとコミュニティ

- [ビルド・導入・復元の詳細ガイド（英語）](REFERENCE.md)
- [変更履歴](../../CHANGELOG.md)
- [開発者向けドキュメント](../../docs/README.md)
- [品質管理記録](../../docs/PROJECT_QUALITY_LEDGER.md)
- [不具合の報告](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

不具合報告や改善への協力を歓迎します。コードの変更前に[開発ガイドライン](../../AGENTS.md)と品質管理記録を確認してください。

## ライセンスとクレジット

テーマのコードは [GPL-3.0](../../LICENSE) で公開しています。第三者の素材、Microsoft の画像・フォント・音声にはそれぞれの利用条件が適用されます。[クレジットと出典](../../ATTRIBUTION.md)、[上流プロジェクトの表記](../UPSTREAM.md)を参照してください。本プロジェクトは Microsoft および KDE 公式とは独立しています。
