<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">KDE Plasma에서 Windows 11 26H2 데스크톱 경험을 재현합니다.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · **한국어** · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram%20%EA%B7%B8%EB%A3%B9%20%EC%B0%B8%EC%97%AC-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram 그룹 참여" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">문제 신고</a>
</p>

## 스크린샷

| 밝게 | 어둡게 |
| :---: | :---: |
| ![바탕 화면 · 밝게](../../docs/screenshots/desktop-light.png) | ![바탕 화면 · 어둡게](../../docs/screenshots/desktop.png) |
| ![시작 메뉴 · 밝게](../../docs/screenshots/start-menu-light.png) | ![시작 메뉴 · 어둡게](../../docs/screenshots/start-menu.png) |
| ![검색 · 밝게](../../docs/screenshots/search-light.png) | ![검색 · 어둡게](../../docs/screenshots/search.png) |
| ![빠른 설정 · 밝게](../../docs/screenshots/quick-settings-light.png) | ![빠른 설정 · 어둡게](../../docs/screenshots/quick-settings.png) |
| ![알림 · 밝게](../../docs/screenshots/notifications-calendar-light.png) | ![알림 · 어둡게](../../docs/screenshots/notifications-calendar.png) |

## 기능

- 시작 메뉴, 검색, 작업 표시줄, 시스템 트레이
- 빠른 설정, 알림 센터, 달력
- 작업 보기, 창 전환, 잠금 화면, 바탕 화면 상황에 맞는 메뉴
- Mica와 Acrylic 효과, 둥근 모서리, 동적 강조색
- 밝은·어두운 테마, 아이콘, 커서, 글꼴, 시스템 소리
- 11개 인터페이스 언어

## 설치

**시스템 환경:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### 네이티브 패키지 (`windows-11-kde-theme`)

[최신 릴리스](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) 또는 소스에서 통합 패키지 `windows-11-kde-theme`(라이트 및 다크 모드 포함)를 설치합니다.

- **NixOS:** [Nix Profile / Flake / 설치 프로그램](REFERENCE.md#nixos)
- **Arch Linux:** [네이티브 패키지 빌드](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

설치 후 일반 데스크톱 사용자로(`sudo` 없이) 테마 활성화, 모드 전환, 업그레이드 동기화 및 복원을 실행합니다.

```bash
windows-11-kde-theme apply --dark     # 또는 --light (기존 설정 자동 백업)
windows-11-kde-theme upgrade          # 패키지 업데이트 후 사용자 오버레이 동기화
windows-11-kde-theme restore          # 원래 KDE 데스크톱 설정 복원
```

시스템 설정 → 색상 → Windows 11 Light / Windows 11 Dark에서 모드를 전환합니다. 두 모드는 모두 전체 패키지에 포함됩니다. 네이티브 패키지는 해당 릴리스 파일이 게시되면 다운로드할 수 있습니다.

### 범용 설치 스크립트 (기타 호환 배포판)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # 제거: bash uninstall.sh all
```

[전체 설치·업그레이드·제거 및 단축키 가이드 (영어)](REFERENCE.md)

## 문서

[개발 문서 (영어)](../../docs/README.md)

테마 코드 라이선스: [GPL-3.0](../../LICENSE) · [외부 저작권 표시](../../ATTRIBUTION.md)

[변경 기록](../../CHANGELOG.md)
