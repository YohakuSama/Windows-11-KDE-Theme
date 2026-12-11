# Changelog

User-facing changes are grouped by release. Download availability and publication status are listed on [GitHub Releases](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases). Earlier entries summarize the available release notes; this is not an exhaustive history of every commit.

## 1.2.6 — 2026-12-11

This release focuses on shell reliability, consistent Windows 11-inspired materials, native application integration and a unified packaging workflow.

### Added

- Native package recipes and a shared installation/configuration lifecycle across NixOS, Arch, Fedora, openSUSE, Debian, Ubuntu and KDE neon.
- Search landing-page context actions for suggested items and frequently used applications, including keyboard access.

### Changed

- Standardized shell context-menu glyphs, menu spacing, tray controls and tooltip geometry.
- Preserved native KDE application identities and System Settings icons; removed intrusive application layout overrides.
- Refined Start/Search transitions, taskbar anchoring, quick settings, calendar and notification presentation.
- Shared the parent Acrylic material across in-scene Start/Search menus, including account, power and view controls, with an opaque fallback. This is an approximation of the Windows menu material.

### Fixed

- Notification queue, replacement, history, dismiss and action handling; notification-bell state updates.
- Tray overflow, removable-device popup activation, submenu placement and popup dismissal.
- Start/Search content geometry and search-entry transitions, including empty-page regressions.
- Lock-screen Escape handling, native lock-screen plugin source mapping and installation paths.
- Duplicate Quit/Close actions in ordinary taskbar menus; explicit Quit/Exit actions remain available through the advanced menu.
- Popup blur retention during close animations, light/dark appearance synchronization, configuration backup and restore paths.

### Performance

- Reused native asset and icon caches, deferred selected QML components, and replaced repeated menu-row QML compilation with reusable components.
- Reduced duplicated installer and staging logic and refined compositor hot paths.

### Compatibility and validation

- Targets Plasma 6.8 on Wayland, with native KWin 6.6–6.8 compatibility paths. Use packages built against the installed desktop stack.
- Theme-managed transparency can be disabled with `windows-11-kde-theme transparency off`.
- These notes describe source changes, not a guarantee of pixel-exact Windows rendering or measured performance gains. The final inline-menu material changes still require desktop verification, including light/dark modes and fractional scaling. Check the release assets and [quality ledger](docs/PROJECT_QUALITY_LEDGER.md) for validation status.

## [1.2.5](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v1.2.5) — 2026-12-02

### Fixed

- Input method popup corners, Konsole icons, calendar and notification behavior.
- Acrylic rendering performance and installation reliability.

## [1.2.4](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v1.2.4) — 2026-12-01

### Fixed

- Shutdown, restart and logout confirmation contrast and Plasma color-set handling.

## [1.2.3](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v1.2.3) — 2026-12-01

### Fixed

- Notification layout, desktop toast presentation and Start menu application refresh.
