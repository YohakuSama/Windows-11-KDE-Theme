#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# ───────────────────────────────────────────────────────────────────
#  run-distro-acceptance.sh — Isolated multi-distro native package
#  build, install, upgrade, conflict, ABI, user-lifecycle, migration,
#  and clean-uninstall acceptance suite.
#
#  Usage:
#    bash tests/distro/run-distro-acceptance.sh <arch|fedora|opensuse|debian|ubuntu|neon|generic> [plugins-out-dir]
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

TARGET="${1:?Specify target: arch|fedora|opensuse|debian|ubuntu|neon|generic}"
PLUGINS_OUT="${2:-}"
PACKAGES_OUT="${3:-}"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK_DIR="$(mktemp -d /tmp/wm-acceptance.XXXXXX)"
trap 'rm -rf -- "$WORK_DIR"' EXIT

echo "=================================================================="
echo " Windows 11 KDE Theme — Acceptance Suite: ${TARGET}"
echo "=================================================================="
cat /etc/os-release || true

VERSION="$(python3 -I "$REPO_ROOT/scripts/distro-map.py" version)"
test -n "$VERSION"
echo "==> Canonical version: ${VERSION}"

if ! id -u wmbuild >/dev/null 2>&1; then
    useradd -m -s /bin/bash wmbuild
fi
if ! id -u wmuser >/dev/null 2>&1; then
    useradd -m -s /bin/bash wmuser
fi

TARBALL="$WORK_DIR/windows-11-kde-theme-${VERSION}.tar"
python3 -I "$REPO_ROOT/scripts/build-source-tarball.py" --check
python3 -I "$REPO_ROOT/scripts/build-source-tarball.py" --output "$TARBALL"

extract_built_plugins_archive() {
    local plug_dir="$1"
    [ -n "$PLUGINS_OUT" ] || return 0
    mkdir -p "$WORK_DIR/ci-like-build/systemtray/lib/plasma/applets" \
             "$WORK_DIR/ci-like-build/icontasks/lib/plasma/applets" \
             "$WORK_DIR/ci-like-build/contextmenu/lib/plasma/containmentactions" \
             "$WORK_DIR/ci-like-build/roundedcorners"
    cp -f "$plug_dir/org.kde.windowsmodern.systemtray.so" "$WORK_DIR/ci-like-build/systemtray/lib/plasma/applets/"
    cp -f "$plug_dir/org.kde.windowsmodern.icontasks.so" "$WORK_DIR/ci-like-build/icontasks/lib/plasma/applets/"
    cp -f "$plug_dir/org.kde.windowsmodern.contextmenu.so" "$WORK_DIR/ci-like-build/contextmenu/lib/plasma/containmentactions/"
    cp -f "$plug_dir/kwin_effect_windowsmodern_corners.so" "$WORK_DIR/ci-like-build/roundedcorners/"
    bash "$REPO_ROOT/scripts/package-plugins.sh" "$WORK_DIR/ci-like-build" "$PLUGINS_OUT"
}

