%global debug_package %{nil}
%global __requires_exclude ^qt6qmlimport\\(org\\.kde\\.plasma\\.(login|networkmanagement|private\\.(battery|volume)).*\\)$

Name:           windows-11-kde-theme
Version:        2.0.1
Release:        1%{?dist}%{?suse_version:%{!?dist:.suse}}
Summary:        Complete Windows 11 26H2 global theme and shell suite for KDE Plasma 6
License:        GPL-3.0-or-later AND GPL-2.0-or-later AND MIT AND OFL-1.1 AND LicenseRef-Microsoft-Windows-EULA
URL:            https://github.com/YohakuSama/Windows-11-KDE-Theme
Source0:        %{url}/releases/download/v%{version}/%{name}-%{version}.tar

BuildRequires:  cmake >= 3.24
BuildRequires:  gcc-c++
BuildRequires:  icoutils
BuildRequires:  python3
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6Qml)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6CoreAddons)
BuildRequires:  cmake(KF6GlobalAccel)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6IconThemes)
BuildRequires:  cmake(KF6ItemModels)
BuildRequires:  cmake(KF6JobWidgets)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(KF6KIO)
BuildRequires:  cmake(KF6Notifications)
BuildRequires:  cmake(KF6Package)
BuildRequires:  cmake(KF6Service)
BuildRequires:  cmake(KF6WindowSystem)
BuildRequires:  cmake(KF6XmlGui)
BuildRequires:  cmake(Plasma)
BuildRequires:  cmake(PlasmaQuick)
BuildRequires:  cmake(PlasmaActivities)
BuildRequires:  cmake(PlasmaActivitiesStats)
BuildRequires:  cmake(KSysGuard)
BuildRequires:  cmake(LibNotificationManager)
BuildRequires:  cmake(KWin) >= 6.6.0
BuildRequires:  pkgconfig(epoxy)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(vulkan)
BuildRequires:  pkgconfig(wayland-server)

%if 0%{?fedora}
BuildRequires:  extra-cmake-modules
BuildRequires:  gettext
BuildRequires:  librsvg2-tools
BuildRequires:  ninja-build
BuildRequires:  python3-fonttools
BuildRequires:  python3-pillow
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  qt6-qttools-devel

Requires:       bash
Requires:       hicolor-icon-theme
Requires:       kf6-kconfig
Requires:       kf6-kirigami
Requires:       kvantum
Requires:       kwin >= 6.6.0
Requires:       plasma-desktop
Requires:       plasma-workspace
Requires:       python3
Requires:       python3-fonttools
Requires:       python3-gobject
Requires:       python3-pillow
Requires:       qt6-qt5compat
Requires:       qt6-qtsvg
Requires:       bluedevil
Recommends:     haruna
Recommends:     kwrite
Requires:       plasma-nm
Requires:       plasma-pa
Requires:       powerdevil
Recommends:     spectacle
%endif

%if 0%{?suse_version}
BuildRequires:  gettext-tools
BuildRequires:  kf6-extra-cmake-modules
BuildRequires:  ninja
BuildRequires:  python3-Pillow
BuildRequires:  python3-fonttools
BuildRequires:  qt6-base-private-devel
BuildRequires:  qt6-tools-devel
BuildRequires:  rsvg-convert

Requires:       bash
Requires:       hicolor-icon-theme
Requires:       kf6-kconfig
Requires:       kf6-kirigami
Requires:       kvantum-manager
Requires:       kvantum-qt6
Requires:       kwin6 >= 6.6.0
Requires:       libQt6Core5Compat6
Requires:       libQt6Svg6
Requires:       plasma6-desktop
Requires:       plasma6-workspace
Requires:       python3
Requires:       python3-Pillow
Requires:       python3-fonttools
Requires:       python3-gobject
Requires:       bluedevil6
Recommends:     haruna
Recommends:     kwrite
Requires:       plasma6-nm
Requires:       plasma6-pa
Requires:       powerdevil6
Recommends:     spectacle
%endif

%description
A complete Windows 11 26H2 global theme and shell suite for KDE Plasma 6,
integrating Light and Dark modes, Start Menu, Search, Icon Tasks taskbar,
System Tray with Quick Settings and Notification Center, Desktop Context Menu,
KWin 6 Mica/Acrylic/Smoke compositor rounded corners and shadows, XCursor
cursors, icons, wallpapers, typography, and system sounds.

%prep
%autosetup -n %{name}-%{version}

%build
extra_args=()
if [ -n "${WM_PREBUILT_PLUGINS_DIR:-}" ] && [ -d "${WM_PREBUILT_PLUGINS_DIR}" ]; then
    extra_args+=(--prebuilt-dir "${WM_PREBUILT_PLUGINS_DIR}")
fi
python3 -I scripts/stage-install.py build \
    --source-dir "%{_builddir}/%{name}-%{version}" \
    --build-dir "%{_builddir}/%{name}-%{version}/wm-rpm-build" \
    --jobs %{?_smp_build_ncpus}%{!?_smp_build_ncpus:2} \
    "${extra_args[@]}"

