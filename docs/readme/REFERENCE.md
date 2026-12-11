# Installation & Lifecycle Guide

## Environment

- **Desktop:** KDE Plasma 6.8 on Wayland (KWin 6.6–6.8 native compatibility paths; use a matching Plasma/Qt/KWin stack)
- **Package name:** `windows-11-kde-theme` (includes both **Light** and **Dark** modes and the bundled runtime assets)
- **Packaging targets (desktop validation varies):**
  - **NixOS** (`26.11` / `nixos-unstable`): Nix Profile & declarative flake (`flake.nix`)
  - **Arch Linux**: AUR `PKGBUILD` & `.SRCINFO` (`distro/arch/`)
  - **Fedora** (`44`, `45`): Native RPM (`distro/rpm/windows-11-kde-theme.spec`)
  - **openSUSE** (`Tumbleweed`): Native RPM (`distro/rpm/windows-11-kde-theme.spec`)
  - **Debian** (`forky` / `sid`, Plasma >= 6.6): Native DEB (`debian/`)
  - **Ubuntu** (rolling, matching Plasma/KWin/Qt stack): Native DEB (`debian/`)
  - **KDE neon** (`User Edition`, Plasma 6.8): Native DEB (`debian/`)
  - **Other compatible distributions**: Generic installer (`./install.sh` / `./uninstall.sh`)

> **Architecture note — Package Management vs. User Desktop Configuration**
>
> System package installation, upgrades, and file removal (`/usr` or `/nix/store`) are handled by your distribution's native package manager (`pacman`, `dnf`, `zypper`, `apt`, or `nix`).
>
> Per-user KDE Plasma configuration (`~/.config`, `~/.local`) is managed strictly in user space by **`windows-11-kde-theme`** (never as `root`). Removing a system package deletes `/usr` files only; run `windows-11-kde-theme restore` before uninstalling (or `~/.local/share/windows-modern/recovery/restore-desktop.sh` after uninstalling) to restore your original pre-theme KDE Plasma desktop configuration.

---

The localized README pages contain the complete end-user installation, troubleshooting and recovery steps. This guide adds distribution-specific local builds and advanced lifecycle details. Standard native packages require the matching desktop ABI; ordinary DNF instructions do not cover Fedora Kinoite or other immutable/atomic systems. NixOS must use its own Nix installation path.

## Transparency effects

Run `windows-11-kde-theme transparency off` to use solid theme-managed backgrounds, including shell popups and tooltips. Run `windows-11-kde-theme transparency on` to restore materials. Use your desktop user, not root. For declarative NixOS installations, set `windowsModern.transparency.enable = false` in your configuration instead.

## 1. Native Package Installation, Upgrade & Removal

The versioned examples below use 2.0.0. Download the matching package and `SHA256SUMS` from the [release page](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) and run `sha256sum --ignore-missing -c SHA256SUMS` in that download directory. Confirm that the selected file is marked OK. Use its exact filename and do not mix distribution variants. Prebuilt packages are usable only once published. For local builds start in a complete checkout of the matching release tag. Native packages must be activated as a normal desktop user after installation. Log out/in after activating or updating the native plugins.

### NixOS

#### Option A — Nix Profile (no system configuration changes)

Use the current NixOS nixpkgs revision so that the native Plasma, KWin and Qt plugins match the running desktop. Run in Bash:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" &&
  nix profile install --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
    'github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme' &&
  windows-11-kde-theme apply
```

Log out and back in after activation to load the matching KWin and Qt plugins. After a NixOS update, rebuild the profile package against the new system revision before refreshing the theme. Restore the original desktop with `windows-11-kde-theme restore` before running `nix profile remove windows-11-kde-theme`.

#### Option B — Declarative Nix Flake (`flake.nix`)

Add `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` to your `flake.nix` inputs, make its nixpkgs follow your system's nixpkgs, and import `nixosModules.windows-modern` (or `homeModules.windows-modern`):

```nix
{
  windowsModern = {
    enable = true;
    flavor = "dark";              # "dark" | "light"
    accent = "auto";              # "auto" (wallpaper) or "#RRGGBB"
    transparency.enable = true;
    roundedCorners.enable = true;
  };
}
```

Standalone package build:

```bash
nix build .#windows-11-kde-theme
```

NixOS and Home Manager must not use the generic installer; `install.sh` explicitly rejects NixOS. Rebuild with the existing declarative configuration. The NixOS module installs the system package, which requires user activation; Home Manager manages its own configuration. On removal, restore imperative settings before removing the package, then disable/remove the module and rebuild. Change Home Manager-managed settings in its configuration.

### Arch Linux (AUR / `makepkg`)

Install the matching release package directly if available:

```bash
sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst
```

Or build from the tagged checkout as a regular user (use the recipe in this repository; an externally published AUR entry is not required):

```bash
# Build and install native package via standard makepkg workflow
python3 packaging/build-source-tarball.py --check
python3 packaging/build-source-tarball.py --output distro/arch/windows-11-kde-theme-2.0.0.tar
(cd distro/arch && makepkg -si)