run_user_lifecycle_and_migration_checks() {
    local check_upgrade_fn="$1"
    echo "==> [Check 6 & 7] User lifecycle, root-guard, legacy migration, upgrade, deactivate & restore"

    if windows-11-kde-theme apply --dark >/dev/null 2>&1; then
        echo "FAIL: windows-11-kde-theme apply did not reject root execution!" >&2
        exit 1
    fi
    echo "  ✓ Root execution guard verified"

    su - wmuser -s /bin/bash <<'WMEOF'
set -euo pipefail
mkdir -p ~/.config ~/.local/lib/qt6/plugins/plasma/applets ~/.local/share/plasma/plasmoids ~/.local/share/icons /tmp/wmuser-run
chmod 700 /tmp/wmuser-run
cat > ~/.config/kdeglobals <<EOF
[General]
ColorScheme=PreInstallBreezeCustom

[Icons]
Theme=breeze-dark
EOF
cat > ~/.config/kcminputrc <<EOF
[Mouse]
cursorTheme=breeze_cursors
EOF
cat > ~/.config/plasma-org.kde.plasma.desktop-appletsrc <<EOF
[Containments][2][Applets][6]
plugin=org.kde.plasma.icontasks
[Containments][2][Applets][7]
plugin=org.kde.plasma.systemtray
EOF
touch ~/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so
mkdir -p ~/.local/share/plasma/plasmoids/org.kde.windowsmodern.startmenu
touch ~/.local/share/plasma/plasmoids/org.kde.windowsmodern.startmenu/metadata.json

export XDG_RUNTIME_DIR=/tmp/wmuser-run
windows-11-kde-theme apply --dark --no-layout-reset

test ! -e ~/.local/lib/qt6/plugins/plasma/applets/org.kde.plasma.icontasks.so
test ! -e ~/.local/share/plasma/plasmoids/org.kde.windowsmodern.startmenu
grep -q "plugin=org.kde.windowsmodern.icontasks" ~/.config/plasma-org.kde.plasma.desktop-appletsrc
grep -q "plugin=org.kde.windowsmodern.systemtray" ~/.config/plasma-org.kde.plasma.desktop-appletsrc
test -f ~/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreenUi.qml
grep -q "ColorScheme=WindowsModernDark" ~/.config/kdeglobals

orig_id="$(windows-11-kde-theme status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["original_backup_id"])')"
test -n "$orig_id" && test "$orig_id" != "None"
printf '%s' "$orig_id" > /tmp/wmuser-orig-id

windows-11-kde-theme mode light
grep -q "ColorScheme=WindowsModernLight" ~/.config/kdeglobals
grep -q "Theme=windows-modern-light" ~/.config/kdeglobals
windows-11-kde-theme transparency off
test -f ~/.local/share/windows-modern/transparency-off
windows-11-kde-theme transparency on
test ! -e ~/.local/share/windows-modern/transparency-off
WMEOF
    echo "  ✓ Fresh activation, legacy migration, light/dark switch & transparency verified"

    "$check_upgrade_fn"

    su - wmuser -s /bin/bash <<'WMEOF'
set -euo pipefail
export XDG_RUNTIME_DIR=/tmp/wmuser-run
windows-11-kde-theme upgrade
orig_after="$(windows-11-kde-theme status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["original_backup_id"])')"
test "$orig_after" = "$(cat /tmp/wmuser-orig-id)"
grep -q "ColorScheme=WindowsModernLight" ~/.config/kdeglobals

windows-11-kde-theme deactivate
grep -q "LookAndFeelPackage=org.kde.breeze.desktop" ~/.config/kdeglobals
grep -q "plugin=org.kde.plasma.icontasks" ~/.config/plasma-org.kde.plasma.desktop-appletsrc
test ! -e ~/.local/share/plasma/shells/org.kde.plasma.desktop

windows-11-kde-theme restore
grep -q "ColorScheme=PreInstallBreezeCustom" ~/.config/kdeglobals
grep -q "Theme=breeze-dark" ~/.config/kdeglobals
! grep -qi "windowsmodern" ~/.config/kdeglobals

windows-11-kde-theme apply --dark
test -x ~/.local/share/windows-modern/recovery/restore-desktop.sh
WMEOF
    echo "  ✓ Incremental upgrade backup preservation, deactivate & restore verified"
}

