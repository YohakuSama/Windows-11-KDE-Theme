// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Shared by the clock representations in the Plasma QML engine. Do not
// write undeclared properties onto NotificationManager.Server.
const owners = { toast: [], inhibition: [] };

function registerOwner(kind, instance, propertyName) {
    const list = owners[kind];
    if (list.indexOf(instance) === -1)
        list.push(instance);
    instance[propertyName] = list[0] === instance;
}

function unregisterOwner(kind, instance, propertyName) {
    const list = owners[kind];
    const index = list.indexOf(instance);
    if (index < 0)
        return;
    list.splice(index, 1);
    if (index === 0 && list.length > 0)
        list[0][propertyName] = true;
}

// Opening Notification Center must not consume a banner that the user
// cannot see in history. @other is Plasma's non-configurable-app bucket.
function historyCanReplaceBanner(transient, lowPriority, desktopEntry, configurable,
                                 notifyRcName, lowPriorityHistory, blockedApps, blockedServices) {
    if (transient || (lowPriority && !lowPriorityHistory))
        return false;
    const app = String(desktopEntry || (configurable ? "" : "@other"));
    const service = String(notifyRcName || "");
    return !(app && (blockedApps || []).includes(app))
        && !(service && (blockedServices || []).includes(service));
}

// DelegateModelGroup moves change visual order, not the native source row.
function sourceRow(model, count) {
    const row = model ? model.index : undefined;
    return Number.isInteger(row) && row >= 0 && row < count ? row : -1;
}

function sameId(a, b) {
    return a !== undefined && a !== null && b !== undefined && b !== null
        && String(a) === String(b);
}

function revisionTimestamp(created, updated) {
    const update = updated && typeof updated.getTime === "function" ? updated.getTime() : NaN;
    const creation = created && typeof created.getTime === "function" ? created.getTime() : NaN;
    return Number.isFinite(update) ? update : Number.isFinite(creation) ? creation : 0;
}

function toastDuration(rawTimeout, persistent, defaultTimeout, queueWaiting) {
    const fallback = Math.max(1000, Number(defaultTimeout) || 5000);
    const raw = Number(rawTimeout);
    if (persistent || !(raw > 0))
        return fallback;
    return queueWaiting ? Math.min(raw, fallback) : raw;
}

function persistentToast(runningJob, resident, timeout) {
    return !!runningJob || !!resident || Number(timeout) === 0;
}

function shouldRunToastTimer(dialogVisible, presenterReady, runningJob, resident,
                              timeout, hovered, menuOpen, replyFocused, queueWaiting) {
    return !!dialogVisible && !!presenterReady
        && (!persistentToast(runningJob, resident, timeout) || !!queueWaiting)
        && !hovered && !menuOpen && !replyFocused;
}

// KDE's active/expired counters are computed from the filtered source model.
// Unlike Notifications.count, they do not depend on the later flattened proxy.
function notificationCount(active, expired) {
    const a = Number(active);
    const e = Number(expired);
    return (Number.isFinite(a) ? Math.max(0, a) : 0)
        + (Number.isFinite(e) ? Math.max(0, e) : 0);
}

// Verified against 26H2 Build 26300.9974 SystemTray.dll (@0x18012597e..0x1801259db):
// With ShowNotificationIcon=0 (26H2 default), the taskbar bell is hidden when
// Notification Center has 0 notifications and Do Not Disturb is off.
// Whenever notifications exist (count > 0) or DND is active, the bell is shown.
function showBell(configured, horizontal, available, count, inhibited) {
    return !!configured && !!horizontal && !!available
        && (Number(count) > 0 || !!inhibited);
}

// Verified against 26H2 SystemTray.dll .rdata (@0x1b4740..0x1b477c):
// - DND on + count > 0  -> U+F2A8 (wm-notification-snooze-filled-symbolic)
// - DND on + count == 0 -> U+F285 (notifications-disabled-symbolic)
// - DND off + count > 0 -> U+F2A5 (notification-active-symbolic, solid filled bell)
// - DND off + count == 0 -> U+F2A3 (notification-inactive-symbolic, outline bell)
function panelBellIcon(count, inhibited, filledSnoozeAvailable) {
    const hasNotifications = Number(count) > 0;
    if (inhibited) {
        return hasNotifications && filledSnoozeAvailable
            ? "wm-notification-snooze-filled-symbolic"
            : "notifications-disabled-symbolic";
    }
    return hasNotifications ? "notification-active-symbolic" : "notification-inactive-symbolic";
}

function isSystemDaemon(appName, iconName) {
    const rawName = String(appName || "").trim().toLowerCase();
    const rawIcon = String(iconName || "").trim().toLowerCase();
    return rawName === "kded" || rawName === "kded5" || rawName === "kded6"
        || rawName === "kde daemon" || rawName === "plasmashell"
        || rawIcon === "kded" || rawIcon === "kded5" || rawIcon === "kded6"
        || rawIcon === "show_table_column";
}

function normalizeIconIdentifier(raw) {
    let s = String(raw || "").trim().toLowerCase();
    if (s.length === 0) return "";
    const slash = s.lastIndexOf("/");
    if (slash >= 0) s = s.slice(slash + 1);
    for (const ext of [".desktop", ".svgz", ".svg", ".png", ".xpm"]) {
        if (s.endsWith(ext)) {
            s = s.slice(0, -ext.length);
            break;
        }
    }
    if (s.endsWith("-symbolic")) s = s.slice(0, -9);
    return s;
}

function iconIdentifierAliases(raw) {
    const norm = normalizeIconIdentifier(raw);
    if (norm.length === 0) return [];
    const out = [norm];
    if (norm.endsWith("rc") && norm.length > 2) out.push(norm.slice(0, -2));
    const dot = norm.lastIndexOf(".");
    if (dot >= 0 && dot + 1 < norm.length) {
        const tail = norm.slice(dot + 1);
        if (out.indexOf(tail) === -1) out.push(tail);
    }
    return out;
}

function distinctNotificationIcon(iconName, appIconName, desktopEntry, notifyRcName, appName) {
    const ic = String(iconName || "").trim();
    if (ic.length === 0 || isSystemDaemon(appName, ic)) return "";
    const icAliases = iconIdentifierAliases(ic);
    if (icAliases.length === 0) return "";
    if (icAliases[0] === "process-working" || icAliases[0] === "process-working-kde") return "";
    const senderCandidates = [appIconName, desktopEntry, notifyRcName, appName];
    for (const cand of senderCandidates) {
        for (const senderAlias of iconIdentifierAliases(cand)) {
            if (icAliases.indexOf(senderAlias) !== -1) return "";
        }
    }
    return ic;
}