# Upgrade: rebuild new version with makepkg -si (or AUR helper), then refresh user overlays
windows-11-kde-theme upgrade

# Uninstall system package (after restoring user config)
windows-11-kde-theme restore
sudo pacman -R windows-11-kde-theme
```

### Fedora (`dnf` / RPM)

```bash
# Fedora 44: run only if you are on Fedora 44
# sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm
# Fedora 45: run only if you are on Fedora 45
sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm

# Build locally from repository checkout
sudo dnf install rpm-build dnf5-plugins python3
sudo dnf builddep distro/rpm/windows-11-kde-theme.spec
mkdir -p ~/rpmbuild/SOURCES
python3 packaging/build-source-tarball.py --output ~/rpmbuild/SOURCES/windows-11-kde-theme-2.0.0.tar
rpmbuild -bb distro/rpm/windows-11-kde-theme.spec

# Upgrade package
sudo dnf upgrade ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm
windows-11-kde-theme upgrade

# Restore user desktop & remove package
windows-11-kde-theme restore
sudo dnf remove windows-11-kde-theme
```

### openSUSE Tumbleweed (`zypper` / RPM)

```bash
# Install release or locally built RPM
sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm

# Upgrade package
sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm
windows-11-kde-theme upgrade

# Restore user desktop & remove package
windows-11-kde-theme restore
sudo zypper remove windows-11-kde-theme
```

### Debian, Ubuntu & KDE neon (`apt` / DEB)

```bash
# Install only the release DEB matching your distribution (Debian example).
# Choose only one of these three commands for the installed distribution.
sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb
# sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb
# sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb

# Or build native DEB locally from repository checkout
sudo apt build-dep .
dpkg-buildpackage -us -uc -b
sudo apt install ../windows-11-kde-theme_2.0.0-1_amd64.deb

# Upgrade package
sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb
windows-11-kde-theme upgrade

# Restore user desktop & purge package
windows-11-kde-theme restore
sudo apt purge windows-11-kde-theme
```

Install dependencies from repositories appropriate for your current distribution; use release packages matching that distribution and architecture.

### Other Compatible Distributions (Generic Installer)

From the corresponding Git release-tag checkout, run as your normal desktop user. Do not use this installer on NixOS or immutable/atomic systems. Do not combine it with native-package installation. Keep the checkout for the matching uninstaller:

```bash
# Interactive 1/2/3 menu or full non-interactive install
./install.sh
bash install.sh all

# Uninstall & restore original KDE settings
bash uninstall.sh all
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

---

## 2. User Desktop Configuration Lifecycle (`windows-11-kde-theme`)

The complete package includes both modes. After activation, select Windows 11 Light or Windows 11 Dark under System Settings → Colors to synchronize the appearance without resetting the taskbar.

Run all commands below as your **normal desktop user** (never with `sudo`):

