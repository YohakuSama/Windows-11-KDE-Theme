// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/tools.js" as Tools

TestCase {
    name: "StartSearchIdentity"
    function init() { Tools.clearApplicationIconCache(); }

    function test_coreApplicationsUseVerifiedWindowsRoles() {
        const locate = path => "";
        for (const id of ["org.kde.discover", "org.kde.plasma-systemmonitor"]) {
            compare(Tools.applicationIconSource({favoriteId: "applications:" + id + ".desktop",
                decoration: "other"}, locate, false), id);
        }
        compare(Tools.applicationIconSource({favoriteId: "org.example.editor.desktop",
            decoration: "utilities-terminal"}, locate, false), "utilities-terminal");
    }

    function test_kdeApplicationsKeepNativeArtwork() {
        const roles = {
            "org.kde.dolphin": "org.kde.dolphin",
            "org.kde.konsole": "utilities-terminal",
            "org.kde.gwenview": "gwenview",
            "org.kde.systemsettings": "preferences-system",
            "systemsettings": "preferences-system"
        };
        for (const dark of [false, true]) {
            for (const id in roles) {
                const theme = dark ? "breeze-dark" : "breeze";
                const path = "icons/" + theme + "/apps/48/" + roles[id] + ".svg";
                const locate = relative => relative === path ? "/usr/share/" + path : "";
                compare(Tools.applicationIconSource({favoriteId: id + ".desktop",
                    decoration: "preferences-system-symbolic"}, locate, dark), "/usr/share/" + path);
            }
        }
    }

    function test_nonCoreAppUsesInstalledOriginalAndCaches() {
        let calls = 0;
        const path = "icons/hicolor/scalable/apps/kdeconnect.svg";
        const locate = relative => { calls++; return relative === path ? "/usr/share/" + path : ""; };
        const entry = {favoriteId: "applications:org.kde.kdeconnect.desktop", decoration: "kdeconnect"};
        compare(Tools.applicationIconSource(entry, locate, false), "/usr/share/" + path);
        const previous = calls;
        compare(Tools.applicationIconSource(entry, locate, false), "/usr/share/" + path);
        compare(calls, previous);
        Tools.clearApplicationIconCache();
        Tools.applicationIconSource(entry, locate, false);
        verify(calls > previous);
    }

    function test_appOwnedArtworkPrecedesStockTheme() {
        const paths = ["icons/breeze/apps/48/krdc.svg",
                       "icons/hicolor/64x64/apps/org.kde.krdc.png"];
        const locate = relative => paths.includes(relative) ? "/usr/share/" + relative : "";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.krdc.desktop",
            decoration: "krdc"}, locate, false), "/usr/share/" + paths[1]);
    }

    function test_nonCoreResolvedDecorationsDoNotOverrideApplicationIdentity() {
        const krdc = "icons/hicolor/scalable/apps/krdc.svg";
        const krfb = "icons/breeze/apps/48/krfb.svg";
        const locate = relative => [krdc, krfb].includes(relative)
            ? "file:///usr/share/" + relative : "";
        const icon = {name: "remote-desktop"};
        compare(Tools.applicationIconSource({favoriteId: "applications:org.kde.krdc",
            decoration: icon}, locate, false), "/usr/share/" + krdc);
        compare(Tools.applicationIconSource({favoriteId: "org.kde.krfb.desktop",
            decoration: icon}, locate, false), "/usr/share/" + krfb);
    }

    function test_originalKdeApplicationRolesEvenWithoutDecorationName() {
        const rows = [
            ["org.kde.drkonqi.coredump.gui", "icons/breeze/actions/22/tools-report-bug.svg"],
            ["org.kde.plasma.emojier", "icons/breeze/preferences/32/preferences-desktop-emoticons.svg"],
            ["org.kde.kinfocenter", "icons/breeze/apps/48/hwinfo.svg"],
            ["org.kde.kmenuedit", "icons/breeze/apps/48/kmenuedit.svg"],
            ["org.kde.kdebugsettings", "icons/breeze/actions/22/debug-run.svg"],
            ["org.kde.khelpcenter", "icons/breeze/apps/48/help-browser.svg"],
            ["org.kde.kcharselect", "icons/breeze/apps/48/accessories-character-map.svg"],
            ["org.kde.kjournaldbrowser", "icons/breeze/apps/48/org.kde.kjournaldbrowser.svg"]
        ];
        for (const [id, path] of rows) {
            const locate = relative => relative === path ? "file:///usr/share/" + path : "";
            compare(Tools.applicationIconSource({favoriteId: id + ".desktop",
                decoration: {name: ""}}, locate, false), "/usr/share/" + path);
        }
        const kbdDevice = "icons/breeze/devices/64/input-keyboard.svg";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.kbd-layout-viewer.desktop",
            decoration: "input-keyboard"}, relative => relative === kbdDevice ? "/usr/share/" + relative : "", false),
            "/usr/share/" + kbdDevice);
    }

    function test_fullApplicationArtPrecedesActionAcrossBreezeVariants() {
        const app = "icons/breeze/apps/48/kmenuedit.svg";
        const action = "icons/breeze-dark/actions/22/kmenuedit.svg";
        const locate = relative => [app, action].includes(relative) ? "/usr/share/" + relative : "";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.kmenuedit.desktop",
            decoration: "kmenuedit"}, locate, true), "/usr/share/" + app);
    }

    function test_nativeRoleRecoveryDoesNotNeedDecorationName() {
        const cases = [
            ["org.kde.kbd-layout-viewer", "icons/breeze/devices/64/input-keyboard.svg"],
            ["org.kde.kwalletmanager5", "icons/breeze/apps/48/kwalletmanager.svg"]
        ];
        for (const [id, relative] of cases) {
            compare(Tools.applicationIconSource({favoriteId: id + ".desktop"},
                path => path === relative ? "file:///usr/share/" + path : "", false),
                "/usr/share/" + relative);
        }
    }

    function test_welcomeUsesDeclaredPlasmaLogo() {
        const logo = "icons/breeze/places/64/start-here-kde-plasma.svg";
        const locate = relative => relative === logo ? "/usr/share/" + relative : "";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.plasma-welcome.desktop",
            decoration: "go-home"}, locate, false), "/usr/share/" + logo);
    }

    function test_resolvedSmallStockIconDoesNotOverrideApplicationArtwork() {
        const app = "icons/breeze/apps/48/hwinfo.svg";
        const locate = relative => relative === app ? "/usr/share/" + relative : "";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.kinfocenter",
            decoration: "/usr/share/icons/breeze/actions/22/hwinfo.svg"}, locate, false),
            "/usr/share/" + app);
    }

    function test_folderUsesWindowsColorAsset() {
        const relative = "windows-modern/native-assets/icons/places/folder.svg";
        const locate = path => path === relative ? "/usr/share/" + path : "";
        const folder = {url: "file:///home/user/tools", decoration: "folder-symbolic"};
        Tools.clearApplicationIconCache();
        compare(Tools.entryFallbackIcon(folder), "folder");
        compare(Tools.applicationIconSource(folder, locate, false), "/usr/share/" + relative);
        compare(Tools.applicationIconSource({isParent: true, decoration: "folder"}, locate, true), "/usr/share/" + relative);
        compare(Tools.applicationIconSource({isParent: true, url: "applications:/Utilities", decoration: "folder-symbolic"}, locate, false), "/usr/share/" + relative);
        compare(Tools.applicationIconSource({url: "file:///home/user/Documents/", decoration: {name: ""}}, locate, false), "/usr/share/" + relative);
        compare(Tools.applicationIconSource({url: "file:///home/user/Documents", decoration: "inode-directory"}, locate, false), "/usr/share/" + relative);
        verify(!Tools.isFolderEntry({favoriteId: "org.example.app.desktop", decoration: "folder"}));
        Tools.clearApplicationIconCache();
    }

    function test_missingApplicationNeverUsesPrivateMonochromeGlyph() {
        const glyph = "windows-modern/native-assets/icons/apps/org.kde.kdebugsettings.svg";
        const generic = "windows-modern/native-assets/icons/mimetypes/application-x-executable.svg";
        const locate = relative => [glyph, generic].includes(relative) ? "file:///usr/share/" + relative : "";
        compare(Tools.applicationIconSource({favoriteId: "org.kde.kdebugsettings.desktop",
            decoration: {name: ""}}, locate, true), "/usr/share/" + generic);
    }

    function test_missingIconsAndDarkStockFallback() {
        const locate = relative => relative === "icons/breeze-dark/apps/48/accessories-character-map.svg"
            ? "/usr/share/" + relative : "";
        const entry = {favoriteId: "org.kde.kcharselect.desktop", decoration: "accessories-character-map"};
        compare(Tools.applicationIconSource(entry, locate, true),
            "/usr/share/icons/breeze-dark/apps/48/accessories-character-map.svg");
        compare(Tools.entryFallbackIcon(entry), "application-x-executable");
        const missing = {url: "file:///usr/share/applications/org.kde.kjournaldbrowser.desktop"};
        compare(Tools.applicationIconSource(missing, relative => "", false), "application-x-executable");
        compare(Tools.entryFallbackIcon(missing), "application-x-executable");
        compare(Tools.entryFallbackIcon({url: "file:///usr/share/applications/other.desktop"}), "application-x-executable");
        compare(Tools.applicationIconSource({url: "file:///home/user/document.txt"}, locate, false), "text-plain");
        compare(Tools.applicationIconSource({favoriteId: "org.example.app.desktop", decoration: "/tmp/app.png"},
            locate, false), "/tmp/app.png");
    }

    function test_overriddenSymbolicIconNeverBecomesApplicationArtwork() {
        const relative = "windows-modern/native-assets/icons/actions/utilities-terminal-symbolic.svg";
        const locate = path => path === relative ? "/usr/share/" + relative : "";
        const entry = {favoriteId: "org.example.editor.desktop", decoration: "utilities-terminal-symbolic"};
        compare(Tools.applicationIconSource(entry, locate, false), "application-x-executable");
        const pixmap = {name: ""};
        verify(Tools.applicationIconSource({favoriteId: "org.example.custom.desktop",
            decoration: pixmap}, locate, false) === pixmap);
    }

    function test_privateIconFallbackCachesAndInvalidates() {
        const relative = "windows-modern/native-assets/icons/mimetypes/application-x-executable.svg";
        const entry = {favoriteId: "org.kde.kdebugsettings.desktop", decoration: {name: ""}};
        let calls = 0;
        const locate = path => { calls++; return path === relative ? "/usr/share/" + path : ""; };
        compare(Tools.applicationIconSource(entry, locate, false), "/usr/share/" + relative);
        const previous = calls;
        compare(Tools.applicationIconSource(entry, locate, false), "/usr/share/" + relative);
        compare(calls, previous);
        Tools.clearApplicationIconCache();
        Tools.applicationIconSource(entry, locate, false);
        verify(calls > previous);
    }

    function test_explicitWindowsThemePathDoesNotOverrideNonCoreApp() {
        const relative = "icons/breeze/apps/48/hwinfo.svg";
        const locate = path => path === relative ? "/usr/share/" + relative : "";
        const entry = {favoriteId: "org.kde.kinfocenter.desktop",
            decoration: "/usr/share/icons/windows-modern/apps/hwinfo.svg"};
        compare(Tools.applicationIconSource(entry, locate, false), "/usr/share/" + relative);
    }

    function test_resolveOnlyStableUniqueUrl() {
        const apps = [{display: "Editor", url: "file:///usr/share/applications/one.desktop", index: 0},
                      {display: "Editor", url: "file:///usr/share/applications/two.desktop", index: 1},
                      {display: "KRDC", url: "file:///nix/store/abc123-krdc/share/applications/org.kde.krdc.desktop", index: 2}];
        compare(Tools.findAppByUrls(apps, ["file:///usr/share/applications/two.desktop"]).index, 1);
        compare(Tools.findAppByUrls(apps, ["file:///run/current-system/sw/share/applications/org.kde.krdc.desktop"]).index, 2);
        compare(Tools.findAppByUrls(apps, ["applications:org.kde.krdc.desktop"]).index, 2);
        compare(Tools.findAppByUrls(apps, ["Editor"]), null);
        compare(Tools.findAppByUrls(apps, ["file:///home/user/Editor"]), null);
        compare(Tools.findAppByUrls(apps, ["file:///home/user/org.kde.krdc.desktop"]), null);
        compare(Tools.findAppByUrls(apps, []), null);
        compare(Tools.findAppByUrls(apps.concat([apps[0]]), [apps[0].url]), null);
    }
}
