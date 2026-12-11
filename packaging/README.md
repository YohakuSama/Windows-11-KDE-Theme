# Packaging and installation / 安装与打包

Canonical source for the unified multi-distro build & `DESTDIR` staging
engine (`stage-install.py`), shared distribution dependency / Qt6 plugin
path / ABI resolver (`distro-map.py`), user-space desktop configuration
lifecycle CLI (`windows-11-kde-theme.sh`), deterministic upstream source
tarball builder (`build-source-tarball.py`), conventional component
installers, configuration backup (`config-backup.sh`), asset staging, and
bundle verification. Native distribution packaging recipes that invoke
`scripts/stage-install.py` live in [`flake.nix`](../flake.nix) / [`nix/`](../nix/)
(NixOS), [`distro/arch/`](../distro/arch/PKGBUILD) (Arch AUR),
[`distro/rpm/`](../distro/rpm/windows-11-kde-theme.spec) (Fedora & openSUSE),
and [`debian/`](../debian/control) (Debian, Ubuntu & KDE neon). Use the
[source map](../core/source-map.json) to locate generated and linked script
outputs. The root `install.sh` and `uninstall.sh` are the generic
installer and recovery entry points. NixOS uses the Nix profile or
declarative flake path documented in the [installation guide](../docs/readme/REFERENCE.md#nixos).

Edit mapped scripts here and review the complete diff. Refresh generated
component installers with `python3 -I scripts/materialize-modules.py --prepare`;
validate source aliases using the same command. Preparation also rejects
untracked files beside individually mapped native outputs, which can be stale
ignored copies left by an earlier checkout. Remove obsolete files deliberately;
the materializer never deletes them. A fresh checkout should invoke the root
install.sh component driver, which prepares native outputs before invoking
component scripts. Dependency installation, bootstrap and recovery entry
points remain available before generation. For direct low-level invocation
prepare first; execute scripts at their native paths, not from this relocated
source tree. The independent bootstrap, recovery,
resource and packaging commands use source-only relative links at their
old paths. Full install archives exclude those links and append real
native files from the same Git commit as the base archive, never from
untracked working-tree copies. Packaging excludes the canonical
development trees and keeps modules self-contained. Preserve
existing ABI, backup/rollback, permission and private-resource boundaries.

The system login manager, early-boot splash and browser profile are outside the maintained theme scope. The retained `scripts/uninstall-greeter-system.sh` entry is exclusively for explicit recovery of an old patched PLM installation. It reinstalls the distribution-owned binary through the package manager, preserves backups and does not remove shared theme files. See [legacy component recovery](../docs/readme/REFERENCE.md#legacy-component-recovery).