```bash
# First-time activation (automatically backs up your original KDE config and migrates legacy script installs)
windows-11-kde-theme apply --dark        # or: --light (add --no-layout-reset to keep existing panels)

# Refresh user-local accent/material/lockscreen overlays after a native package upgrade
# (never overwrites your original pre-Windows-11 backup)
windows-11-kde-theme upgrade

# Optional terminal equivalent of System Settings → Colors → Windows 11 Light / Windows 11 Dark
windows-11-kde-theme mode light
windows-11-kde-theme mode dark

# Toggle GPU Mica / Acrylic transparency effects
windows-11-kde-theme transparency on
windows-11-kde-theme transparency off

# Temporarily switch back to stock KDE Breeze while keeping backups intact
windows-11-kde-theme deactivate

# Inspect status or list saved configuration snapshots
windows-11-kde-theme status
windows-11-kde-theme backups

# Restore your original pre-Windows-11 desktop configuration
windows-11-kde-theme restore

# Post-uninstall recovery (if the system package was already removed first)
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

---

## Legacy component recovery

The custom PLM greeter, Plymouth boot theme and Firefox stylesheet have been retired from the current source tree. The native session lock screen (Meta+L), KSplash welcome animation and KWin/GTK window compatibility remain supported. Users of the published v2.0.0 package who never enabled these old optional components do not need migration.

- **Old PLM installation:** only if the historical system installer replaced your login-manager binary, use the recovery-only script from the current source checkout:

  ```bash
  sudo bash scripts/uninstall-greeter-system.sh
  ```

  It checks for a legacy backup, identifies the installed package owner, asks for explicit confirmation, and reinstalls that distribution package. It never copies an old binary across Plasma versions or deletes shared theme directories. If the package cannot be identified, reinstall the original distribution login-manager package manually. Preserve the greeter account's original configuration backup at `/var/lib/windows-modern/backup/greeter-kdeglobals` (or its `.none` marker) and restore the original settings separately if necessary. Do not overwrite unrelated account settings or remove package-owned files; if a legacy installation overwrote files owned by the native theme package, reinstall that package. Use a TTY if the graphical login is unavailable.
- **NixOS:** remove the retired `windowsModern.login.enable` and `windowsModern.boot.plymouth.enable` options before updating the input. Restore your normal NixOS Plymouth configuration, then rebuild using your existing system workflow. These retired options are no longer exported.
- **Firefox:** if you manually applied the former stylesheet, use `about:support` to find your profile. Restore your own backup of `chrome/userChrome.css` or remove only the theme rules you previously added; restart Firefox. Do not delete the entire profile or other custom styles.

These instructions are migration and recovery only, not installation options. Published historical tags and packages remain unchanged.

## 3. Troubleshooting

- **Package dependency or plugin-loading error:** confirm the package matches the distribution, CPU architecture and Plasma/KWin/Qt ABI. Use matching repositories or rebuild against the installed desktop. Do not disable dependency checks.
- **Theme not applied:** run `windows-11-kde-theme status`, then activate as your logged-in user and log out/in. Check Wayland and `--no-layout-reset` if the panels differ.
- **Old appearance after upgrading:** run `windows-11-kde-theme upgrade` and log out/in. On NixOS rebuild against the current nixpkgs revision.
- **Material or rendering problems:** try `windows-11-kde-theme transparency off`; if necessary use `deactivate` or `restore`. Never delete the entire KDE configuration directory.
- **Interrupted script install:** keep the checkout and backups. Correct the failing component or use the corresponding `uninstall.sh` to recover.

From the affected desktop session, collect:

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

The CLI status command is for native-package installations. Submit the exact failing command and error, theme version, GPU/driver, resolution and scaling, reproduction steps, and screenshots/logs to [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues). Remove personal information and credentials. Preserve existing files and backups if recovery fails.

## 4. Keyboard Shortcuts

Shortcuts configured when activating the theme, subject to availability of the corresponding components and existing bindings:

| Shortcut | Action |
| :--- | :--- |
| `Win` (`Meta`) | Open / close Start Menu |
| `Win + S` | Open / close Search |
| `Win + A` | Open / close Quick Settings |
| `Win + N` | Open / close Notification Center & Calendar |
| `Win + V` | Open Clipboard History & Emoji Picker |
| `Win + R` | Open Run dialog |
| `Win + L` | Lock session (`kscreenlocker` with Network, Accessibility & Power flyouts) |
| `Win + Tab` / `Alt + Tab` | Task View (`KWin Overview`) / Windows 11 window switcher |
| `Win + Z` | Snap Layouts |
| `Win + X` | Quick links menu |
| `Win + Up / Down` | Snap / maximize / restore / minimize active window |
| `Win + D` / `Win + M` | Show Desktop / Minimize all windows |
| `Ctrl + Shift + Esc` | Open Task Manager (`KDE System Monitor`) |
| `PrtSc` / `Win + Shift + S` | Region screenshot (`Spectacle`) |
