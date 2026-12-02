# Release and Packaging Guide

## Unified Release & Native Distro Packaging (`windows-11-kde-theme`)

Packaging is unified around a single source tree, a single `native-assets/` runtime bundle, a single version, and the shared build/staging engine (`packaging/stage-install.py` + `packaging/distro-map.py` + `packaging/windows-11-kde-theme.sh`):

1. **Self-contained generic installer archive (`dist/Windows-11-KDE-Theme-<version>.zip`)** — deploys the **`Windows 11`** Global Theme (Light & Dark) and all verified runtime assets via `./install.sh` on NixOS and generic compatible KDE Plasma >= 6.6 Wayland distributions.
2. **Deterministic upstream source archive (`dist/windows-11-kde-theme-<version>.tar`)** — reproducible PAX tar archive consumed by native distribution package recipes (`distro/arch/PKGBUILD` & `.SRCINFO`, `distro/rpm/windows-11-kde-theme.spec` for Fedora & openSUSE, and `debian/` for Debian, Ubuntu, and KDE neon).
3. **Native packages & prebuilt ABI plugin bundles** — built once per target distro/ABI in CI without duplicate compilation, producing native `.rpm` / `.deb` packages alongside `plugins-<platform>.tar.gz` bundles while Arch AUR uses standard `makepkg` and NixOS uses `flake.nix` (`packages.<system>.windows-11-kde-theme`).

From a clean committed checkout with `./native-assets/` (or `./26H2/`) and the pinned `third_party/plasma-login-manager` submodule initialized:

```bash
# Synchronize PKGBUILD/.SRCINFO/spec version & deterministic source tar SHA-256 after source changes
python3 scripts/build-source-tarball.py --sync-distro

# Build dist/Windows-11-KDE-Theme-<version>.zip and dist/windows-11-kde-theme-<version>.tar
./scripts/package.sh
```

`scripts/package.sh` performs the following steps and fails closed on any mismatch:
1. Materializes all canonical module outputs (`scripts/materialize-modules.py --prepare`) and verifies version parity across every `metadata.json` and `metadata.desktop` file.
2. Verifies (or prepares from `./26H2/` when updated) `./native-assets/{core,cursors,shell-assets}` (`scripts/prepare-native-assets.sh --bundle ./native-assets`) and requires a clean committed Git checkout (`HEAD`).
3. Exports the committed source tree, materializes real files in place of source-only symlinks, embeds the pinned `plasma-login-manager` submodule source, appends `INTEGRATION-BUILD`, validates every member, Unix cursor symlink, and SHA-256 digest with `scripts/verify-owner-bundle.py`, verifies native distro metadata with `scripts/build-source-tarball.py --check`, and writes both `dist/Windows-11-KDE-Theme-<version>.zip` and `dist/windows-11-kde-theme-<version>.tar` to `dist/.manifest`.

For CI plugin integration testing (`workflow_dispatch`), `WM_BUNDLE_PLUGINS_DIR=<dir> ./scripts/package.sh --integration` appends `prebuilt/` plugin tarballs and verifies checksums via `scripts/verify-integration-bundle.py`.

## Global Theme Preview Regeneration

After capturing current live Light (`docs/screenshots/desktop-light.png`) and Dark (`docs/screenshots/desktop.png`) desktop screenshots, regenerate the Breeze-Twilight-style left-Light / right-Dark split preview for `Windows 11`:

```bash
./scripts/update-previews.sh
```

## Asset Copyright & Redistribution Notice

> **Important Licensing Notice**: Alongside GPL-3.0 / GPL-2.0+ theme code and OFL-1.1 `Cascadia Code` / `Cascadia Mono` fonts, `native-assets/{core,cursors,shell-assets}` bundles runtime assets extracted from Microsoft Windows 11 26H2 (`SegoeIcons.ttf` & `Sysbatt.ttf` SVGs, `Segoe UI` / `SegUIVar.ttf` / `Consolas` fonts, `.mun` / `WindowsApps` PNG icons, `Windows-Modern-26H2` XCursors, Bloom/lock `.jpg` wallpapers, `Media/*.wav` system sounds, and `user.png`). Under the Microsoft Windows Software License Terms (EULA), those proprietary assets remain the intellectual property of Microsoft Corporation and **do not carry a public redistribution grant** without authorization from Microsoft Corporation (see [ATTRIBUTION.md](../ATTRIBUTION.md) and [docs/NATIVE_ASSETS.md](NATIVE_ASSETS.md)).
>
> - Never commit the raw `/26H2/` directory, `/Windows*` archives, `/dist/`, or build caches to Git.

## Release Workflow Gate

Branch pushes to `testing` do not trigger CI (`static-check.yml` triggers only on `.github/static-check.request` changes or manual `workflow_dispatch`; `ci.yml` triggers only on `v*` tags or manual `workflow_dispatch` after desktop acceptance). Merging into `main`, creating pull requests, tagging releases, and running `scripts/release.sh` require explicit maintainer authorization after live desktop acceptance.
