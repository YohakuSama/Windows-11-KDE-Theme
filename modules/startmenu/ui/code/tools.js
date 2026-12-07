/*
    SPDX-FileCopyrightText: 2013 Aurélien Gâteau <agateau@kde.org>
    SPDX-FileCopyrightText: 2013-2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2017 Ivan Cukic <ivan.cukic@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

.pragma library

// Resolve a stable favorite id for a model entry. Some entries leave
// favoriteId empty (e.g. transient runner results), so fall back to the
// url — both are accepted by the favorites model.
function resolveFavoriteId(favoriteId, url) {
    if (favoriteId !== undefined && favoriteId !== null && favoriteId !== "") {
        return favoriteId;
    }
    if (url !== undefined && url !== null && url !== "") {
        return url.toString();
    }
    return "";
}

function desktopIdFromApplicationUrl(value) {
    const raw = String(value || "").replace(/[?#].*$/, "");
    if (/^applications:\/*/i.test(raw)) {
        const name = raw.replace(/^applications:\/*/i, "").split("/").pop();
        if (/^[A-Za-z0-9_][A-Za-z0-9_.+-]*\.desktop$/i.test(name))
            return name.slice(0, -8);
        return /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/.test(name) ? name : "";
    }
    const match = raw.match(/(?:^|\/)applications\/([A-Za-z0-9_][A-Za-z0-9_.+-]*)\.desktop$/i);
    return match ? match[1] : "";
}

// KRunner service matches expose the real desktop-file URL. Display names
// are localized, non-unique, and are never a valid application identity.
function findAppByUrls(entries, urls) {
    if (!urls || !urls.length) return null;
    const identities = Array.from(urls, url => String(url)).filter(Boolean);
    const matches = entries.filter(entry => {
        const identity = String(entry.url || "");
        return identity && identities.includes(identity);
    });
    if (matches.length === 1) return matches[0];
    if (matches.length > 1) return null;

    // On NixOS and Flatpak, Kicker resolves .desktop symlinks into /nix/store
    // or /var/lib/flatpak/app while KRunner keeps /run/current-system/sw or
    // /exports/share/applications. Fall back to the canonical desktop ID only
    // for genuine application URLs, never arbitrary local files.
    const appIds = Array.from(new Set(identities.map(desktopIdFromApplicationUrl).filter(Boolean)));
    if (!appIds.length) return null;
    const idMatches = entries.filter(entry => {
        const entryId = desktopIdFromApplicationUrl(entry.url) || desktopIdFromApplicationUrl(entry.favoriteId);
        return entryId && appIds.includes(entryId);
    });
    return idMatches.length === 1 ? idMatches[0] : null;
}

// Application identity, not a translated name or a generic icon role,
// controls the small set of Windows app replacements. These six roles
// all have verified Windows artwork in the installed theme.
const windowsApplicationIcons = Object.freeze({
    "org.kde.dolphin": "org.kde.dolphin",
    "org.kde.systemsettings": "org.kde.systemsettings",
    "systemsettings": "org.kde.systemsettings",
    "org.kde.konsole": "org.kde.konsole",
    "org.kde.discover": "org.kde.discover",
    "org.kde.gwenview": "org.kde.gwenview",
    "org.kde.plasma-systemmonitor": "org.kde.plasma-systemmonitor"
});

// Actual Icon= roles from the upstream desktop entries. Kicker can return
// a QIcon whose name is empty or has already been resolved by our global
// theme. Recover these apps' own artwork instead of showing shell glyphs.
const nativeApplicationIcons = Object.freeze({
    "org.kde.drkonqi.coredump.gui": "tools-report-bug",
    "org.kde.plasma.emojier": "preferences-desktop-emoticons",
    "org.kde.kinfocenter": "hwinfo",
    "org.kde.kmenuedit": "kmenuedit",
    "org.kde.kcharselect": "accessories-character-map",
    "org.kde.kdebugsettings": "debug-run",
    "org.kde.khelpcenter": "help-browser",
    "org.kde.kjournaldbrowser": "org.kde.kjournaldbrowser",
    "org.kde.plasma-welcome": "start-here-kde-plasma",
    "org.kde.kdeconnect.app": "kdeconnect",
    "org.kde.kdeconnect.sms": "kdeconnect",
    "org.kde.kbd-layout-viewer": "input-keyboard",
    "org.kde.kwalletmanager": "kwalletmanager",
    "org.kde.kwalletmanager5": "kwalletmanager"
});

function desktopApplicationId(entry) {
    if (!entry || entry.isParent) return "";
    for (const value of [entry.favoriteId, entry.url]) {
        const raw = String(value || "");
        const applicationUrl = /^applications:\/*/i.test(raw);
        const name = raw.replace(/^applications:\/*/i, "")
            .replace(/[?#].*$/, "").split("/").pop();
        if (/^[A-Za-z0-9_][A-Za-z0-9_.+-]*\.desktop$/i.test(name))
            return name.slice(0, -8);
        if (applicationUrl && /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/.test(name))
            return name;
        if (/^(org|com|net|io)\.[A-Za-z0-9_.+-]+$/.test(name) && raw === name)
            return name;
    }
    return "";
}

// Folders and application groups are navigation entries, not desktop apps.
function isFolderEntry(entry) {
    if (!entry || desktopApplicationId(entry)) return false;
    const rawUrl = String(entry.url || "").replace(/[?#].*$/, "");
    if (/^file:\/\/\/.+\/$/i.test(rawUrl)) return true;
    const explicit = localIconPath(entry.decoration);
    const name = namedApplicationIcon(entry.decoration)
        || (explicit ? explicit.split("/").pop().replace(/\.(svgz?|png|xpm)$/i, "") : "");
    return !!entry.isParent || /^(folder(?:[-_].*)?|inode-directory|directory|user-home|user-desktop)$/i.test(name);
}

function entryFallbackIcon(entry) {
    if (isFolderEntry(entry)) return "folder";
    const id = desktopApplicationId(entry);
    return !id && String(entry?.url || "").startsWith("file:")
        ? "text-plain" : "application-x-executable";
}

// Kicker's decoration role is the desktop entry's icon name. Resolve
// installed originals by an explicit path so the global Windows theme
// cannot replace non-core application identities. No artwork is copied,
// no icon theme is changed, and no external process is started.
const originalIconCache = new Map();
function clearApplicationIconCache() {
    originalIconCache.clear();
}

function namedApplicationIcon(source) {
    const name = typeof source === "string" ? source : source?.name;
    return typeof name === "string" && /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/.test(name) ? name : "";
}

// QStandardPaths returns a QUrl in QML. Return an absolute local path
// so ApplicationIcon can read the artwork without a second theme lookup.
function localIconPath(value) {
    const path = String(value || "");
    if (path.startsWith("file:///")) {
        try { return decodeURIComponent(path.slice(7)); } catch (_) { return ""; }
    }
    return path.startsWith("/") ? path : "";
}

function originalApplicationIcon(id, declared, locate, dark) {
    const nativeName = Object.prototype.hasOwnProperty.call(nativeApplicationIcons, id)
        ? nativeApplicationIcons[id] : "";
    const names = Array.from(new Set([nativeName, id, id.replace(/^org\.kde\./, ""), declared].filter(name =>
        typeof name === "string" && /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/.test(name))));
    if (!names.length) return "";
    const key = (dark ? "dark:" : "light:") + names.join("|");
    if (originalIconCache.has(key)) return originalIconCache.get(key);

    function at(directory, extensions) {
        for (const name of names) {
            for (const ext of extensions) {
                const found = localIconPath(locate(directory + "/" + name + "." + ext));
                if (found) return found;
            }
        }
        return "";
    }

    // Scalable native assets first, then raster sizes suitable for both
    // the 24/32 DIP lists and high-DPI grids. Respect XDG data directories.
    let path = at("icons/hicolor/scalable/apps", ["svg", "svgz", "png"]);
    for (const size of [64, 128, 48, 256, 32, 96, 192, 24, 22, 16, 512]) {
        if (path) break;
        path = at("icons/hicolor/" + size + "x" + size + "/apps", ["png", "svg", "svgz"]);
    }
    // Plasma Welcome declares a distribution/desktop logo in Places,
    // not a home/navigation action. Recover that exact upstream role.
    if (!path && nativeName === "start-here-kde-plasma") {
        path = at("icons/hicolor/scalable/places", ["svg", "svgz", "png"]);
        for (const size of [64, 128, 48, 256, 32, 96]) {
            if (path) break;
            path = at("icons/hicolor/" + size + "x" + size + "/places", ["png", "svg", "svgz"]);
        }
    }
    if (!path) path = at("pixmaps", ["svg", "png", "xpm"]);
    // Some KDE tools declare a stock Breeze application icon rather
    // than installing one in hicolor. Use their installed default only,
    // with the matching light/dark variant, not a bundled replacement.
    const themes = dark ? ["breeze-dark", "breeze"] : ["breeze"];
    // Search actual application artwork in both theme variants before any
    // small action glyph. A missing dark app asset must not select a dark
    // action icon while a full-size stock app asset exists in Breeze.
    const appDirectories = ["apps/48", "apps/64", "apps/32", "apps/scalable", "apps/96", "apps/128", "devices/64", "preferences/32"];
    if (nativeName === "start-here-kde-plasma")
        appDirectories.push("places/64", "places/48", "places/32", "places/scalable");
    for (const directories of [appDirectories,
            ["apps/24", "apps/22", "apps/16", "preferences/22",
                "devices/48", "devices/32", "devices/22", "places/32", "places/22", "actions/32", "actions/22", "actions/16"]]) {
        for (const theme of themes) {
            for (const directory of directories) {
                if (path) break;
                path = at("icons/" + theme + "/" + directory, ["svg", "svgz", "png"]);
            }
            if (path) break;
        }
        if (path) break;
    }
    if (!path) path = at("icons/hicolor/symbolic/apps", ["svg", "svgz"]);

    // Bound the shared cache; refresh the model on install/remove.
    if (originalIconCache.size >= 512) originalIconCache.clear();
    originalIconCache.set(key, path);
    return path;
}

function privateApplicationIcon(name, locate, contexts = ["apps", "mimetypes", "actions", "categories", "devices", "status", "places"]) {
    // Share the bounded cache and its existing model/theme invalidation.
    // Repeated grid/list delegates must not repeat seven filesystem lookups.
    const key = "private:" + contexts.join(",") + ":" + name;
    if (originalIconCache.has(key)) return originalIconCache.get(key);
    let result = "";
    for (const context of contexts) {
        result = localIconPath(locate("windows-modern/native-assets/icons/" + context + "/" + name + ".svg"));
        if (result) break;
    }
    if (originalIconCache.size >= 512) originalIconCache.clear();
    originalIconCache.set(key, result);
    return result;
}

function applicationFallbackSource(entry, locate) {
    const role = entryFallbackIcon(entry);
    return privateApplicationIcon(role, locate)
        || privateApplicationIcon("application-x-executable", locate) || role;
}

function isWindowsThemeIconPath(path) {
    return /\/(?:icons\/windows-modern(?:-light)?|windows-modern\/native-assets\/icons(?:-light)?)\//i.test(path);
}

function applicationIconSource(entry, locate, dark) {
    if (!entry) return applicationFallbackSource(entry, locate);
    const id = desktopApplicationId(entry);
    const declared = entry.decoration;
    if (Object.prototype.hasOwnProperty.call(windowsApplicationIcons, id))
        return windowsApplicationIcons[id];

    // Use the Windows color folder asset, not a monochrome shell glyph.
    if (isFolderEntry(entry)) {
        const role = namedApplicationIcon(declared);
        const folderRole = role && !role.endsWith("-symbolic")
            ? role : "folder";
        return privateApplicationIcon(folderRole, locate, ["places"])
            || privateApplicationIcon("folder", locate, ["places"]) || "folder";
    }

    // An absolute app-owned path is authoritative, but an absolute path
    // to our global icon theme is still an override, not an app identity.
    const explicit = localIconPath(declared);
    const resolvedStockIcon = !!id && /\/icons\/breeze(?:-dark)?\//i.test(explicit);
    if (explicit && !isWindowsThemeIconPath(explicit) && !resolvedStockIcon) return explicit;
    const name = namedApplicationIcon(declared)
        || (explicit ? explicit.split("/").pop().replace(/\.(svgz?|png|xpm)$/i, "") : "");
    if (typeof declared === "string" && /^(qrc:|image:|https?:)/.test(declared))
        return declared;

    // Non-application file entries keep their real file type; prefer an
    // existing Windows MIME resource, never a generic application glyph.
    if (!id && name && String(entry.url || "").startsWith("file:")) {
        const mime = privateApplicationIcon(name.replace(/-symbolic$/, ""), locate, ["mimetypes"]);
        return mime || declared || applicationFallbackSource(entry, locate);
    }

    // The decoration role may be a QIcon already resolved through our
    // global theme. It must not bypass the lookup of an app's own artwork.
    if (id || name) {
        const native = originalApplicationIcon(id, name, locate, dark);
        if (native) return native;
    }
    if (resolvedStockIcon) return explicit;
    // Never fall back to a Windows action glyph for a non-core app.
    // For known desktop roles, failure to find the original is a genuine
    // missing-artwork case. Otherwise preserve app-provided pixmaps and
    // named icons that our theme does not override.
    if (Object.prototype.hasOwnProperty.call(nativeApplicationIcons, id)
            || (explicit && isWindowsThemeIconPath(explicit))
            || (name && privateApplicationIcon(name, locate)))
        return applicationFallbackSource(entry, locate);
    return declared || applicationFallbackSource(entry, locate);
}

// Build the full context-menu action list for an app: the app's own
// actions (Run in terminal, Uninstall, …) followed by a pin/unpin
// favorite action.  Used by both the All Apps list and search results so
// the right-click menu is identical for the same app in either place.
function buildAppActions(i18n, favoriteModel, favoriteId, url, actionList) {
    var acts = [];

    if (actionList && actionList.length > 0) {
        for (var i = 0; i < actionList.length; i++) {
            acts.push(actionList[i]);
        }
    }

    var favId = resolveFavoriteId(favoriteId, url);
    var favActions = createFavoriteActions(i18n, favoriteModel, favId);
    if (favActions) {
        if (acts.length > 0) acts.push({ "type": "separator" });
        acts = acts.concat(favActions);
    }

    return acts;
}

function createFavoriteActions(i18n, favoriteModel, favoriteId) {
    if (!favoriteModel || !favoriteModel.enabled || !favoriteId) {
        return null;
    }

    if (favoriteModel.activities === undefined
        || !favoriteModel.activities.hasOwnProperty("runningActivities")
        || favoriteModel.activities.runningActivities.length <= 1) {

        var action = {};

        if (favoriteModel.isFavorite(favoriteId)) {
            action.text = i18n("Remove from Favorites");
            action.icon = "window-unpin-symbolic";
            action.actionId = "_kicker_favorite_remove";
        } else if (favoriteModel.maxFavorites === -1
                   || favoriteModel.count < favoriteModel.maxFavorites) {
            action.text = i18n("Add to Favorites");
            action.icon = "window-pin-symbolic";
            action.actionId = "_kicker_favorite_add";
        } else {
            return null;
        }

        action.actionArgument = { favoriteModel: favoriteModel, favoriteId: favoriteId };

        return [action];
    }

    var actions = [];
    var linkedActivities = favoriteModel.linkedActivitiesFor(favoriteId);
    var activities = favoriteModel.activities.runningActivities;

    var linkedToAllActivities = linkedActivities.indexOf(":global") !== -1;

    actions.push({
        text: i18n("On All Activities"),
        checkable: true,
        actionId: linkedToAllActivities
            ? "_kicker_favorite_remove_from_activity"
            : "_kicker_favorite_set_to_activity",
        checked: linkedToAllActivities,
        actionArgument: {
            favoriteModel: favoriteModel,
            favoriteId: favoriteId,
            favoriteActivity: ""
        }
    });

    var addActivityItem = function (activityId, activityName) {
        var linkedToThisActivity = linkedActivities.indexOf(activityId) !== -1;

        actions.push({
            text: activityName,
            checkable: true,
            checked: linkedToThisActivity && !linkedToAllActivities,
            actionId: linkedToAllActivities
                ? "_kicker_favorite_set_to_activity"
                : linkedToThisActivity
                    ? "_kicker_favorite_remove_from_activity"
                    : "_kicker_favorite_add_to_activity",
            actionArgument: {
                favoriteModel: favoriteModel,
                favoriteId: favoriteId,
                favoriteActivity: activityId
            }
        });
    };

    addActivityItem(favoriteModel.activities.currentActivity,
                    i18n("On the Current Activity"));

    actions.push({ "type": "separator", "actionId": "_kicker_favorite_separator" });

    activities.forEach(function (activityId) {
        addActivityItem(activityId, favoriteModel.activityNameForId(activityId));
    });

    return [{
        text: i18n("Show in Favorites"),
        icon: "window-pin-symbolic",
        subActions: actions
    }];
}

const kcmPluginRoles = Object.freeze({
    "kcm_about-distro": "dialog-information-symbolic",
    "kcm_access": "preferences-desktop-accessibility-symbolic",
    "kcm_activities": "preferences-desktop-activities-symbolic",
    "kcm_animations": "preferences-desktop-animations-symbolic",
    "kcm_app-permissions": "preferences-security-symbolic",
    "kcm_audiocd": "media-optical-audio-symbolic",
    "kcm_autostart": "system-run-symbolic",
    "kcm_baloofile": "preferences-desktop-baloo-symbolic",
    "kcm_bluetooth": "preferences-system-bluetooth-symbolic",
    "kcm_bolt": "preferences-desktop-thunderbolt-symbolic",
    "kcm_breezedecoration": "preferences-system-windows-symbolic",
    "kcm_cddb": "media-optical-audio-symbolic",
    "kcm_cellular_network": "smartphone-symbolic",
    "kcm_clock": "preferences-system-time-symbolic",
    "kcm_colord": "preferences-desktop-color-symbolic",
    "kcm_colors": "preferences-desktop-color-symbolic",
    "kcm_componentchooser": "preferences-desktop-default-applications-symbolic",
    "kcm_cursortheme": "preferences-desktop-cursors-symbolic",
    "kcm_desktoppaths": "system-file-manager-symbolic",
    "kcm_desktoptheme": "plasma-symbolic",
    "kcm_disks": "preferences-smart-status-symbolic",
    "kcm_energyinfo": "preferences-system-power-management-symbolic",
    "kcm_feedback": "preferences-desktop-feedback-symbolic",
    "kcm_filetypes": "preferences-desktop-filetype-association-symbolic",
    "kcm_fontinst": "preferences-desktop-font-installer-symbolic",
    "kcm_fonts": "preferences-desktop-font-symbolic",
    "kcm_gamecontroller": "preferences-desktop-gaming-symbolic",
    "kcm_icons": "preferences-desktop-icons-symbolic",
    "kcm_kaccounts": "preferences-online-accounts-symbolic",
    "kcm_kamera": "camera-photo-symbolic",
    "kcm_kded": "preferences-system-session-services-symbolic",
    "kcm_keyboard": "preferences-desktop-keyboard-symbolic",
    "kcm_keys": "preferences-desktop-keyboard-shortcut-symbolic",
    "kcm_krdpserver": "preferences-system-network-remote-symbolic",
    "kcm_krunnersettings": "plasma-search-symbolic",
    "kcm_kscreen": "preferences-desktop-display-randr-symbolic",
    "kcm_kwin_effects": "preferences-desktop-effects-symbolic",
    "kcm_kwin_scripts": "preferences-system-windows-actions-symbolic",
    "kcm_kwin_virtualdesktops": "preferences-desktop-virtual-symbolic",
    "kcm_kwindecoration": "window-symbolic",
    "kcm_kwinoptions": "preferences-system-windows-actions-symbolic",
    "kcm_kwinrules": "preferences-system-windows-actions-symbolic",
    "kcm_kwintabbox": "preferences-system-tabbox-symbolic",
    "kcm_kwinxwayland": "window-symbolic",
    "kcm_landingpage": "preferences-desktop-symbolic",
    "kcm_lookandfeel": "preferences-desktop-theme-global-symbolic",
    "kcm_memory": "memory-symbolic",
    "kcm_mobile_hotspot": "network-wireless-hotspot-symbolic",
    "kcm_mobile_power": "preferences-system-power-management-symbolic",
    "kcm_mobile_wifi": "network-wireless-symbolic",
    "kcm_mobile_wired": "network-wired-symbolic",
    "kcm_mouse": "preferences-desktop-mouse-symbolic",
    "kcm_netpref": "preferences-system-network-connection-symbolic",
    "kcm_networkmanagement": "preferences-system-network-symbolic",
    "kcm_nightlight": "wm-night-light-symbolic",
    "kcm_nighttime": "lighttable-symbolic",
    "kcm_notifications": "preferences-desktop-notification-bell-symbolic",
    "kcm_pci": "hwinfo-symbolic",
    "kcm_plasmakeyboard": "input-keyboard-virtual-symbolic",
    "kcm_plasmalogin": "preferences-system-login-symbolic",
    "kcm_plasmasearch": "plasma-search-symbolic",
    "kcm_powerdevilprofilesconfig": "preferences-system-power-management-symbolic",
    "kcm_printer_manager": "preferences-devices-printer-symbolic",
    "kcm_proxy": "preferences-system-network-proxy-symbolic",
    "kcm_pulseaudio": "preferences-desktop-sound-symbolic",
    "kcm_push_notifications": "network-connect-symbolic",
    "kcm_qtquicksettings": "preferences-desktop-effects-symbolic",
    "kcm_recentfiles": "document-open-recent-symbolic",
    "kcm_regionandlang": "preferences-desktop-locale-symbolic",
    "kcm_samba": "preferences-system-network-sharing-symbolic",
    "kcm_screenlocker": "preferences-desktop-user-password-symbolic",
    "kcm_sddm": "preferences-system-login-symbolic",
    "kcm_smserver": "system-log-out-symbolic",
    "kcm_solid_actions": "drive-removable-media-symbolic",
    "kcm_soundtheme": "wm-start-music-symbolic",
    "kcm_spellchecking": "tools-check-spelling-symbolic",
    "kcm_splashscreen": "preferences-system-splash-symbolic",
    "kcm_style": "preferences-desktop-default-applications-symbolic",
    "kcm_tablet": "preferences-desktop-tablet-symbolic",
    "kcm_touchpad": "preferences-desktop-touchpad-symbolic",
    "kcm_touchscreen": "preferences-desktop-touchscreen-symbolic",
    "kcm_trash": "user-trash-symbolic",
    "kcm_updates": "system-software-update-symbolic",
    "kcm_usb": "drive-removable-media-usb-pendrive-symbolic",
    "kcm_users": "preferences-system-users-symbolic",
    "kcm_vaapi": "video-display-symbolic",
    "kcm_virtualkeyboard": "input-keyboard-virtual-symbolic",
    "kcm_vulkan": "video-display-symbolic",
    "kcm_wallpaper": "preferences-desktop-wallpaper-symbolic",
    "kcm_wayland": "window-symbolic",
    "kcm_webshortcuts": "preferences-web-browser-shortcuts-symbolic",
    "kcm_workspace": "preferences-desktop-symbolic"
});

function kcmPluginIdFromUrl(value) {
    const raw = String(value || "").trim().replace(/[?#].*$/, "");
    if (!raw)
        return "";
    if (/^systemsettings:\/*/i.test(raw)) {
        const seg = raw.replace(/^systemsettings:\/*/i, "").split("/").filter(Boolean).pop() || "";
        return seg.replace(/\.desktop$/i, "").toLowerCase();
    }
    const id = desktopIdFromApplicationUrl(raw);
    return /^kcm_[a-z0-9_.-]+$/i.test(id) ? id.toLowerCase() : "";
}

function kcmPluginIconRole(pluginId) {
    const key = String(pluginId || "").trim().replace(/\.desktop$/i, "").toLowerCase();
    if (!key)
        return "";
    if (Object.prototype.hasOwnProperty.call(kcmPluginRoles, key))
        return kcmPluginRoles[key];
    return /^kcm_/.test(key) ? "preferences-system-symbolic" : "";
}

function searchResultGlyphRole(entry) {
    if (!entry)
        return "";
    const kcmId = kcmPluginIdFromUrl(entry.url) || kcmPluginIdFromUrl(entry.favoriteId);
    if (kcmId)
        return kcmPluginIconRole(kcmId);
    return "";
}

// Map Kicker/Start context-menu action identities and known KCM jump-list
// icon names to imported Windows 11 Segoe Fluent native glyph roles.
function jumpListFallbackIconRole(text, actionKey) {
    const label = String(text || "").replace(/&/g, "").trim().toLowerCase();
    const key = String(actionKey || "").trim().toLowerCase();
    const combined = key ? (key + " " + label) : label;
    if (!combined)
        return "window-new-symbolic";
    if (/(private|incognito|inprivate|隐私|隐身|无痕|プライベート|시크릿|priv[éea]|приват)/.test(combined))
        return "wm-inprivate-symbolic";
    if (/(\bcommunity\b|社区|社群|论坛)/.test(combined))
        return "preferences-desktop-feedback-symbolic";
    if (/(\bfriends?\b|好友|朋友)/.test(combined))
        return "preferences-system-users-symbolic";
    if (/(profile|account|配置文件|配置方案|个人资料|账户|账号|プロファイル|프로필)/.test(combined))
        return "user-identity-symbolic";
    if (/(record|screencast|录制|录像)/.test(combined)) {
        if (/(rectangular|region|矩形|区域)/.test(combined))
            return "media-record-symbolic";
        if (/(window|窗口)/.test(combined))
            return "preferences-desktop-animations-symbolic";
        return "camera-video-symbolic";
    }
    if (/(rectangular|region|crop|矩形|区域)/.test(combined))
        return "transform-crop-symbolic";
    if (/(cursor|pointer|光标|指针)/.test(combined))
        return "preferences-desktop-cursors-symbolic";
    if (/(active\s*window|windowshot|活动窗口|当前窗口)/.test(combined))
        return "window-symbolic";
    if (/(entire\s*desktop|whole\s*desktop|fullscreenscreenshot|整个桌面|全桌面)/.test(combined))
        return "view-fullscreen-symbolic";
    if (/(fullscreen|full\s*screen|current\s*monitor|big\s*picture|当前显示器|大屏幕|全屏)/.test(combined))
        return "video-display-symbolic";
    if (/(screenshot|capture|截图|捕获|拍照)/.test(combined))
        return "camera-photo-symbolic";
    if (/(\bstore\b|\bshop\b|商店|商城)/.test(combined))
        return "applications-all-symbolic";
    if (/(\blibrary\b|游戏库|^库$|\s库$)/.test(combined))
        return "preferences-desktop-gaming-symbolic";
    if (/(\bservers?\b|服务器)/.test(combined))
        return "network-wired-symbolic";
    if (/(\bnews\b|新闻|资讯)/.test(combined))
        return "view-list-details-symbolic";
    if (/(\btab\b|new\s*tab|标签页|分页|タブ|탭)/.test(combined))
        return "tab-new-symbolic";
    if (/(setting|preferenc|configure|设置|首选项)/.test(combined))
        return "configure-symbolic";
    if (/(update|更新)/.test(combined))
        return "update-low-symbolic";
    return "window-new-symbolic";
}

function normalizeShellMenuIconRole(clean, actionText, storageId) {
    if (storageId) {
        const byKcm = kcmPluginIconRole(storageId);
        if (byKcm)
            return byKcm;
    }
    const label = String(actionText || "").replace(/&/g, "").trim().toLowerCase();
    if (clean === "input-keyboard"
            && /(屏幕键盘|虚拟键盘|触控键盘|on-screen\s*keyboard|virtual\s*keyboard|touch\s*keyboard|화면\s*키보드|スクリーン\s*キーボード|bildschirmtastatur|clavier\s*visuel|teclado\s*en\s*pantalla)/.test(label))
        return "input-keyboard-virtual-symbolic";
    if (clean === "preferences-system-time"
            && /(最近文件|近期文件|recent\s*files)/.test(label))
        return "document-open-recent-symbolic";
    if (clean === "preferences-desktop-locale"
            && /(renderer|qtquick|渲染)/.test(label))
        return "preferences-desktop-effects-symbolic";
    if (clean === "system-run"
            && /(device\s*actions|设备操作)/.test(label))
        return "drive-removable-media-symbolic";
    if (clean === "krunner" || clean === "org.kde.krunner" || clean === "plasma-search" || clean === "baloo")
        return "plasma-search-symbolic";
    if (clean === "dolphin" || clean === "org.kde.dolphin" || clean === "system-file-manager")
        return "system-file-manager-symbolic";
    if (clean === "konsole" || clean === "org.kde.konsole" || clean === "yakuake" || clean === "org.kde.yakuake" || clean === "terminal" || clean === "utilities-terminal")
        return "utilities-terminal-symbolic";
    if (clean === "systemsettings" || clean === "org.kde.systemsettings" || clean === "preferences-system")
        return "preferences-system-symbolic";
    if (clean === "discover" || clean === "org.kde.discover" || clean === "plasmadiscover" || clean === "software-store" || clean === "system-software-install")
        return "applications-all-symbolic";
    if (clean === "plasma-systemmonitor" || clean === "org.kde.plasma-systemmonitor" || clean === "ksysguard" || clean === "utilities-system-monitor")
        return "speedometer-symbolic";
    if (clean === "gwenview" || clean === "org.kde.gwenview" || clean === "multimedia-photo-viewer" || clean === "accessories-image-viewer")
        return "insert-image-symbolic";
    if (clean === "preferences-desktop-theme-global")
        return "preferences-desktop-theme-global-symbolic";
    if (clean === "preferences-desktop-theme")
        return "preferences-desktop-theme-symbolic";
    if (clean === "preferences-desktop-plasma-theme")
        return "plasma-symbolic";
    if (clean === "preferences-desktop-theme-applications")
        return "preferences-desktop-default-applications-symbolic";
    if (clean === "preferences-desktop-theme-windowdecorations" || clean === "xorg" || clean === "wayland")
        return "window-symbolic";
    if (clean === "view-private" || clean === "view-private-symbolic")
        return "wm-inprivate-symbolic";
    if (clean === "preferences-system-power-management")
        return "preferences-system-power-management-symbolic";
    if (clean === "ktip" || clean === "dialog-information")
        return "dialog-information-symbolic";
    if (clean === "redshift-status-on")
        return "wm-night-light-symbolic";
    if (clean === "lighttable")
        return "lighttable-symbolic";
    if (clean === "emblem-music-symbolic" || clean === "emblem-music")
        return "wm-start-music-symbolic";
    if (clean === "update-low" || clean === "update-medium" || clean === "update-high" || clean === "update-none")
        return "update-low-symbolic";
    if (clean === "fcitx" || clean === "org.fcitx.fcitx5")
        return "input-keyboard-symbolic";
    if (clean === "bookmark-remove")
        return "window-unpin-symbolic";
    if (clean === "bookmark-new" || clean === "favorite")
        return "window-pin-symbolic";
    return clean;
}

function actionIconRole(action) {
    if (!action || action.type === "separator" || action.type === "title")
        return "";
    if (action.checkable)
        return action.checked ? "emblem-ok-symbolic" : "";

    const actionId = typeof action.actionId === "string" ? action.actionId : "";
    switch (actionId) {
    case "_kicker_favorite_remove":
        return "window-unpin-symbolic";
    case "_kicker_favorite_add":
    case "addToTaskManager":
        return "window-pin-symbolic";
    case "addToDesktop":
        return "wm-add-desktop-symbolic";
    case "addToPanel":
        return "window-symbolic";
    case "editApplication":
        return "document-edit-symbolic";
    case "manageApplication":
        return "edit-delete-symbolic";
    case "_kicker_forgetRecentDocuments":
        return "wm-clear-recent-symbolic";
    case "forget":
        return "wm-forget-item-symbolic";
    case "forgetAll":
        return "edit-clear-history-symbolic";
    case "_kicker_fileItem_openWith":
        return "system-run-symbolic";
    case "_milou_open":
        return "document-open-symbolic";
    case "openNewWindow":
    case "new-window":
        return "window-new-symbolic";
    case "new-tab":
        return "tab-new-symbolic";
    case "_kicker_fileItem_properties":
        return "document-properties-symbolic";
    case "hideApplication":
        return "view-hidden-symbolic";
    case "unhideSiblingApplications":
    case "unhideChildApplications":
        return "view-visible-symbolic";
    case "_kicker_recentDocument":
        return "";
    default:
        break;
    }

    const rawIcon = namedApplicationIcon(action.icon)
        || (typeof action.icon === "string"
            ? action.icon
            : (typeof action.iconName === "string" ? action.iconName : ""));
    if (!rawIcon) {
        if (actionId || (Array.isArray(action.subActions) && action.subActions.length > 0))
            return jumpListFallbackIconRole(action.text, actionId);
        return "";
    }
    const clean = rawIcon.trim().replace(/\.svg$/i, "").replace(/^.*\//, "");
    return normalizeShellMenuIconRole(clean, action.text, "");
}

function triggerAction(model, index, actionId, actionArgument) {
    if (actionId.indexOf("_kicker_favorite_") === 0) {
        handleFavoriteAction(actionId, actionArgument);
        return;
    }

    if (model && typeof model.trigger === "function") {
        return model.trigger(index, actionId, actionArgument) === true;
    }

    return false;
}

function handleFavoriteAction(actionId, actionArgument) {
    if (!actionArgument) return;

    var favoriteId = actionArgument.favoriteId;
    var favoriteModel = actionArgument.favoriteModel;

    if (favoriteModel === null || favoriteId === null) {
        return;
    }

    if (actionId === "_kicker_favorite_remove") {
        favoriteModel.removeFavorite(favoriteId);
    } else if (actionId === "_kicker_favorite_add") {
        favoriteModel.addFavorite(favoriteId);
    } else if (actionId === "_kicker_favorite_remove_from_activity") {
        favoriteModel.removeFavoriteFrom(favoriteId, actionArgument.favoriteActivity);
    } else if (actionId === "_kicker_favorite_add_to_activity") {
        favoriteModel.addFavoriteTo(favoriteId, actionArgument.favoriteActivity);
    } else if (actionId === "_kicker_favorite_set_to_activity") {
        favoriteModel.setFavoriteOn(favoriteId, actionArgument.favoriteActivity);
    }
}
