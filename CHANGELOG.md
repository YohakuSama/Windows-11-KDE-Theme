# Changelog

User-facing changes are grouped by release. Download availability and publication status are listed on [GitHub Releases](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases). Earlier entries summarize the available release notes; this is not an exhaustive history of every commit.

## [2.0.1](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v2.0.1) - 2026-12-25

Version 2.0.1 eliminates Qt QML private ABI lock-in across minor Qt updates, preserves intact Nix KPackage directory layouts, fixes dynamic Icon Tasks context-menu backend resolution, and retires obsolete optional display-manager/boot/browser integrations.

### Fixed

- Disable build-time `qmlcachegen` AOT C++ compilation in `org.kde.windowsmodern.systemtray` and `org.kde.windowsmodern.icontasks` so compiled plugins bind solely to public `Qt_6` / `Qt_6.<minor>` symbols instead of `libQt6Qml.so.6(Qt_6.*_PRIVATE_API)` ([#7](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues/7)).
- Add an ELF `Qt_*_PRIVATE_API` symbol-version verification gate to `packaging/stage-install.py`, refresh Fedora build containers against `updates` before building native RPMs ([#7](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues/7)), and bootstrap KDE neon DEB builds directly from `ubuntu:24.04` + verified `archive.neon.kde.org/user` APT metadata to avoid `invent.kde.org` container-registry 403 blocks on GitHub Actions runners.
- Preserve intact `share/plasma` and `share/kwin` KPackage directory structures in the combined Nix suite and resolve `tasksRoot.backend` directly in Icon Tasks context menus ([#6](https://github.com/YohakuSama/Windows-11-KDE-Theme/pull/6)).
- Align all component, package and source-tarball metadata with the 2.0.1 release.

### Removed

- Retire the optional patched Plasma Login Manager and its submodule, Plymouth boot theme and Firefox-specific stylesheet. Keep the distribution's display manager, early-boot appearance and browser configuration under their native ownership.
- Remove the retired installation commands, Nix outputs/options, generated source mappings and active documentation references.
- Remove the unreferenced standalone applet log-check script and obsolete archive rules. Exclude desktop-menu regression tests from Git source archives, consistent with the native source tarball; retain all five regression-test source files in Git.

### Preserved

- Native KDE session locking and authentication, KSplash welcome animation, shared visual controls, KWin window compatibility and the full desktop theme.
- A separate, explicit recovery procedure for older PLM installations. The published v2.0.0 tag and packages are unchanged.

See the [legacy component recovery guide](docs/readme/REFERENCE.md#legacy-component-recovery) before migrating a system that used an old optional component. · [Full comparison](https://github.com/YohakuSama/Windows-11-KDE-Theme/compare/v2.0.0...v2.0.1)

## [2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v2.0.0) - 2026-12-11

Version 2.0.0 completes the unified packaging transition begun in 1.2.6. The focus is a reproducible release pipeline and consistent installation across distributions. The existing Windows 11-inspired desktop, native KDE integration and theme configuration lifecycle are retained.

### Highlights

- A single version across the global theme, Plasma applets, KWin plugins and native packages.
- Seven native-package build targets passed on the release preparation baseline: Fedora 44, Fedora 45, Arch Linux, openSUSE Tumbleweed, Debian, Ubuntu and KDE neon.
- Distribution-specific DEB assets and an integrity-checked release asset collection.

### Changes

- Align global theme, applet, decoration, Plasma style and KWin component metadata with the 2.0.0 release.
- Distinguish Debian, Ubuntu and KDE neon DEB filenames so packages built against different desktop stacks cannot overwrite one another during publication.
- Verify the per-build package checksums, reject duplicate release filenames, and generate a single SHA-256 manifest for the final release assets.
- Update installation documentation, versioned examples and upgrade/recovery guidance.

### Bug fixes

- Generate native source-map outputs before the repository health check; keep the subsequent consistency checks enabled.
- Fix Fedora, Arch and openSUSE package version discovery by calling the shared version command.
- Correct the openSUSE libcanberra dependency name.
- Initialize and populate the Arch signing keyring before package installation.
- Fix release asset collisions across DEB targets.

### Upgrade and compatibility

- Existing 1.2.6 users can upgrade the system package and run `windows-11-kde-theme upgrade` as their desktop user. Log out and back in to load the updated native plugins.
- Users upgrading from 1.2.5 or earlier also receive the shell, notification, lock-screen, menu, appearance and installer improvements documented in the [1.2.6 release notes](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v1.2.6).
- Choose a package matching the installed Plasma, KWin and Qt stack, distribution and architecture. For NixOS, rebuild against the installed nixpkgs revision.
- Restore the original desktop configuration with `windows-11-kde-theme restore` before removing the theme package.

### Validation

- [CI run 48790357036](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) passed the repository health check and all seven native-package build jobs on testing commit [1242e826](https://github.com/YohakuSama/Windows-11-KDE-Theme/commit/1242e8267d94dee6f91c5e47b80fbf0d14e57d67). The 2.0.0 tag is built separately; see its Release assets and Actions results.
- No new desktop rendering or interaction code was introduced for the 2.0.0 version promotion. Existing runtime verification limits, including the inline Acrylic menu behavior in light/dark modes and at fractional scale, remain documented in the [quality ledger](https://github.com/YohakuSama/Windows-11-KDE-Theme/blob/main/docs/PROJECT_QUALITY_LEDGER.md).
- [Installation guide](https://github.com/YohakuSama/Windows-11-KDE-Theme/blob/main/docs/readme/REFERENCE.md) · [Full comparison](https://github.com/YohakuSama/Windows-11-KDE-Theme/compare/v1.2.6...v2.0.0)

## [1.2.6](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/tag/v1.2.6) — 2026-12-11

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
