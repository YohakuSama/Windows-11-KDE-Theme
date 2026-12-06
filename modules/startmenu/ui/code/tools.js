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

// Map Kicker/Start context-menu action identities and known KCM jump-list
// icon names to imported Windows 11 Segoe Fluent native glyph roles.
function jumpListFallbackIconRole(text) {
    const label = String(text || "").replace(/&/g, "").trim().toLowerCase();
    if (!label)
        return "window-new-symbolic";
    if (/(profile|account|配置文件|配置方案|个人资料|账户|账号|プロファイル|프로필)/.test(label))
        return "user-identity-symbolic";
    if (/(private|incognito|inprivate|隐私|无痕|プライベート|시크릿|priv[éea]|приват)/.test(label))
        return "security-medium-symbolic";
    if (/(\btab\b|new\s*tab|标签页|分页|タブ|탭)/.test(label))
        return "tab-new-symbolic";
    if (/(setting|preferenc|configure|设置|首选项)/.test(label))
        return "configure-symbolic";
    return "window-new-symbolic";
}

function actionIconRole(action) {
    if (!action || action.type === "separator")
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
    case "addToPanel":
        return "list-add-symbolic";
    case "editApplication":
        return "document-edit-symbolic";
    case "manageApplication":
        return "edit-delete-symbolic";
    case "_kicker_forgetRecentDocuments":
    case "forget":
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
        return "help-about-symbolic";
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
        if (actionId === "_kicker_jumpListAction")
            return jumpListFallbackIconRole(action.text);
        return "";
    }
    const clean = rawIcon.trim().replace(/\.svg$/i, "").replace(/^.*\//, "");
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
        return "preferences-desktop-theme-symbolic";
    if (clean === "preferences-system-power-management")
        return "battery-symbolic";
    if (clean === "ktip" || clean === "dialog-information")
        return "help-about-symbolic";
    if (clean === "redshift-status-on" || clean === "lighttable")
        return "wm-night-light-symbolic";
    if (clean === "fcitx")
        return "input-keyboard-symbolic";
    if (clean === "bookmark-remove")
        return "window-unpin-symbolic";
    if (clean === "bookmark-new" || clean === "favorite")
        return "window-pin-symbolic";
    return clean;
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