%install
python3 -I scripts/stage-install.py stage \
    --source-dir "%{_builddir}/%{name}-%{version}" \
    --build-dir "%{_builddir}/%{name}-%{version}/wm-rpm-build" \
    --destdir "%{buildroot}" \
    --prefix "%{_prefix}" \
    --qt-plugin-dir "%{_libdir}/qt6/plugins"

# Collect locale .mo files (including regional variants) cleanly for RPM %files
find "%{buildroot}%{_datadir}/locale" -type f -name '*.mo' \
    | sed "s|^%{buildroot}||" | sort > wm-locales.lang
%if 0%{?suse_version}
for extra_loc in zh_Hans zh_Hant; do
    if [ -d "%{buildroot}%{_datadir}/locale/${extra_loc}" ]; then
        echo "%dir %{_datadir}/locale/${extra_loc}" >> wm-locales.lang
        echo "%dir %{_datadir}/locale/${extra_loc}/LC_MESSAGES" >> wm-locales.lang
    fi
done
%endif

%post
if [ "$1" -eq 1 ]; then
    echo "==> Windows 11 KDE Theme installed. Activate as your normal desktop user:"
    echo "      windows-11-kde-theme apply --dark    (or --light)"
elif [ "$1" -gt 1 ]; then
    echo "==> Windows 11 KDE Theme upgraded. Refresh user overlays as your desktop user:"
    echo "      windows-11-kde-theme upgrade"
fi

%postun
if [ "$1" -eq 0 ]; then
    echo "==> Windows 11 KDE Theme removed. To restore a user's original KDE settings:"
    echo "      ~/.local/share/windows-modern/recovery/restore-desktop.sh"
fi

%files -f wm-locales.lang
%{_bindir}/windows-11-kde-theme
%{_libdir}/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so
%{_libdir}/qt6/plugins/plasma/applets/org.kde.windowsmodern.systemtray.so
%{_libdir}/qt6/plugins/plasma/containmentactions/org.kde.windowsmodern.contextmenu.so
%{_libdir}/qt6/plugins/kwin/effects/plugins/kwin_effect_windowsmodern_corners.so
%{_datadir}/windows-modern
%{_datadir}/Kvantum/Windows-modern
%{_datadir}/aurorae/themes/windows-modern-dark-aurorae
%{_datadir}/aurorae/themes/windows-modern-light-aurorae
%{_datadir}/color-schemes/WindowsModernDark.colors
%{_datadir}/color-schemes/WindowsModernLight.colors
%{_datadir}/fonts/windows-modern-26h2
%{_datadir}/icons/Windows-Modern-26H2
%{_datadir}/icons/windows-modern
%{_datadir}/icons/windows-modern-light
%dir %{_datadir}/kwin
%dir %{_datadir}/kwin/scripts
%dir %{_datadir}/kwin/tabbox
%{_datadir}/kwin/scripts/org.kde.windowsmodern.osd
%{_datadir}/kwin/scripts/org.kde.windowsmodern.snapkeys
%{_datadir}/kwin/scripts/org.kde.windowsmodern.snaplayouts
%{_datadir}/kwin/tabbox/org.kde.windowsmodern.alttab
%{_datadir}/plasma/desktoptheme/Windows-modern-dark
%{_datadir}/plasma/desktoptheme/Windows-modern-light
%{_datadir}/plasma/layout-templates/org.kde.windowsmodern.panel
%{_datadir}/plasma/look-and-feel/org.kde.windowsmodern.dark
%{_datadir}/plasma/plasmoids/org.kde.windowsmodern.digitalclock
%{_datadir}/plasma/plasmoids/org.kde.windowsmodern.search
%{_datadir}/plasma/plasmoids/org.kde.windowsmodern.showdesktop
%{_datadir}/plasma/plasmoids/org.kde.windowsmodern.startmenu
%{_datadir}/plasma/plasmoids/org.kde.windowsmodern.taskview
%{_datadir}/plasma/shells/org.kde.windowsmodern.lockscreen
%{_datadir}/sounds/windows-modern
%{_datadir}/sounds/windows-modern-light
%{_datadir}/wallpapers/Windows-modern
%{_datadir}/wallpapers/Windows-modern-lock
%{_datadir}/licenses/%{name}
%{_datadir}/doc/%{name}

%changelog
* Fri Dec 25 2026 Yohaku <https://github.com/YohakuSama> - 2.0.1-1
- Eliminate Qt QML private ABI lock-in (Qt_6.*_PRIVATE_API) across minor Qt updates (#7).
- Preserve Nix KPackage directory trees and bind Icon Tasks menus to tasksRoot.backend (#6).
- Retire legacy optional PLM, Plymouth and browser integrations while retaining explicit PLM recovery.

* Fri Dec 11 2026 Yohaku <https://github.com/YohakuSama> - 2.0.0-1
- Complete the multi-distribution release pipeline and align component versions.
- Fix native source generation, version discovery, dependencies and release asset checksums.

* Fri Dec 11 2026 Yohaku <https://github.com/YohakuSama> - 1.2.6-1
- Refine Start/Search, shell context menus, notification lifecycle and popup Acrylic handling
- Improve lock-screen and native plugin packaging, desktop recovery and menu resource reuse

* Wed Dec 02 2026 Yohaku <https://github.com/YohakuSama> - 1.2.5-1
- Unified multi-distro native RPM packaging for Fedora and openSUSE
