/*
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Window
import QtCore
import Qt5Compat.GraphicalEffects

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager

import "code/popupGeometry.js" as PopupGeometry
import "code/clockMetrics.js" as ClockMetrics
import "code/controlMetrics.js" as ControlMetrics
import "code/notificationPresentation.js" as NotificationPresentation
import "nativeAssetCache.js" as NativeAssets

// 1:1 Windows 11 26H2 Live Desktop Toast Presenter (364 DIP wide, 8px rounded Acrylic,
// bottom-right 12 DIP margin, Fluent ··· and ×, right-click menu, hover-pause, swipe-dismiss).
Item {
    id: toastHost
    objectName: "wmToastManager"
    width: parent ? parent.width : 1
    height: parent ? parent.height : 1

    required property var clockApplet
    required property var anchorItem
    required property rect panelGeometry

    readonly property var settings: clockApplet.notificationSettings
    readonly property bool inhibited: clockApplet.notificationsInhibited
    property bool effectiveInhibited: inhibited
    readonly property bool flyoutOpen: clockApplet.flyoutOpen
    readonly property var anchorWindow: anchorItem ? anchorItem.Window.window : null
    readonly property var splitBlurProvider: clockApplet.splitBlurProvider
    readonly property bool allowSplitAcrylic: clockApplet.allowSplitAcrylic
    readonly property int visibleToastLimit: 3
    readonly property bool queueWaiting: popupModel.count > visibleToastLimit
    property var seenUpdatedById: ({})
    property var selfDismissedIds: ({})
    property double lastFallbackSoundMs: 0
    property string lastAbsorbedSoundKey: ""

    function playToastSound(idx, senderName) {
        if (!idx || !idx.valid)
            return;
        const audioHost = toastHost.splitBlurProvider || toastHost.clockApplet?.popupCoordinator;
        if (audioHost && typeof audioHost.soundsEnabled === "function" && !audioHost.soundsEnabled())
            return;
        if (toastHost.inhibited && (toastHost.settings.notificationSoundsInhibited
                || !!toastHost.clockApplet?.focusSession?.running
                || !toastHost.effectiveInhibited))
            return;
        if (Number(popupModel.data(idx, NotificationManager.Notifications.TypeRole))
                === Number(NotificationManager.Notifications.JobType))
            return;
        const hints = popupModel.data(idx, NotificationManager.Notifications.HintsRole) || ({});
        if (hints["suppress-sound"] === true)
            return;
        const soundName = String(hints["sound-name"] || "").trim();
        const soundFile = String(hints["sound-file"] || "").trim();
        if (soundName.length > 0 || soundFile.length > 0) {
            popupModel.playSoundHint(idx);
            return;
        }
        // KDE KNotification clients already evaluate their .notifyrc sound rules.
        const notifyRcName = String(popupModel.data(idx, NotificationManager.Notifications.NotifyRcNameRole) || "").trim();
        if (notifyRcName.length > 0)
            return;
        const urgency = Number(popupModel.data(idx, NotificationManager.Notifications.UrgencyRole));
        if (urgency === Number(NotificationManager.Notifications.LowUrgency))
            return;
        const now = Date.now();
        if (now - toastHost.lastFallbackSoundMs < 350)
            return;
        if (audioHost && typeof audioHost.playNotificationSound === "function") {
            toastHost.lastFallbackSoundMs = now;
            audioHost.playNotificationSound("message-new-instant", String(senderName || ""));
        }
    }

    function seedReplacementCache() {
        const next = ({});
        for (let r = 0; r < replacementWatcher.count; ++r) {
            const idx = replacementWatcher.index(r, 0);
            if (!idx.valid) continue;
            const id = replacementWatcher.data(idx, NotificationManager.Notifications.IdRole);
            if (id === undefined || id === null) continue;
            const updated = replacementWatcher.data(idx, NotificationManager.Notifications.UpdatedRole);
            const ms = updated && typeof updated.getTime === "function" ? updated.getTime() : 0;
            next[String(id)] = Number.isFinite(ms) ? ms : 0;
        }
        toastHost.seenUpdatedById = next;
    }

    function normalizePriorityEntries(rawList, kind) {
        const out = [];
        for (const raw of (rawList || [])) {
            let s = String(raw || "").trim();
            if (s.length === 0 || s.startsWith("name:")) continue;
            if (kind === "app") {
                if (s.startsWith("svc:")) continue;
                if (s.startsWith("app:")) s = s.slice(4).trim();
            } else {
                if (s.startsWith("app:")) continue;
                if (s.startsWith("svc:")) s = s.slice(4).trim();
            }
            if (s.length > 0 && out.indexOf(s) === -1)
                out.push(s);
        }
        return out;
    }

    onInhibitedChanged: {
        if (inhibited) {
            if (ownsPresenter)
                toastRoot.absorbBanners(true);
            effectiveInhibited = true;
        } else {
            effectiveInhibited = false;
        }
    }

    onFlyoutOpenChanged: {
        if (flyoutOpen && ownsPresenter) {
            Qt.callLater(() => {
                if (toastHost.flyoutOpen && toastHost.ownsPresenter)
                    toastRoot.absorbBanners(false);
            });
        }
    }

    onAnchorWindowChanged: syncPopupModelWindow()

    function syncPopupModelWindow() {
        if ((popupModel.showNotifications || popupModel.showJobs) && toastHost.anchorWindow) {
            if (popupModel.window !== toastHost.anchorWindow)
                popupModel.window = toastHost.anchorWindow;
        }
    }

    Win11Palette { id: wmColors }
    readonly property alias themePalette: wmColors
    readonly property bool verticalPanel: Plasmoid.location === PlasmaCore.Types.LeftEdge
        || Plasmoid.location === PlasmaCore.Types.RightEdge
    readonly property rect outputGeometry: PopupGeometry.resolveScreenGeometry(
        anchorItem ? anchorItem.Window.window : null,
        clockApplet ? clockApplet.panelContainment : null, Plasmoid.screenGeometry)

    function isSystemDaemon(appName, iconName) {
        return NotificationPresentation.isSystemDaemon(appName, iconName);
    }

    function distinctNotificationIcon(iconName, appIconName, desktopEntry, notifyRcName, appName) {
        return NotificationPresentation.distinctNotificationIcon(
            iconName, appIconName, desktopEntry, notifyRcName, appName);
    }

    function displaySenderName(appName, iconName) {
        if (NotificationPresentation.isSystemDaemon(appName, iconName))
            return i18n("System");
        return appName || i18n("Notification");
    }

    function resolveNativeIcon(role) {
        return NativeAssets.resolveDirectRole(
            role,
            rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile),
            ["actions", "status"]);
    }

    // The shared registry transfers presentation to a surviving clock when
    // a panel representation is removed or rebuilt.
    property bool ownsPresenter: false
    Component.onCompleted: {
        NotificationPresentation.registerOwner("toast", toastHost, "ownsPresenter");
        syncPopupModelWindow();
    }
    Component.onDestruction: NotificationPresentation.unregisterOwner("toast", toastHost, "ownsPresenter")

    NotificationManager.Notifications {
        id: popupModel
        // Keep waiting notifications in the model; only load three visual cards.
        limit: 0
        showExpired: false
        showDismissed: false
        showNotifications: toastHost.ownsPresenter && toastHost.clockApplet.notificationsAvailable
        showJobs: toastHost.ownsPresenter && toastHost.settings.jobsInNotifications
        onShowNotificationsChanged: toastHost.syncPopupModelWindow()
        onShowJobsChanged: toastHost.syncPopupModelWindow()
        showAddedDuringInhibition: false
        ignoreBlacklistDuringInhibition: false
        sortMode: NotificationManager.Notifications.SortByDate
        // Oldest creation time first, without urgency buckets.
        sortOrder: Qt.AscendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        blacklistedDesktopEntries: toastHost.settings.popupBlacklistedApplications
        blacklistedNotifyRcNames: toastHost.settings.popupBlacklistedServices
        whitelistedDesktopEntries: toastHost.effectiveInhibited
            ? (toastHost.settings.doNotDisturbPopupWhitelistedApplications || []).concat(
                toastHost.normalizePriorityEntries(Plasmoid.configuration.highPriorityApplications, "app"))
            : []
        whitelistedNotifyRcNames: toastHost.effectiveInhibited
            ? (toastHost.settings.doNotDisturbPopupWhitelistedServices || []).concat(
                toastHost.normalizePriorityEntries(Plasmoid.configuration.highPriorityApplications, "svc"))
            : []
        urgencies: {
            if (toastHost.effectiveInhibited) {
                return toastHost.settings.criticalPopupsInDoNotDisturbMode
                    ? NotificationManager.Notifications.CriticalUrgency : 0;
            }
            return NotificationManager.Notifications.CriticalUrgency
                | NotificationManager.Notifications.NormalUrgency
                | (toastHost.settings.lowPriorityPopups ? NotificationManager.Notifications.LowUrgency : 0);
        }
    }

    Item {
        id: toastAnchor
        width: toastHost.anchorItem ? toastHost.anchorItem.width : 1
        height: toastHost.anchorItem ? toastHost.anchorItem.height : 1
        function sync() {
            if (!toastHost.anchorItem) return;
            const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
            const pos = toastHost.anchorItem.mapToGlobal(0, 0);
            const offset = PopupGeometry.normalOffset(edge, toastHost.panelGeometry,
                {x: pos.x, y: pos.y, width: toastHost.anchorItem.width, height: toastHost.anchorItem.height});
            // Compensate for toastRoot's transparent shadow margins so the visible
            // card edge sits at PopupGeometry.popupGap() (12 DIP) from the panel.
            let nextX = offset.x;
            let nextY = offset.y;
            if (edge === "bottom")
                nextY += toastRoot.shadowInsetY;
            else if (edge === "top")
                nextY -= toastRoot.shadowInsetY;
            else if (edge === "left")
                nextX -= toastRoot.shadowInsetX;
            else if (edge === "right")
                nextX += toastRoot.shadowInsetX;
            x = nextX;
            y = nextY;
        }
    }

    readonly property bool shouldShowDialog: toastHost.ownsPresenter
        && toastHost.clockApplet.notificationsAvailable
        && !toastHost.flyoutOpen
        && !!toastHost.anchorItem && !!toastHost.anchorItem.Window.window
        && toastHost.anchorItem.width > 0 && toastHost.anchorItem.height > 0
        && popupModel.count > 0

    // Watch the ungrouped notification model for in-place replacements
    // (Notify with replaces_id). LibNotificationManager copies expired,
    // dismissed and read flags from the old notification onto its replacement,
    // which otherwise hides refreshed app notifications from popupModel.
    NotificationManager.Notifications {
        id: replacementWatcher
        limit: 0
        showExpired: true
        showDismissed: true
        showAddedDuringInhibition: true
        showNotifications: toastHost.ownsPresenter && toastHost.clockApplet.notificationsAvailable
        showJobs: false
        groupMode: NotificationManager.Notifications.GroupDisabled
        urgencies: NotificationManager.Notifications.CriticalUrgency
            | NotificationManager.Notifications.NormalUrgency
            | NotificationManager.Notifications.LowUrgency
        Component.onCompleted: toastHost.seedReplacementCache()
        onShowNotificationsChanged: toastHost.seedReplacementCache()
    }

    Connections {
        target: replacementWatcher
        function onModelReset() { toastHost.seedReplacementCache(); }
        function onRowsInserted(parent, first, last) {
            for (let r = first; r <= last; ++r) {
                const idx = replacementWatcher.index(r, 0);
                if (!idx.valid) continue;
                const id = replacementWatcher.data(idx, NotificationManager.Notifications.IdRole);
                if (id === undefined || id === null) continue;
                const updated = replacementWatcher.data(idx, NotificationManager.Notifications.UpdatedRole);
                const ms = updated && typeof updated.getTime === "function" ? updated.getTime() : 0;
                toastHost.seenUpdatedById[String(id)] = Number.isFinite(ms) ? ms : 0;
            }
        }
        function onRowsRemoved() {
            if (Object.keys(toastHost.seenUpdatedById).length > replacementWatcher.count + 16)
                toastHost.seedReplacementCache();
        }
        function onDataChanged(topLeft, bottomRight, roles) {
            if (!toastHost.ownsPresenter)
                return;
            if (roles && roles.length > 0
                    && !roles.includes(NotificationManager.Notifications.UpdatedRole))
                return;
            for (let row = topLeft.row; row <= bottomRight.row; ++row) {
                const idx = replacementWatcher.index(row, 0);
                if (!idx.valid || Number(replacementWatcher.data(idx, NotificationManager.Notifications.TypeRole))
                        !== Number(NotificationManager.Notifications.NotificationType))
                    continue;
                const id = replacementWatcher.data(idx, NotificationManager.Notifications.IdRole);
                if (id === undefined || id === null)
                    continue;
                const updated = replacementWatcher.data(idx, NotificationManager.Notifications.UpdatedRole);
                const updatedMs = updated && typeof updated.getTime === "function" ? updated.getTime() : NaN;
                if (!Number.isFinite(updatedMs))
                    continue;
                const idKey = String(id);
                const prevMs = toastHost.seenUpdatedById[idKey];
                if (prevMs !== undefined && updatedMs <= prevMs)
                    continue;
                toastHost.seenUpdatedById[idKey] = updatedMs;

                const expired = !!replacementWatcher.data(idx, NotificationManager.Notifications.ExpiredRole);
                const dismissed = !!replacementWatcher.data(idx, NotificationManager.Notifications.DismissedRole);
                const read = !!replacementWatcher.data(idx, NotificationManager.Notifications.ReadRole);
                const wasInhibited = !!replacementWatcher.data(idx, NotificationManager.Notifications.WasAddedDuringInhibitionRole);
                if (read && !toastHost.flyoutOpen)
                    replacementWatcher.setData(idx, false, NotificationManager.Notifications.ReadRole);
                if (!wasInhibited && !toastHost.inhibited && !toastHost.flyoutOpen && (expired || dismissed)) {
                    delete toastHost.selfDismissedIds[idKey];
                    if (expired)
                        replacementWatcher.setData(idx, false, NotificationManager.Notifications.ExpiredRole);
                    if (dismissed)
                        replacementWatcher.setData(idx, false, NotificationManager.Notifications.DismissedRole);
                } else if (expired || dismissed) {
                    replacementWatcher.stopTimeout(idx);
                }
            }
        }
    }

    // KDE restarts its native timeout when a notification is replaced.
    // Keep queued rows paused and restart the visible card's own timeout.
    Connections {
        target: popupModel
        function onDataChanged(topLeft, bottomRight, roles) {
            if (roles && roles.length
                    && !roles.includes(NotificationManager.Notifications.TimeoutRole)
                    && !roles.includes(NotificationManager.Notifications.UpdatedRole))
                return;
            for (let row = topLeft.row; row <= bottomRight.row; ++row) {
                const idx = popupModel.index(row, 0);
                if (!idx.valid || Number(popupModel.data(idx, NotificationManager.Notifications.TypeRole))
                        !== Number(NotificationManager.Notifications.NotificationType))
                    continue;
                popupModel.stopTimeout(idx);
                if (toastHost.flyoutOpen && toastHost.ownsPresenter) {
                    const target = toastRoot.targetForIndex(idx);
                    if (!toastHost.inhibited && target && (!roles || roles.length === 0
                            || roles.includes(NotificationManager.Notifications.UpdatedRole))) {
                        const revKey = String(target.id) + ":" + String(target.revision ?? 0);
                        if (toastHost.lastAbsorbedSoundKey !== revKey) {
                            toastHost.lastAbsorbedSoundKey = revKey;
                            toastHost.playToastSound(idx, toastHost.displaySenderName(
                                popupModel.data(idx, NotificationManager.Notifications.ApplicationNameRole),
                                popupModel.data(idx, NotificationManager.Notifications.ApplicationIconNameRole)));
                        }
                    }
                    toastRoot.enqueueDismissTarget(target, true);
                }
                // Popup-only notifications can survive Win+N. Reset their
                // presentation timer even while the dialog is hidden.
                const notificationId = popupModel.data(idx, NotificationManager.Notifications.IdRole);
                // A replacement may reorder the model. Match the card by ID
                // after delegate bindings have caught up, not by its old row.
                Qt.callLater(() => {
                    for (let i = 0; i < Math.min(toastRepeater.count, toastHost.visibleToastLimit); ++i) {
                        const card = toastRepeater.itemAt(i)?.item;
                        if (card && !card.isJob && card.currentTarget()
                                && NotificationPresentation.sameId(card.notificationId, notificationId)) {
                            card.restartExpireTimer();
                            card.presentToast();
                            break;
                        }
                    }
                });
            }
        }
    }

    property bool toastAcrylic: false
    onAllowSplitAcrylicChanged: Qt.callLater(toastHost.applyToastEffects)
    onSplitBlurProviderChanged: if (toastDialog?.visible) {
        toastHost.applyToastSlide();
        Qt.callLater(toastHost.applyToastEffects);
    }
    Connections {
        target: toastHost.splitBlurProvider
        ignoreUnknownSignals: true
        function onPopupBlurPreferencesChanged() { Qt.callLater(toastHost.applyToastEffects); }
    }
    property bool wantsKeyboardFocus: false
    readonly property bool interactiveFocus: wantsKeyboardFocus || toastActionMenu.menuOpen
    onInteractiveFocusChanged: {
        if (interactiveFocus && toastDialog.visible) {
            Qt.callLater(() => {
                if (toastDialog.visible && toastHost.interactiveFocus)
                    toastDialog.requestActivate();
            });
        }
    }

    function applyToastSlide() {
        if (!toastHost.splitBlurProvider
            || typeof toastHost.splitBlurProvider.setNotificationPopupSlide !== "function") {
            return;
        }
        const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
            : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
            : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
            : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
        const mirrored = Qt.application.layoutDirection === Qt.RightToLeft;
        const offset = PopupGeometry.notificationSlideOffset(
            edge, toastHost.outputGeometry, toastHost.panelGeometry, mirrored);
        toastHost.splitBlurProvider.setNotificationPopupSlide(toastRoot, offset, mirrored);
    }

    function applyToastEffects() {
        if (!toastHost.shouldShowDialog || !toastHost.splitBlurProvider) {
            if (!toastHost.allowSplitAcrylic || !toastHost.splitBlurProvider) {
                if (toastHost.splitBlurProvider && typeof toastHost.splitBlurProvider.setPopupCardsBlur === "function") {
                    toastHost.splitBlurProvider.setPopupCardsBlur(toastRoot, [], 8, false);
                }
                toastHost.toastAcrylic = false;
            }
            return;
        }
        const surfaces = [];
        for (let i = 0; i < Math.min(toastRepeater.count, toastHost.visibleToastLimit); ++i) {
            const item = toastRepeater.itemAt(i)?.item;
            if (item && item.cardSurfaceItem)
                surfaces.push(item.cardSurfaceItem);
        }
        if (surfaces.length > 0) {
            if (typeof toastHost.splitBlurProvider.setPopupCardsBlur === "function") {
                toastHost.toastAcrylic = toastHost.splitBlurProvider.setPopupCardsBlur(
                    toastRoot, surfaces, 8, toastHost.allowSplitAcrylic);
            } else if (surfaces.length <= 2) {
                toastHost.toastAcrylic = toastHost.splitBlurProvider.setSplitPopupBlur(
                    toastRoot, surfaces[0], surfaces[surfaces.length - 1], 8, toastHost.allowSplitAcrylic);
            } else {
                toastHost.splitBlurProvider.setSplitPopupBlur(toastRoot, surfaces[0], surfaces[0], 8, false);
                toastHost.toastAcrylic = false;
            }
        } else {
            toastHost.toastAcrylic = false;
        }
    }

    function pauseToastTimers() {
        for (let i = 0; i < Math.min(toastRepeater.count, toastHost.visibleToastLimit); ++i) {
            const card = toastRepeater.itemAt(i)?.item;
            if (card)
                card.pauseExpireTimer();
        }
    }

    function resumeToastTimers() {
        if (!toastDialog.visible || !toastHost.shouldShowDialog)
            return;
        for (let i = 0; i < Math.min(toastRepeater.count, toastHost.visibleToastLimit); ++i) {
            const card = toastRepeater.itemAt(i)?.item;
            if (card)
                card.presentToast();
        }
    }

    onShouldShowDialogChanged: {
        if (!shouldShowDialog)
            toastHost.pauseToastTimers();
        Qt.callLater(toastHost.syncToastDialog);
    }
    function syncToastDialog() {
        if (shouldShowDialog) {
            if (!toastDialog.visible) {
                toastAnchor.sync();
                toastHost.applyToastSlide();
                toastHost.applyToastEffects();
                toastDialog.visible = true;
            } else {
                toastHost.resumeToastTimers();
            }
            toastHost.applyToastEffects();
        } else {
            if (toastDialog.visible) {
                toastHost.applyToastSlide();
                toastDialog.visible = false;
            }
            toastHost.applyToastEffects();
            toastActionMenu.close();
        }
    }

    onPanelGeometryChanged: if (toastDialog.visible) {
        toastAnchor.sync();
        toastHost.applyToastSlide();
    }

    PlasmaCore.Dialog {
        id: toastDialog
        objectName: "wmToastPopupDialog"
        visualParent: toastAnchor
        location: Plasmoid.location
        // toastAnchor.sync() already applies PopupGeometry.popupGap() minus the
        // transparent shadow inset; do not add another integer floating margin.
        floating: 0
        type: PlasmaCore.Dialog.Notification
        // Passive banners set WindowDoesNotAcceptFocus so PlasmaQuick sets Wayland
        // org_kde_plasma_surface.set_panel_takes_focus(false) and never steals focus.
        // Opening the inline ··· menu or focusing an inline reply field clears only
        // that hint bit (keeping WindowType constant) to enable keyboard input and
        // outside-click deactivation.
        flags: Qt.Window | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint
            | (toastHost.interactiveFocus ? 0 : Qt.WindowDoesNotAcceptFocus)
        onFlagsChanged: if (visible) Qt.callLater(toastHost.applyToastEffects)
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: false
        outputOnly: false
        onVisibleChanged: {
            if (visible) {
                Qt.callLater(toastHost.applyToastEffects);
                Qt.callLater(toastHost.resumeToastTimers);
            } else {
                toastHost.wantsKeyboardFocus = false;
                toastHost.pauseToastTimers();
            }
        }
        onActiveChanged: {
            if (!active) {
                toastHost.wantsKeyboardFocus = false;
                if (toastActionMenu.menuOpen)
                    toastActionMenu.close();
            }
        }

        mainItem: FocusScope {
            id: toastRoot
            property alias wmPopupAcrylicActive: toastHost.toastAcrylic
            // NoBackground has no native window shadow. Reserve transparent
            // room outside the cards; keep the blur mask on the card itself.
            readonly property int shadowInsetLimit: Math.ceil(ControlMetrics.popupShadowSpread
                + Math.abs(ControlMetrics.popupShadowOffsetY))
            readonly property int availableWidth: PopupGeometry.availableExtent(
                toastHost.outputGeometry.width, toastHost.verticalPanel ? toastHost.panelGeometry.width : 0,
                2 * PopupGeometry.popupGap(), 364 + 2 * shadowInsetLimit)
            readonly property int availableHeight: PopupGeometry.availableExtent(
                toastHost.outputGeometry.height, toastHost.verticalPanel ? 0 : toastHost.panelGeometry.height,
                2 * PopupGeometry.popupGap(), 900)
            readonly property int shadowInsetX: Math.min(shadowInsetLimit, Math.floor(availableWidth / 4))
            readonly property int toastWidth: Math.max(1, Math.min(364, availableWidth - 2 * shadowInsetX))
            readonly property int stackHeight: Math.max(toastActionMenu.requiredMenuHeight,
                Math.max(1, Math.ceil(toastColumn.implicitHeight)))
            readonly property int shadowInsetY: Math.min(shadowInsetLimit,
                Math.max(0, Math.floor((availableHeight - stackHeight) / 2)))
            onShadowInsetXChanged: if (toastDialog.visible) toastAnchor.sync()
            onShadowInsetYChanged: if (toastDialog.visible) toastAnchor.sync()
            readonly property real cardShadowSize: Math.max(0, Math.min(ControlMetrics.popupShadowSpread,
                Math.min(shadowInsetX, shadowInsetY) - Math.abs(ControlMetrics.popupShadowOffsetY)))
            implicitWidth: toastWidth + 2 * shadowInsetX
            implicitHeight: stackHeight + 2 * shadowInsetY
            Layout.minimumWidth: implicitWidth
            Layout.preferredWidth: implicitWidth
            Layout.maximumWidth: implicitWidth
            Layout.minimumHeight: implicitHeight
            Layout.preferredHeight: implicitHeight
            Layout.maximumHeight: implicitHeight
            onHeightChanged: if (toastDialog.visible) {
                toastAnchor.sync();
                Qt.callLater(toastHost.applyToastEffects);
            }

            function targetForIndex(idx) {
                if (!idx || !idx.valid) return null;
                const type = Number(popupModel.data(idx, NotificationManager.Notifications.TypeRole));
                const id = popupModel.data(idx, NotificationManager.Notifications.IdRole);
                if (id === undefined || id === null || String(id).length === 0 || !Number.isFinite(type))
                    return null;
                return { id: id, type: type,
                    revision: type === Number(NotificationManager.Notifications.NotificationType)
                        ? NotificationPresentation.revisionTimestamp(
                            popupModel.data(idx, NotificationManager.Notifications.CreatedRole),
                            popupModel.data(idx, NotificationManager.Notifications.UpdatedRole))
                        : undefined };
            }

            function rowForTarget(target) {
                if (!target || target.id === undefined || target.id === null)
                    return -1;
                for (let row = 0; row < popupModel.count; ++row) {
                    const idx = popupModel.index(row, 0);
                    const current = targetForIndex(idx);
                    if (current && NotificationPresentation.sameId(current.id, target.id)
                            && current.type === Number(target.type)
                            && (target.revision === undefined || current.revision === target.revision))
                        return row;
                }
                return -1;
            }

            property var pendingDismissals: []
            function enqueueDismissTarget(target, onlyWhileFlyoutOpen = false) {
                if (!target || target.id === undefined || target.id === null
                        || !Number.isFinite(Number(target.type)))
                    return;
                pendingDismissals.push({ id: target.id, type: Number(target.type),
                    revision: target.revision, onlyWhileFlyoutOpen: onlyWhileFlyoutOpen });
                Qt.callLater(toastRoot.flushPendingDismissals);
            }
            function flushPendingDismissals() {
                if (!pendingDismissals.length)
                    return;
                const batch = pendingDismissals.slice();
                pendingDismissals = [];
                for (const target of batch) {
                    // A replacement or a quick close of Win+N must not
                    // consume the next banner through a queued dismissal.
                    if (!target.onlyWhileFlyoutOpen
                            || (toastHost.flyoutOpen && toastRoot.historyCanReplaceTarget(target)))
                        toastRoot.dismissTarget(target);
                }
            }

            function historyCanReplaceRow(idx) {
                if (!idx.valid)
                    return false;
                return NotificationPresentation.historyCanReplaceBanner(
                    popupModel.data(idx, NotificationManager.Notifications.TransientRole),
                    Number(popupModel.data(idx, NotificationManager.Notifications.UrgencyRole))
                        === Number(NotificationManager.Notifications.LowUrgency),
                    popupModel.data(idx, NotificationManager.Notifications.DesktopEntryRole),
                    popupModel.data(idx, NotificationManager.Notifications.ConfigurableRole),
                    popupModel.data(idx, NotificationManager.Notifications.NotifyRcNameRole),
                    toastHost.settings.lowPriorityHistory,
                    toastHost.settings.historyBlacklistedApplications,
                    toastHost.settings.historyBlacklistedServices);
            }

            function historyCanReplaceTarget(target) {
                const row = rowForTarget(target);
                return row >= 0 && historyCanReplaceRow(popupModel.index(row, 0));
            }

            function absorbBanners(onlySuppressedByDnd) {
                const appWhitelist = onlySuppressedByDnd
                    ? (toastHost.settings.doNotDisturbPopupWhitelistedApplications || []).concat(
                        toastHost.normalizePriorityEntries(Plasmoid.configuration.highPriorityApplications, "app"))
                    : [];
                const svcWhitelist = onlySuppressedByDnd
                    ? (toastHost.settings.doNotDisturbPopupWhitelistedServices || []).concat(
                        toastHost.normalizePriorityEntries(Plasmoid.configuration.highPriorityApplications, "svc"))
                    : [];
                const targets = [];
                for (let r = popupModel.count - 1; r >= 0; --r) {
                    const idx = popupModel.index(r, 0);
                    if (!idx.valid) continue;
                    const type = Number(popupModel.data(idx, NotificationManager.Notifications.TypeRole));
                    if (type === Number(NotificationManager.Notifications.JobType))
                        continue;
                    if (onlySuppressedByDnd) {
                        const urgency = Number(popupModel.data(idx, NotificationManager.Notifications.UrgencyRole));
                        if (toastHost.settings.criticalPopupsInDoNotDisturbMode
                                && urgency === Number(NotificationManager.Notifications.CriticalUrgency))
                            continue;
                        const de = String(popupModel.data(idx, NotificationManager.Notifications.DesktopEntryRole) || "");
                        const rc = String(popupModel.data(idx, NotificationManager.Notifications.NotifyRcNameRole) || "");
                        if ((de.length > 0 && appWhitelist.indexOf(de) !== -1)
                                || (rc.length > 0 && svcWhitelist.indexOf(rc) !== -1))
                            continue;
                    }
                    if (!onlySuppressedByDnd && !historyCanReplaceRow(idx))
                        continue;
                    const target = targetForIndex(idx);
                    if (target)
                        targets.push(target);
                }
                for (const target of targets)
                    toastRoot.dismissTarget(target);
            }

            // KDE distinguishes expiring normal banners from minimizing live
            // jobs and resident notifications. Never cancel a background job,
            // and never call expire() on non-transient interactive/resident
            // notifications (which sends D-Bus NotificationClosed and wipes
            // click/reply actions from Notification Center).
            function dismissTarget(target) {
                const row = rowForTarget(target);
                if (row < 0) return;
                const idx = popupModel.index(row, 0);
                if (!idx.valid) return;
                const job = Number(target.type) === Number(NotificationManager.Notifications.JobType);
                const running = job && Number(popupModel.data(idx, NotificationManager.Notifications.JobStateRole))
                    !== Number(NotificationManager.Notifications.JobStateStopped);
                const resident = !!popupModel.data(idx, NotificationManager.Notifications.ResidentRole);
                const dismissable = running || (!job && resident
                    && Number(popupModel.data(idx, NotificationManager.Notifications.TimeoutRole)) === 0);
                if (dismissable) {
                    toastHost.selfDismissedIds[String(target.id)] = true;
                    if (popupModel.setData(idx, true, NotificationManager.Notifications.DismissedRole))
                        return;
                    delete toastHost.selfDismissedIds[String(target.id)];
                    if (running) {
                        console.warn("Windows Modern: native job dismissal was rejected", target.id);
                        return;
                    }
                }
                if (!job) {
                    const isTransient = !!popupModel.data(idx, NotificationManager.Notifications.TransientRole);
                    const actionNames = popupModel.data(idx, NotificationManager.Notifications.ActionNamesRole);
                    const hasInteractiveActions = !!popupModel.data(idx, NotificationManager.Notifications.HasDefaultActionRole)
                        || !!popupModel.data(idx, NotificationManager.Notifications.HasReplyActionRole)
                        || (!!actionNames && actionNames.length > 0);
                    if (!isTransient && (resident || hasInteractiveActions)) {
                        // Hide the banner without delivering NotificationClosed.
                        // Mark self-dismissed so onItemRemoved does not restart KDE's
                        // native timeout and wipe Notification Center actions 5s later.
                        toastHost.selfDismissedIds[String(target.id)] = true;
                        if (!popupModel.setData(idx, true, NotificationManager.Notifications.ExpiredRole)) {
                            const currentRow = rowForTarget(target);
                            if (currentRow < 0
                                    || !popupModel.setData(popupModel.index(currentRow, 0), true,
                                                           NotificationManager.Notifications.DismissedRole)) {
                                delete toastHost.selfDismissedIds[String(target.id)];
                            }
                        }
                        return;
                    }
                }
                const remainingRow = rowForTarget(target);
                if (remainingRow >= 0) {
                    toastHost.selfDismissedIds[String(target.id)] = true;
                    popupModel.expire(popupModel.index(remainingRow, 0));
                }
            }

            NotificationActionMenu {
                id: toastActionMenu
                inlineOverlay: true
                settings: toastHost.settings
                onToggleExpandRequested: target => {
                    if (target && target.card && target.card.notificationId === target.id
                            && Number(target.card.model?.type) === Number(target.type)
                            && toastRoot.rowForTarget(target) >= 0)
                        target.card.toggleExpandFromMenu();
                }
                onSenderDisabled: target => {
                    const row = toastRoot.rowForTarget(target);
                    if (row >= 0)
                        popupModel.close(popupModel.index(row, 0));
                }
                onSettingsOpened: {
                    toastHost.wantsKeyboardFocus = false;
                    for (let r = Math.min(popupModel.count, toastHost.visibleToastLimit) - 1; r >= 0; --r) {
                        const idx = popupModel.index(r, 0);
                        if (!idx.valid) continue;
                        const target = toastRoot.targetForIndex(idx);
                        if (target)
                            toastRoot.dismissTarget(target);
                    }
                    toastDialog.visible = false;
                }
            }

            ColumnLayout {
                id: toastColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: toastRoot.shadowInsetX
                anchors.rightMargin: toastRoot.shadowInsetX
                anchors.bottomMargin: toastRoot.shadowInsetY
                spacing: 8

                Repeater {
                    id: toastRepeater
                    model: popupModel
                    onItemAdded: (index, item) => {
                        const idx = popupModel.index(index, 0);
                        const target = toastRoot.targetForIndex(idx);
                        if (target && target.type === Number(NotificationManager.Notifications.NotificationType)) {
                            item.managedNotificationId = Number(target.id);
                            popupModel.stopTimeout(idx);
                            if (toastHost.flyoutOpen && toastHost.ownsPresenter) {
                                if (!toastHost.inhibited) {
                                    const revKey = String(target.id) + ":" + String(target.revision ?? 0);
                                    if (toastHost.lastAbsorbedSoundKey !== revKey) {
                                        toastHost.lastAbsorbedSoundKey = revKey;
                                        toastHost.playToastSound(idx, toastHost.displaySenderName(
                                            popupModel.data(idx, NotificationManager.Notifications.ApplicationNameRole),
                                            popupModel.data(idx, NotificationManager.Notifications.ApplicationIconNameRole)));
                                    }
                                }
                                toastRoot.enqueueDismissTarget(target, true);
                                return;
                            }
                        }
                        if (index < toastHost.visibleToastLimit)
                            Qt.callLater(toastHost.syncToastDialog);
                    }
                    onItemRemoved: (index, item) => {
                        // Restart KDE's fallback timeout only when a row leaves unexpectedly
                        // (e.g. DND/filter/owner transfer), not after our own banner dismissal.
                        if (popupModel && item && item.managedNotificationId !== null
                                && Number.isFinite(item.managedNotificationId)) {
                            const idKey = String(item.managedNotificationId);
                            if (toastHost.selfDismissedIds[idKey])
                                delete toastHost.selfDismissedIds[idKey];
                            else
                                popupModel.startTimeout(item.managedNotificationId);
                        }
                        Qt.callLater(toastHost.syncToastDialog);
                    }

                    delegate: Loader {
                        id: slot
                        required property int index
                        required property var model
                        property var managedNotificationId: null
                        active: index >= 0 && index < toastHost.visibleToastLimit && !!model
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: item ? item.implicitHeight : 0
                        onLoaded: Qt.callLater(toastHost.syncToastDialog)

                        sourceComponent: Item {
                        id: toastCard
                        readonly property int index: slot.index
                        readonly property var model: slot.model
                        readonly property alias cardSurfaceItem: surface
                        readonly property bool isJob: Number(model?.type ?? -1) === Number(NotificationManager.Notifications.JobType)
                        readonly property bool runningJob: isJob
                            && Number(model?.jobState ?? NotificationManager.Notifications.JobStateStopped)
                                !== Number(NotificationManager.Notifications.JobStateStopped)
                        // KDE exposes IdRole as notificationId; id is reserved by QML.
                        readonly property var notificationId: model?.notificationId
                        readonly property bool persistentPopup: NotificationPresentation.persistentToast(
                            runningJob, !!model?.resident, model?.timeout)
                        readonly property bool queueWaiting: toastHost.queueWaiting
                        onQueueWaitingChanged: if (expireTimer && cardHover && replyField) resumeExpireTimer()
                        onPersistentPopupChanged: if (expireTimer && cardHover && replyField) resumeExpireTimer()
                        readonly property string senderDisplayName: toastHost.displaySenderName(
                            model?.applicationName, model?.applicationIconName)
                        readonly property string distinctIconName: toastHost.distinctNotificationIcon(
                            model?.iconName, model?.applicationIconName, model?.desktopEntry, model?.notifyRcName, model?.applicationName)
                        readonly property bool menuOpenForThis: toastActionMenu.menuOpen
                            && !!toastActionMenu.actionTarget && toastActionMenu.actionTarget.card === toastCard
                            && toastActionMenu.actionTarget.id === notificationId
                        property bool bodyExpanded: false
                        property real swipeOffset: 0
                        property bool swipingOut: false
                        property string playedRevisionKey: ""

                        readonly property bool hasValidImage: model?.image !== undefined
                            && model?.image !== null && model?.image !== ""
                            && toastImageProbe.valid
                            && toastImageProbe.paintedWidth > 0
                            && toastImageProbe.paintedHeight > 0
                        readonly property bool hasValidDistinctIcon: !hasValidImage
                            && distinctIconName.length > 0
                            && toastIconProbe.valid
                            && toastIconProbe.status === Kirigami.Icon.Ready
                            && toastIconProbe.paintedWidth > 0
                            && toastIconProbe.paintedHeight > 0
                        readonly property bool hasLeadingVisual: hasValidImage || hasValidDistinctIcon

                        Layout.fillWidth: true
                        Layout.preferredHeight: surface.implicitHeight
                        implicitWidth: toastRoot.toastWidth
                        implicitHeight: surface.implicitHeight

                        Item {
                            width: 0
                            height: 0
                            opacity: 0
                            enabled: false

                            Kirigami.Icon {
                                id: reqAppIcon
                                width: 16
                                height: 16
                                source: !toastHost.isSystemDaemon(
                                    toastCard.model?.applicationName, toastCard.model?.applicationIconName)
                                    ? String(toastCard.model?.applicationIconName || "") : ""
                                fallback: ""
                            }
                            Kirigami.Icon {
                                id: sysAppIcon
                                width: 16
                                height: 16
                                source: "org.kde.systemsettings"
                                fallback: ""
                            }
                            Kirigami.Icon {
                                id: toastImageProbe
                                width: 48
                                height: 48
                                source: (toastCard.model?.image !== undefined && toastCard.model?.image !== null)
                                    ? toastCard.model.image : ""
                                fallback: ""
                                roundToIconSize: false
                            }
                            Kirigami.Icon {
                                id: toastIconProbe
                                width: 48
                                height: 48
                                source: !toastCard.hasValidImage ? toastCard.distinctIconName : ""
                                fallback: ""
                                roundToIconSize: false
                            }
                        }

                        property int remainingToastTime: -1
                        property double expireDeadline: 0
                        property var armedTarget: null

                        function currentTarget() {
                            const target = toastRoot.targetForIndex(popupModel.index(index, 0));
                            return target && NotificationPresentation.sameId(target.id, notificationId)
                                && target.type === Number(model?.type) ? target : null;
                        }

                        function syncLifecycle() {
                            const idx = popupModel.index(index, 0);
                            if (!idx || !idx.valid || !currentTarget()) return;
                            if (!isJob) popupModel.stopTimeout(idx);
                            presentToast();
                        }

                        function presentToast() {
                            if (!toastDialog.visible || !toastHost.shouldShowDialog) {
                                pauseExpireTimer();
                                return;
                            }
                            const idx = popupModel.index(index, 0);
                            if (!idx || !idx.valid || !currentTarget()) return;
                            const revKey = String(notificationId) + ":"
                                + NotificationPresentation.revisionTimestamp(
                                    popupModel.data(idx, NotificationManager.Notifications.CreatedRole),
                                    popupModel.data(idx, NotificationManager.Notifications.UpdatedRole));
                            if (playedRevisionKey !== revKey) {
                                playedRevisionKey = revKey;
                                toastHost.playToastSound(idx, senderDisplayName);
                            }
                            resumeExpireTimer();
                        }

                        function pauseExpireTimer() {
                            if (expireTimer && expireTimer.running) {
                                remainingToastTime = Math.max(1, Math.ceil(expireDeadline - Date.now()));
                                expireTimer.stop();
                            }
                        }

                        function resumeExpireTimer() {
                            if (!expireTimer || !cardHover || !replyField || !toastDrag || !toastCard.model)
                                return;
                            const rawTimeout = Number(model?.timeout);
                            if (!NotificationPresentation.shouldRunToastTimer(
                                    toastDialog.visible, toastHost.shouldShowDialog,
                                    runningJob, !!model?.resident, rawTimeout,
                                    cardHover.hovered || toastDrag.active || swipingOut,
                                    menuOpenForThis, replyField.activeFocus, queueWaiting)) {
                                pauseExpireTimer();
                                return;
                            }
                            const duration = NotificationPresentation.toastDuration(
                                rawTimeout, persistentPopup, toastHost.settings.popupTimeout, queueWaiting);
                            if (expireTimer.running) {
                                // Do not reset on incidental model/hover changes. Shorten an
                                // unusually long banner only when another eligible one waits.
                                if (!queueWaiting || expireDeadline - Date.now() <= duration)
                                    return;
                                pauseExpireTimer();
                            }
                            const target = currentTarget();
                            if (!target) return;
                            // The timer belongs to the revision that was actually
                            // presented, not whichever row is at the index later.
                            armedTarget = target;
                            const remaining = remainingToastTime > 0
                                ? Math.min(remainingToastTime, duration) : duration;
                            remainingToastTime = remaining;
                            expireTimer.interval = remaining;
                            expireDeadline = Date.now() + remaining;
                            expireTimer.restart();
                        }

                        function restartExpireTimer() {
                            if (!expireTimer) return;
                            expireTimer.stop();
                            armedTarget = null;
                            remainingToastTime = -1;
                            expireDeadline = 0;
                            resumeExpireTimer();
                        }

                        Component.onCompleted: syncLifecycle()
                        onNotificationIdChanged: {
                            if (expireTimer) expireTimer.stop();
                            if (snapBack) snapBack.stop();
                            if (swipeOut) swipeOut.stop();
                            bodyExpanded = false;
                            swipeOffset = 0;
                            swipingOut = false;
                            armedTarget = null;
                            remainingToastTime = -1;
                            expireDeadline = 0;
                            if (replyField) replyField.clear();
                            syncLifecycle();
                        }

                        Timer {
                            id: expireTimer
                            repeat: false
                            onTriggered: {
                                toastCard.remainingToastTime = 0;
                                toastCard.expireDeadline = 0;
                                if (!toastDialog.visible || !toastHost.shouldShowDialog)
                                    return;
                                const target = toastCard.armedTarget;
                                toastCard.armedTarget = null;
                                if (target && (!toastCard.persistentPopup || toastHost.queueWaiting))
                                    toastRoot.enqueueDismissTarget(target);
                            }
                        }

                        function dismissToast() {
                            const target = currentTarget();
                            if (!target) return;
                            if (menuOpenForThis)
                                toastActionMenu.close();
                            expireTimer.stop();
                            // Removing the row destroys its delegate. Queue and defer
                            // until the button release/swipe handler has returned so
                            // multiple dismissals in the same frame are all processed.
                            toastRoot.enqueueDismissTarget(target);
                        }

                        function actionIndex() {
                            if (isJob || !!model?.expired || !currentTarget())
                                return null;
                            return popupModel.index(index, 0);
                        }

                        function invoke(actionName) {
                            const idx = actionIndex();
                            if (!idx)
                                return;
                            if (actionName === "default") {
                                if (!popupModel.data(idx, NotificationManager.Notifications.HasDefaultActionRole))
                                    return;
                            } else {
                                const names = popupModel.data(idx, NotificationManager.Notifications.ActionNamesRole);
                                if (!names || !Array.from(names).includes(actionName))
                                    return;
                            }
                            const behavior = popupModel.data(idx, NotificationManager.Notifications.ResidentRole)
                                ? NotificationManager.Notifications.None
                                : NotificationManager.Notifications.Close;
                            // History and popup proxies can share the native source model.
                            toastHost.syncPopupModelWindow();
                            if (actionName === "default")
                                popupModel.invokeDefaultAction(idx, behavior);
                            else
                                popupModel.invokeAction(idx, actionName, behavior);
                        }

                        function submitReply() {
                            const text = replyField.text;
                            const idx = actionIndex();
                            if (!idx || !text.trim()
                                    || !popupModel.data(idx, NotificationManager.Notifications.HasReplyActionRole))
                                return;
                            const behavior = popupModel.data(idx, NotificationManager.Notifications.ResidentRole)
                                ? NotificationManager.Notifications.None
                                : NotificationManager.Notifications.Close;
                            replyField.clear();
                            toastHost.wantsKeyboardFocus = false;
                            popupModel.reply(idx, text, behavior);
                        }

                        function toggleExpandFromMenu() {
                            toastCard.bodyExpanded = !toastCard.bodyExpanded;
                        }

                        function openContextMenu(anchor, lx, ly) {
                            pauseExpireTimer();
                            const canExpand = summaryLabel.truncated || bodyLabel.truncated || toastCard.bodyExpanded;
                            toastActionMenu.openFor(anchor, lx, ly, {
                                target: { card: toastCard, id: toastCard.notificationId, type: toastCard.model?.type },
                                senderName: toastCard.senderDisplayName,
                                desktopEntry: toastCard.model?.desktopEntry || "",
                                notifyRcName: toastCard.model?.notifyRcName || "",
                                canDisableSender: !toastHost.isSystemDaemon(
                                    toastCard.model?.applicationName, toastCard.model?.applicationIconName)
                                    && (String(toastCard.model?.desktopEntry || "").length > 0
                                        || String(toastCard.model?.notifyRcName || "").length > 0),
                                canToggleExpand: canExpand,
                                isExpanded: toastCard.bodyExpanded
                            });
                            // Recover the expiry timer if the overlay could not open.
                            if (!menuOpenForThis)
                                resumeExpireTimer();
                        }

                        onMenuOpenForThisChanged: resumeExpireTimer()

                        NumberAnimation {
                            id: snapBack
                            target: toastCard
                            property: "swipeOffset"
                            to: 0
                            duration: Kirigami.Units.shortDuration > 0 ? 180 : 0
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            id: swipeOut
                            target: toastCard
                            property: "swipeOffset"
                            duration: Kirigami.Units.shortDuration > 0 ? 140 : 0
                            easing.type: Easing.OutQuad
                            onFinished: {
                                if (toastCard.swipingOut) {
                                    toastCard.swipingOut = false;
                                    toastCard.dismissToast();
                                }
                            }
                        }

                        DragHandler {
                            id: toastDrag
                            enabled: !toastCard.swipingOut && !toastCard.menuOpenForThis
                                && !toastCloseBtn.pressed && !toastMoreBtn.pressed
                            target: null
                            xAxis.enabled: true
                            yAxis.enabled: false
                            dragThreshold: 10
                            // Do not take a pressed header button's mouse grab.
                            grabPermissions: PointerHandler.CanTakeOverFromHandlersOfDifferentType
                                | PointerHandler.ApprovesTakeOverByAnything
                            onActiveTranslationChanged: {
                                if (active) {
                                    snapBack.stop();
                                    toastCard.pauseExpireTimer();
                                    toastCard.swipeOffset = activeTranslation.x;
                                }
                            }
                            onActiveChanged: {
                                if (!active && !toastCard.swipingOut) {
                                    if (Math.abs(toastCard.swipeOffset) >= toastCard.width * 0.28) {
                                        toastCard.swipingOut = true;
                                        swipeOut.to = toastCard.swipeOffset >= 0 ? toastCard.width : -toastCard.width;
                                        swipeOut.restart();
                                    } else {
                                        snapBack.restart();
                                        toastCard.resumeExpireTimer();
                                    }
                                }
                            }
                        }

                        // Render elevation shadow outside the rounded card only; punching out
                        // the interior prevents Kirigami.ShadowedRectangle's 0.22 black fill
                        // from graying out the semi-transparent Acrylic base veil.
                        Item {
                            id: cardShadowLayer
                            readonly property int pad: Math.ceil(
                                toastRoot.cardShadowSize + Math.abs(ControlMetrics.popupShadowOffsetY) + 2)
                            visible: toastRoot.cardShadowSize > 0
                            x: surface.x - pad
                            y: surface.y - pad
                            width: surface.width + 2 * pad
                            height: surface.height + 2 * pad
                            opacity: surface.opacity
                            layer.enabled: visible && toastHost.toastAcrylic
                                && GraphicsInfo.api !== GraphicsInfo.Software
                            layer.effect: OpacityMask {
                                invert: true
                                maskSource: Item {
                                    width: cardShadowLayer.width
                                    height: cardShadowLayer.height
                                    Rectangle {
                                        x: cardShadowLayer.pad + 0.5
                                        y: cardShadowLayer.pad + 0.5
                                        width: Math.max(0, surface.width - 1)
                                        height: Math.max(0, surface.height - 1)
                                        radius: Math.max(0, surface.radius - 0.5)
                                        color: "#ffffff"
                                    }
                                }
                            }

                            Kirigami.ShadowedRectangle {
                                x: cardShadowLayer.pad
                                y: cardShadowLayer.pad
                                width: surface.width
                                height: surface.height
                                radius: surface.radius
                                color: "transparent"
                                shadow.size: toastRoot.cardShadowSize
                                shadow.yOffset: ControlMetrics.popupShadowOffsetY
                                shadow.color: Qt.rgba(0, 0, 0, ControlMetrics.popupShadowOpacity)
                            }
                        }

                        Rectangle {
                            id: surface
                            objectName: "wmToastCardSurface"
                            x: toastCard.swipeOffset
                            width: parent.width
                            implicitHeight: cardColumn.implicitHeight + 28
                            height: implicitHeight
                            radius: ClockMetrics.flyoutCardRadius
                            color: toastHost.toastAcrylic
                                ? toastHost.themePalette.acrylicPanel
                                : toastHost.themePalette.detachedPanel
                            border.width: ClockMetrics.flyoutCardBorderWidth
                            border.color: toastHost.themePalette.surfaceBorder
                            opacity: Math.max(0.08, 1.0 - Math.abs(toastCard.swipeOffset) / Math.max(140, width * 0.85))
                            onHeightChanged: if (toastDialog.visible) Qt.callLater(toastHost.applyToastEffects)

                            HoverHandler {
                                id: cardHover
                                onHoveredChanged: toastCard.resumeExpireTimer()
                            }

                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: eventPoint => {
                                    const p = eventPoint.position;
                                    toastCard.openContextMenu(surface, p.x, p.y);
                                }
                            }

                            ColumnLayout {
                                id: cardColumn
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.topMargin: 12
                                anchors.bottomMargin: 16
                                anchors.leftMargin: 16
                                anchors.rightMargin: 12
                                spacing: 10

                                // Header Row: [16x16 App Icon] App Name ... [···] [×] (No separator line!)
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumHeight: 24
                                    spacing: 8

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        readonly property bool useReq: String(reqAppIcon.source).length > 0
                                            && reqAppIcon.valid
                                            && reqAppIcon.paintedWidth > 0
                                            && reqAppIcon.paintedHeight > 0
                                        readonly property bool useSys: !useReq
                                            && sysAppIcon.valid
                                            && sysAppIcon.paintedWidth > 0
                                            && sysAppIcon.paintedHeight > 0
                                        readonly property string fallbackSvg: toastHost.resolveNativeIcon("configure-symbolic")
                                            || toastHost.resolveNativeIcon("notifications-symbolic")
                                        source: useReq ? reqAppIcon.source : (useSys ? "org.kde.systemsettings" : fallbackSvg)
                                        fallback: ""
                                        visible: String(source).length > 0 && valid
                                        roundToIconSize: false
                                        isMask: !useReq && !useSys
                                        color: toastHost.themePalette.text
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        text: toastCard.senderDisplayName
                                        textFormat: Text.PlainText
                                        font.pixelSize: 12
                                        color: toastHost.themePalette.text
                                        elide: Text.ElideRight
                                    }

                                    QQC2.AbstractButton {
                                        id: toastMoreBtn
                                        objectName: "wmToastMoreButton"
                                        Layout.minimumWidth: 28
                                        Layout.preferredWidth: 28
                                        Layout.maximumWidth: 28
                                        Layout.minimumHeight: 24
                                        Layout.preferredHeight: 24
                                        padding: 0
                                        hoverEnabled: true
                                        focusPolicy: Qt.TabFocus
                                        text: i18n("More options")
                                        Accessible.name: text
                                        background: Rectangle {
                                            radius: ControlMetrics.controlCornerRadius
                                            color: toastMoreBtn.down ? toastHost.themePalette.pressed
                                                : (toastMoreBtn.hovered || toastMoreBtn.visualFocus
                                                    ? toastHost.themePalette.hover : "transparent")
                                        }
                                        contentItem: Item {
                                            NotificationFluentIcon {
                                                anchors.centerIn: parent
                                                width: 14
                                                height: 14
                                                glyph: "more"
                                                color: toastHost.themePalette.text
                                            }
                                        }
                                        onClicked: {
                                            if (toastCard.menuOpenForThis)
                                                toastActionMenu.close();
                                            else
                                                toastCard.openContextMenu(toastMoreBtn, 0, toastMoreBtn.height + 4);
                                        }
                                        PlasmaComponents.ToolTip {
                                            y: parent.height + 4
                                            font.pixelSize: 12
                                            text: toastMoreBtn.text
                                            delay: Kirigami.Units.toolTipDelay
                                            visible: toastMoreBtn.hovered && !toastMoreBtn.pressed
                                        }
                                    }

                                    QQC2.AbstractButton {
                                        id: toastCloseBtn
                                        objectName: "wmToastCloseButton"
                                        // The shell always owns the banner dismiss button.
                                        // ClosableRole describes deleting a model item,
                                        // not whether its popup may be hidden.
                                        Layout.minimumWidth: 28
                                        Layout.preferredWidth: 28
                                        Layout.maximumWidth: 28
                                        Layout.minimumHeight: 24
                                        Layout.preferredHeight: 24
                                        padding: 0
                                        hoverEnabled: true
                                        focusPolicy: Qt.TabFocus
                                        text: i18n("Dismiss notification")
                                        Accessible.name: text
                                        enabled: !toastCard.swipingOut
                                        background: Rectangle {
                                            radius: ControlMetrics.controlCornerRadius
                                            color: toastCloseBtn.down ? toastHost.themePalette.pressed
                                                : (toastCloseBtn.hovered || toastCloseBtn.visualFocus
                                                    ? toastHost.themePalette.hover : "transparent")
                                        }
                                        contentItem: Item {
                                            NotificationFluentIcon {
                                                anchors.centerIn: parent
                                                width: 12
                                                height: 12
                                                glyph: "close"
                                                color: toastHost.themePalette.text
                                            }
                                        }
                                        onClicked: toastCard.dismissToast()
                                        PlasmaComponents.ToolTip {
                                            y: parent.height + 4
                                            font.pixelSize: 12
                                            text: toastCloseBtn.text
                                            delay: Kirigami.Units.toolTipDelay
                                            visible: toastCloseBtn.hovered && !toastCloseBtn.pressed
                                        }
                                    }
                                }

                                // Body Row: Optional 48x48 leading icon/image + Title & Body
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 4
                                    spacing: 12

                                    TapHandler {
                                        enabled: !!toastCard.model?.hasDefaultAction && !toastCard.isJob
                                        acceptedButtons: Qt.LeftButton
                                        onTapped: toastCard.invoke("default")
                                    }

                                    Kirigami.Icon {
                                        id: toastLeadingIcon
                                        visible: toastCard.hasLeadingVisual
                                        Layout.preferredWidth: 48
                                        Layout.preferredHeight: 48
                                        Layout.alignment: Qt.AlignTop
                                        source: toastCard.hasValidImage ? (toastCard.model?.image ?? "")
                                            : (toastCard.hasValidDistinctIcon ? toastCard.distinctIconName : "")
                                        fallback: ""
                                        roundToIconSize: false
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        PlasmaComponents.Label {
                                            id: summaryLabel
                                            Layout.fillWidth: true
                                            text: toastCard.model?.summary || ""
                                            textFormat: Text.PlainText
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: toastHost.themePalette.text
                                            wrapMode: Text.Wrap
                                            maximumLineCount: toastCard.bodyExpanded ? 6 : 2
                                            elide: Text.ElideRight
                                            visible: text.length > 0
                                        }

                                        PlasmaComponents.Label {
                                            id: bodyLabel
                                            Layout.fillWidth: true
                                            text: toastCard.model?.body || ""
                                            textFormat: Text.StyledText
                                            onLinkActivated: link => Qt.openUrlExternally(link)
                                            font.pixelSize: 14
                                            color: toastHost.themePalette.textSecondary
                                            wrapMode: Text.Wrap
                                            maximumLineCount: toastCard.bodyExpanded ? 10 : 3
                                            elide: Text.ElideRight
                                            visible: text.length > 0
                                        }
                                    }
                                }

                                // Job progress bar
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 4
                                    visible: toastCard.runningJob
                                    QQC2.ProgressBar {
                                        id: jobBar
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        padding: 0
                                        from: 0
                                        to: 100
                                        value: Math.max(0, Math.min(100, Number(toastCard.model?.percentage) || 0))
                                        background: Rectangle {
                                            radius: 2
                                            color: toastHost.themePalette.progressTrack
                                        }
                                        contentItem: Item {
                                            Rectangle {
                                                width: parent.width * jobBar.position
                                                height: parent.height
                                                radius: 2
                                                color: toastHost.themePalette.accent
                                            }
                                        }
                                    }
                                    PlasmaComponents.Label {
                                        text: Math.round(Number(toastCard.model?.percentage) || 0) + "%"
                                        color: toastHost.themePalette.textSecondary
                                        font.pixelSize: 12
                                    }
                                }

                                // Action Buttons
                                Flow {
                                    id: toastActions
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 4
                                    spacing: 6
                                    readonly property bool showDefault: !!toastCard.model?.hasDefaultAction
                                        && !(toastCard.model?.actionLabels || []).includes(toastDefaultAction.actionLabel)
                                    readonly property int actionCount: (showDefault ? 1 : 0)
                                        + (toastCard.model?.actionNames || []).length
                                    visible: !toastCard.isJob && !toastCard.model?.expired && actionCount > 0

                                    FlyoutButton {
                                        id: toastDefaultAction
                                        readonly property string actionLabel: toastCard.model?.defaultActionLabel || i18n("Open")
                                        text: actionLabel
                                        visible: toastActions.showDefault
                                        width: toastActions.actionCount === 1
                                            ? toastActions.width
                                            : Math.max(Math.floor((toastActions.width - 6) * 0.5), Math.min(implicitWidth, toastActions.width))
                                        onClicked: toastCard.invoke("default")
                                    }

                                    Repeater {
                                        model: toastCard.model?.actionNames || []
                                        delegate: FlyoutButton {
                                            required property int index
                                            required property string modelData
                                            text: (toastCard.model?.actionLabels || [])[index] || modelData
                                            width: toastActions.actionCount === 1
                                                ? toastActions.width
                                                : Math.max(Math.floor((toastActions.width - 6) * 0.5), Math.min(implicitWidth, toastActions.width))
                                            onClicked: toastCard.invoke(modelData)
                                        }
                                    }
                                }

                                // Inline Reply
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 4
                                    visible: !toastCard.isJob && !toastCard.model?.expired && !!toastCard.model?.hasReplyAction
                                    spacing: 6

                                    PlasmaComponents.TextField {
                                        id: replyField
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: ControlMetrics.menuItemMinimumHeight
                                        placeholderText: toastCard.model?.replyPlaceholderText || i18n("Reply")
                                        onPressed: {
                                            toastHost.wantsKeyboardFocus = true;
                                            Qt.callLater(() => {
                                                if (toastDialog.visible && toastHost.wantsKeyboardFocus) {
                                                    toastDialog.requestActivate();
                                                    replyField.forceActiveFocus();
                                                }
                                            });
                                        }
                                        onActiveFocusChanged: {
                                            if (!activeFocus) toastHost.wantsKeyboardFocus = false;
                                            toastCard.resumeExpireTimer();
                                        }
                                        onAccepted: toastCard.submitReply()
                                    }

                                    FlyoutButton {
                                        text: toastCard.model?.replySubmitButtonText || i18n("Send")
                                        nativeIconName: "document-send-symbolic"
                                        enabled: replyField.text.trim().length > 0
                                        onClicked: toastCard.submitReply()
                                    }
                                }
                            }
                        }
                        }
                    }
                }
            }
        }
    }
}
