# Installation & Lifecycle Guide

## Environment

- **Desktop:** KDE Plasma 6.8 (minimum KWin/Plasma 6.6) · Wayland
- **Package name:** `windows-11-kde-theme` (includes both **Light** and **Dark** modes and all verified Windows 11 26H2 runtime assets)
- **Verified distributions:**
  - **NixOS** (`26.11` / `nixos-unstable`): Nix Flake (`flake.nix`) & reversible `./install.sh`
  - **Arch Linux**: AUR `PKGBUILD` & `.SRCINFO` (`distro/arch/`)
  - **Fedora** (`44`, `45`): Native RPM (`distro/rpm/windows-11-kde-theme.spec`)
  - **openSUSE** (`Tumbleweed`): Native RPM (`distro/rpm/windows-11-kde-theme.spec`)
  - **Debian** (`forky` / `sid`, Plasma >= 6.6): Native DEB (`debian/`)
  - **Ubuntu** (`26.10+`, Plasma >= 6.6): Native DEB (`debian/`)
  - **KDE neon** (`User Edition`, Plasma 6.8): Native DEB (`debian/`)
  - **Other compatible distributions**: Generic installer (`./install.sh` / `./uninstall.sh`)

> **Architecture note — Package Management vs. User Desktop Configuration**
>
> System package installation, upgrades, and file removal (`/usr` or `/nix/store`) are handled by your distribution's native package manager (`pacman`, `dnf`, `zypper`, `apt`, or `nix`).
>
> Per-user KDE Plasma configuration (`~/.config`, `~/.local`) is managed strictly in user space by **`windows-11-kde-theme`** (never as `root`). Removing a system package deletes `/usr` files only; run `windows-11-kde-theme restore` before uninstalling (or `~/.local/share/windows-modern/recovery/restore-desktop.sh` after uninstalling) to restore your original pre-theme KDE Plasma desktop configuration.

---

## Transparency effects

Run `windows-11-kde-theme transparency off` to use solid theme-managed backgrounds, including shell popups and tooltips. Run `windows-11-kde-theme transparency on` to restore materials. Use your desktop user, not root. For declarative NixOS installations, set `windowsModern.transparency.enable = false` in your configuration instead.

## 1. Native Package Installation, Upgrade & Removal

### NixOS

#### Option A — Nix Profile (no system configuration changes)

Use the current NixOS nixpkgs revision so that the native Plasma, KWin and Qt plugins match the running desktop. Run in Bash:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" &&
  nix profile install --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
    'github:YohakuSama/Windows-11-KDE-Theme#windows-11-kde-theme' &&
  windows-11-kde-theme apply
```

Log out and back in after activation to load the matching KWin and Qt plugins. After a NixOS update, rebuild the profile package against the new system revision before refreshing the theme. Restore the original desktop with `windows-11-kde-theme restore` before running `nix profile remove windows-11-kde-theme`.

#### Option B — Declarative Nix Flake (`flake.nix`)

Add `github:YohakuSama/Windows-11-KDE-Theme` to your `flake.nix` inputs and import `nixosModules.windows-modern` (or `homeModules.windows-modern`):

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

#### Option C — Interactive / Reversible NixOS Installer

```bash
# Interactive menu (1: Clean backup & install, 2: Upgrade, 3: Clean uninstall)
./install.sh

# Non-interactive install/upgrade & clean uninstall
bash install.sh auto
bash install.sh uninstall
```

### Arch Linux (AUR / `makepkg`)

```bash
# Build and install native package via standard makepkg workflow
python3 scripts/build-source-tarball.py --sync-distro
python3 scripts/build-source-tarball.py --output distro/arch/windows-11-kde-theme-1.2.5.tar
(cd distro/arch && makepkg -si)

# Upgrade: rebuild new version with makepkg -si (or AUR helper), then refresh user overlays
windows-11-kde-theme upgrade

# Uninstall system package (after restoring user config)
windows-11-kde-theme restore
sudo pacman -Rns windows-11-kde-theme
```

### Fedora (`dnf` / RPM)

```bash
# Install prebuilt release RPM (or build locally via rpmbuild)
sudo dnf install ./windows-11-kde-theme-1.2.5-1.fc45.x86_64.rpm

# Build locally from repository checkout
python3 scripts/build-source-tarball.py --output ~/rpmbuild/SOURCES/windows-11-kde-theme-1.2.5.tar
rpmbuild -bb distro/rpm/windows-11-kde-theme.spec

# Upgrade package
sudo dnf upgrade ./windows-11-kde-theme-<version>-1.fc45.x86_64.rpm
windows-11-kde-theme upgrade

# Restore user desktop & remove package
windows-11-kde-theme restore
sudo dnf remove windows-11-kde-theme
```

### openSUSE Tumbleweed (`zypper` / RPM)

```bash
# Install release or locally built RPM
sudo zypper install ./windows-11-kde-theme-1.2.5-1.suse.x86_64.rpm

# Upgrade package
sudo zypper install ./windows-11-kde-theme-<version>-1.suse.x86_64.rpm
windows-11-kde-theme upgrade

# Restore user desktop & remove package
windows-11-kde-theme restore
sudo zypper remove windows-11-kde-theme
```

### Debian, Ubuntu & KDE neon (`apt` / DEB)

```bash
# Install release DEB matching your distribution (debian / ubuntu / neon)
sudo apt install ./windows-11-kde-theme_1.2.5-1+neon_amd64.deb

# Or build native DEB locally from repository checkout
sudo apt build-dep .
dpkg-buildpackage -us -uc -b
sudo apt install ../windows-11-kde-theme_1.2.5-1_amd64.deb

# Upgrade package
sudo apt install ./windows-11-kde-theme_<version>-1+<distro>_amd64.deb
windows-11-kde-theme upgrade

# Restore user desktop & purge package
windows-11-kde-theme restore
sudo apt purge windows-11-kde-theme
```

*(Note for KDE neon 24.04 base: Qt6 Kvantum is optional in `Recommends:`; install `qt6-style-kvantum` from `ppa:papirus/papirus` if you want full Kvantum widget styling alongside Plasma/Aurorae/KWin materials.)*

### Other Compatible Distributions (Generic Installer)

From the extracted `Windows-11-KDE-Theme-<version>.zip` or `git clone` directory, run as your normal desktop user:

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

## 3. Keyboard Shortcuts

Default shortcuts configured when activating the theme:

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
| `Win + Up / Down` | Snap / maximize / restore / minimize active window |
| `Win + D` / `Win + M` | Show Desktop / Minimize all windows |
| `Ctrl + Shift + Esc` | Open Task Manager (`KDE System Monitor`) |
| `PrtSc` / `Win + Shift + S` | Region screenshot (`Spectacle`) |