verify_post_uninstall_cleanliness() {
    echo "==> [Check 8] Verifying zero leftover /usr files and post-uninstall desktop recovery"
    test ! -e /usr/bin/windows-11-kde-theme
    test ! -e /usr/share/windows-modern
    test ! -e /usr/share/plasma/look-and-feel/org.kde.windowsmodern.dark
    test ! -e /usr/share/icons/Windows-Modern-26H2
    test -d /usr/share/plasma/plasmoids/org.kde.plasma.icontasks
    test -f /usr/share/plasma/shells/org.kde.plasma.desktop/metadata.json

    su - wmuser -s /bin/bash <<'WMEOF'
set -euo pipefail
export XDG_RUNTIME_DIR=/tmp/wmuser-run
grep -q "ColorScheme=WindowsModernDark" ~/.config/kdeglobals
~/.local/share/windows-modern/recovery/restore-desktop.sh
grep -q "ColorScheme=PreInstallBreezeCustom" ~/.config/kdeglobals
! grep -qi "windowsmodern" ~/.config/kdeglobals
test ! -e ~/.local/share/plasma/shells/org.kde.plasma.desktop
WMEOF
    echo "  ✓ Clean package uninstall + post-uninstall user desktop recovery verified"
}

case "$TARGET" in
    arch)
        BUILD_HOME="/home/wmbuild/archpkg"
        mkdir -p "$BUILD_HOME"
        cp -f "$REPO_ROOT/distro/arch/PKGBUILD" "$REPO_ROOT/distro/arch/.SRCINFO" \
              "$REPO_ROOT/distro/arch/windows-11-kde-theme.install" "$TARBALL" "$BUILD_HOME/"
        chown -R wmbuild:wmbuild "$BUILD_HOME"

        echo "==> [Check 1] Building Arch package via makepkg (with strict sha256sums verification)"
        su - wmbuild -c "cd '$BUILD_HOME' && makepkg -f --noconfirm"
        PKG_V1="$(find "$BUILD_HOME" -maxdepth 1 -name "windows-11-kde-theme-${VERSION}-1-*.pkg.tar*" -print -quit)"
        test -n "$PKG_V1" && test -s "$PKG_V1"
        extract_built_plugins_archive "$BUILD_HOME/src/wm-build/plugins"

        echo "==> [Check 2 & 3] Fresh install, reinstall & KDE package ownership check"
        sed -i '/^NoExtract/d' /etc/pacman.conf 2>/dev/null || true
        pacman -U --noconfirm "$PKG_V1"
        pacman -U --noconfirm "$PKG_V1"
        pacman -Qo /usr/bin/windows-11-kde-theme | grep -q "windows-11-kde-theme"
        pacman -Qo /usr/share/plasma/plasmoids/org.kde.plasma.icontasks/metadata.json | grep -q "plasma-desktop"
        pacman -Qo /usr/share/plasma/shells/org.kde.plasma.desktop/metadata.json | grep -q "plasma-desktop"

        echo "==> [Check 4 & 5] Verifying Qt6 plugin load path, ldd -r ABI links & Light/Dark completeness"
        python3 -I "$REPO_ROOT/scripts/stage-install.py" verify --root / --prefix /usr --qt-plugin-dir /usr/lib/qt6/plugins --check-links

        arch_upgrade() {
            local arch_saved="$WORK_DIR/arch-saved-plugins"
            mkdir -p "$arch_saved"
            cp -f "$BUILD_HOME/src/wm-build/plugins/"*.so "$arch_saved/"
            chown -R wmbuild:wmbuild "$arch_saved"
            sed -i 's/^pkgrel=1$/pkgrel=2/' "$BUILD_HOME/PKGBUILD"
            su - wmbuild -c "cd '$BUILD_HOME' && WM_PREBUILT_PLUGINS_DIR='$arch_saved' makepkg -f --noconfirm"
            local pkg_v2
            pkg_v2="$(find "$BUILD_HOME" -maxdepth 1 -name "windows-11-kde-theme-${VERSION}-2-*.pkg.tar*" -print -quit)"
            test -n "$pkg_v2" && test -s "$pkg_v2"
            pacman -U --noconfirm "$pkg_v2"
            pacman -Q windows-11-kde-theme | grep -q "${VERSION}-2"
        }
        run_user_lifecycle_and_migration_checks arch_upgrade

        pacman -Rns --noconfirm windows-11-kde-theme 2>/dev/null || pacman -R --noconfirm windows-11-kde-theme
        verify_post_uninstall_cleanliness
        ;;

    fedora|opensuse)
        RPMTOP="$WORK_DIR/rpmbuild"
        mkdir -p "$RPMTOP"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
        cp -f "$TARBALL" "$RPMTOP/SOURCES/"
        cp -f "$REPO_ROOT/distro/rpm/windows-11-kde-theme.spec" "$RPMTOP/SPECS/"

        echo "==> [Check 1] Building native RPM via rpmbuild (${TARGET})"
        rpmbuild --define "_topdir $RPMTOP" -bb "$RPMTOP/SPECS/windows-11-kde-theme.spec"
        RPM_V1="$(find "$RPMTOP/RPMS" -name "windows-11-kde-theme-${VERSION}-1*.rpm" -print -quit)"
        test -n "$RPM_V1" && test -s "$RPM_V1"
        if [ -n "$PACKAGES_OUT" ]; then
            mkdir -p "$PACKAGES_OUT"
            cp -f "$RPM_V1" "$PACKAGES_OUT/"
            (cd "$PACKAGES_OUT" && sha256sum "$(basename "$RPM_V1")" > SHA256SUMS)
        fi
        RPM_EXTRACT="$WORK_DIR/rpm-extract"
        mkdir -p "$RPM_EXTRACT"
        rpm2cpio "$RPM_V1" | (cd "$RPM_EXTRACT" && cpio -idm --quiet)
        python3 -I "$REPO_ROOT/scripts/stage-install.py" verify \
            --root "$RPM_EXTRACT" \
            --prefix /usr \
            --qt-plugin-dir /usr/lib64/qt6/plugins
        SAVED_PLUGS="$WORK_DIR/saved-plugins"
        mkdir -p "$SAVED_PLUGS"
        cp -f "$RPM_EXTRACT/usr/lib64/qt6/plugins/plasma/applets/"*.so "$SAVED_PLUGS/"
        cp -f "$RPM_EXTRACT/usr/lib64/qt6/plugins/plasma/containmentactions/"*.so "$SAVED_PLUGS/"
        cp -f "$RPM_EXTRACT/usr/lib64/qt6/plugins/kwin/effects/plugins/"*.so "$SAVED_PLUGS/"
        extract_built_plugins_archive "$SAVED_PLUGS"

        echo "==> [Check 2 & 3] Fresh install, reinstall & KDE package ownership check"
        rm -f /etc/rpm/macros.image-language-conf 2>/dev/null || true
        if [ "$TARGET" = "fedora" ]; then
            dnf install -y --setopt=install_weak_deps=False "$RPM_V1"
            dnf reinstall -y --setopt=install_weak_deps=False "$RPM_V1"
        else
            zypper --non-interactive --no-gpg-checks install "$RPM_V1"
            zypper --non-interactive --no-gpg-checks install --force "$RPM_V1"
        fi
        rpm -qf /usr/bin/windows-11-kde-theme | grep -q "^windows-11-kde-theme-"
        rpm -V windows-11-kde-theme
        rpm -qf /usr/share/plasma/plasmoids/org.kde.plasma.icontasks/metadata.json | grep -qi "plasma"
        rpm -qf /usr/share/plasma/shells/org.kde.plasma.desktop/metadata.json | grep -qi "plasma"

        echo "==> [Check 4 & 5] Verifying Qt6 plugin load path, ldd -r ABI links & Light/Dark completeness"
        python3 -I "$REPO_ROOT/scripts/stage-install.py" verify --root / --prefix /usr --qt-plugin-dir /usr/lib64/qt6/plugins --check-links

        rpm_upgrade() {
            sed -i 's/^Release:        1/Release:        2/' "$RPMTOP/SPECS/windows-11-kde-theme.spec"
            WM_PREBUILT_PLUGINS_DIR="$SAVED_PLUGS" rpmbuild --define "_topdir $RPMTOP" -bb "$RPMTOP/SPECS/windows-11-kde-theme.spec"
            local rpm_v2
            rpm_v2="$(find "$RPMTOP/RPMS" -name "windows-11-kde-theme-${VERSION}-2*.rpm" -print -quit)"
            test -n "$rpm_v2" && test -s "$rpm_v2"
            if [ "$TARGET" = "fedora" ]; then
                dnf upgrade -y --setopt=install_weak_deps=False "$rpm_v2"
            else
                zypper --non-interactive --no-gpg-checks install "$rpm_v2"
            fi
            rpm -q windows-11-kde-theme | grep -q "${VERSION}-2"
        }
        run_user_lifecycle_and_migration_checks rpm_upgrade

        if [ "$TARGET" = "fedora" ]; then
            dnf remove -y windows-11-kde-theme
        else
            zypper --non-interactive remove windows-11-kde-theme
        fi
        verify_post_uninstall_cleanliness
        ;;

    debian|ubuntu|neon)
        DEB_SRC="$WORK_DIR/debbuild/windows-11-kde-theme-${VERSION}"
        mkdir -p "$WORK_DIR/debbuild"
        tar -xf "$TARBALL" -C "$WORK_DIR/debbuild"
        cp -f "$TARBALL" "$WORK_DIR/debbuild/windows-11-kde-theme_${VERSION}.orig.tar"

        echo "==> [Check 1] Building native DEB via dpkg-buildpackage (${TARGET})"
        (cd "$DEB_SRC" && dpkg-buildpackage -us -uc -b)
        DEB_V1="$(find "$WORK_DIR/debbuild" -maxdepth 1 -name "windows-11-kde-theme_${VERSION}-1_*.deb" -print -quit)"
        test -n "$DEB_V1" && test -s "$DEB_V1"
        if [ -n "$PACKAGES_OUT" ]; then
            mkdir -p "$PACKAGES_OUT"
            DEB_OUT_NAME="windows-11-kde-theme_${VERSION}-1+${TARGET}_$(dpkg --print-architecture).deb"
            cp -f "$DEB_V1" "$PACKAGES_OUT/$DEB_OUT_NAME"
            (cd "$PACKAGES_OUT" && sha256sum "$DEB_OUT_NAME" > SHA256SUMS)
        fi

        MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
        DEB_EXTRACT="$WORK_DIR/deb-extract"
        dpkg-deb -x "$DEB_V1" "$DEB_EXTRACT"
        python3 -I "$REPO_ROOT/scripts/stage-install.py" verify \
            --root "$DEB_EXTRACT" \
            --prefix /usr \
            --qt-plugin-dir "/usr/lib/${MULTIARCH}/qt6/plugins"
        SAVED_PLUGS="$WORK_DIR/deb-plugs"
        mkdir -p "$SAVED_PLUGS"
        cp -f "$DEB_EXTRACT/usr/lib/$MULTIARCH/qt6/plugins/plasma/applets/"*.so "$SAVED_PLUGS/"
        cp -f "$DEB_EXTRACT/usr/lib/$MULTIARCH/qt6/plugins/plasma/containmentactions/"*.so "$SAVED_PLUGS/"
        cp -f "$DEB_EXTRACT/usr/lib/$MULTIARCH/qt6/plugins/kwin/effects/plugins/"*.so "$SAVED_PLUGS/"
        extract_built_plugins_archive "$SAVED_PLUGS"

        echo "==> [Check 2 & 3] Fresh install, reinstall & KDE package ownership check"
        rm -f /etc/dpkg/dpkg.cfg.d/excludes /etc/dpkg/dpkg.cfg.d/docker* 2>/dev/null || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$DEB_V1"
        DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall --no-install-recommends "$DEB_V1"
        dpkg -S /usr/bin/windows-11-kde-theme | grep -q "^windows-11-kde-theme:"
        dpkg -S /usr/share/plasma/plasmoids/org.kde.plasma.icontasks/metadata.json | grep -q "plasma-desktop"
        dpkg -S /usr/share/plasma/shells/org.kde.plasma.desktop/metadata.json | grep -q "plasma-desktop"

        echo "==> [Check 4 & 5] Verifying Qt6 plugin load path, ldd -r ABI links & Light/Dark completeness"
        python3 -I "$REPO_ROOT/scripts/stage-install.py" verify \
            --root / \
            --prefix /usr \
            --qt-plugin-dir "/usr/lib/${MULTIARCH}/qt6/plugins" \
            --check-links

        deb_upgrade() {
            sed -i "1s/(${VERSION}-1)/(${VERSION}-2)/" "$DEB_SRC/debian/changelog"
            (cd "$DEB_SRC" && WM_PREBUILT_PLUGINS_DIR="$SAVED_PLUGS" dpkg-buildpackage -us -uc -b)
            local deb_v2
            deb_v2="$(find "$WORK_DIR/debbuild" -maxdepth 1 -name "windows-11-kde-theme_${VERSION}-2_*.deb" -print -quit)"
            test -n "$deb_v2" && test -s "$deb_v2"
            DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$deb_v2"
            dpkg-query -W -f='${Version}' windows-11-kde-theme | grep -q "${VERSION}-2"
        }
        run_user_lifecycle_and_migration_checks deb_upgrade

        DEBIAN_FRONTEND=noninteractive apt-get purge -y windows-11-kde-theme
        verify_post_uninstall_cleanliness
        ;;

    generic)
        echo "==> [Generic Installer] Testing rootless user-mode staging, CLI lifecycle & ./uninstall.sh in disposable user session"
        if ! id -u wmgen >/dev/null 2>&1; then
            useradd -m -s /bin/bash wmgen
        fi
        GEN_TREE="/home/wmgen/theme-src"
        cp -a "$REPO_ROOT" "$GEN_TREE"
        chown -R wmgen:wmgen "$GEN_TREE"

        su - wmgen -s /bin/bash <<WMEOF
set -euo pipefail
mkdir -p ~/.config /tmp/wmgen-run
chmod 700 /tmp/wmgen-run
export XDG_RUNTIME_DIR=/tmp/wmgen-run
cat > ~/.config/kdeglobals <<EOF
[General]
ColorScheme=GenericOriginalScheme
EOF
cd "$GEN_TREE"
python3 -I scripts/stage-install.py build --source-dir "$GEN_TREE" --build-dir /tmp/wmgen-build
python3 -I scripts/stage-install.py stage --source-dir "$GEN_TREE" --build-dir /tmp/wmgen-build --destdir "\$HOME" --mode user --hash-corners-so
~/.local/bin/windows-11-kde-theme apply --dark
grep -q "ColorScheme=WindowsModernDark" ~/.config/kdeglobals
~/.local/bin/windows-11-kde-theme mode light
grep -q "ColorScheme=WindowsModernLight" ~/.config/kdeglobals
~/.local/bin/windows-11-kde-theme transparency off
test -f ~/.local/share/windows-modern/transparency-off
~/.local/bin/windows-11-kde-theme transparency on
test ! -e ~/.local/share/windows-modern/transparency-off
bash ./uninstall.sh all
bash ./uninstall.sh --restore
grep -q "ColorScheme=GenericOriginalScheme" ~/.config/kdeglobals
test ! -e ~/.local/bin/windows-11-kde-theme
test ! -e ~/.local/share/windows-modern/scripts
test ! -e ~/.local/share/plasma/shells/org.kde.plasma.desktop
WMEOF
        echo "  ✓ Generic installer build, user staging, mode/transparency switch, uninstall & restore verified"
        ;;

    *)
        echo "Unknown target: $TARGET" >&2
        exit 2
        ;;
esac

echo ""
echo "=================================================================="
echo " PASS: ${TARGET} passed all 8 acceptance checks!"
echo "=================================================================="
