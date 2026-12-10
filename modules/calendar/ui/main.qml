/*
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.private.digitalclock as DigitalClockPrivate
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.workspace.dbus as DBus
import "code/dateformat.js" as DateFormat
import "code/panelCapabilities.js" as PanelCapabilities
import "code/popupGeometry.js" as PopupGeometry
import "code/notificationPresentation.js" as NotificationPresentation

PlasmoidItem {
    id: root

    width: Kirigami.Units.gridUnit * 10
    height: Kirigami.Units.gridUnit * 4

    Plasmoid.backgroundHints: PlasmaCore.Types.ShadowBackground | PlasmaCore.Types.ConfigurableBackground

    // Tooltips must not cover the notification/calendar flyout.
    // Owned by the actual compact representation in the panel window.
    property var panelPopup: null
    readonly property bool flyoutOpen: !!panelPopup && panelPopup.visible
    // Independent optional capabilities: a panel may coordinate popups
    // without offering the rounded split-window blur renderer.
    property int panelCapabilityRevision: 0
    readonly property var panelContainment: Plasmoid.containment
    readonly property var panelApplets: panelContainment ? panelContainment.applets : []
    readonly property var popupCoordinator: {
        const revision = root.panelCapabilityRevision;
        void revision;
        return PanelCapabilities.findPanelCapability(root.panelContainment, root.panelApplets,
            ["prepareShellPopup", "restoreShellPopupFocus"]);
    }
    readonly property var splitBlurProvider: {
        const revision = root.panelCapabilityRevision;
        void revision;
        return PanelCapabilities.findPanelCapability(root.panelContainment, root.panelApplets,
            ["setSplitPopupBlur"]);
    }
    Connections {
        target: root.panelContainment
        ignoreUnknownSignals: true
        function onInternalActionsChanged() { ++root.panelCapabilityRevision; }
        function onAppletsChanged() { ++root.panelCapabilityRevision; }
    }
    readonly property bool allowSplitAcrylic: (Plasmoid.containmentDisplayHints
        & PlasmaCore.Types.ContainmentPrefersOpaqueBackground) === 0
    readonly property var popupVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var popupPanelWindow: panelPopup && panelPopup.visualParent
        ? panelPopup.visualParent.Window.window : null
    readonly property var popupScreenGeometry: PopupGeometry.resolveScreenGeometry(
        popupPanelWindow, panelContainment, Plasmoid.screenGeometry)
    readonly property real popupPanelExtent: popupPanelWindow
        ? (popupVerticalPanel ? popupPanelWindow.width : popupPanelWindow.height)
        : panelPopup && panelPopup.visualParent
            ? (popupVerticalPanel ? panelPopup.visualParent.width : panelPopup.visualParent.height) : 48
    toolTipMainText: flyoutOpen ? "" : Qt.locale().toString(currentTime, Qt.locale().dateFormat(Locale.LongFormat))
    toolTipSubText: flyoutOpen ? "" : Qt.locale().toString(currentTime, "ddd") + " "
        + formatTime(currentTime, Plasmoid.configuration.showSeconds >= 1) + " ("
        + (Plasmoid.configuration.lastSelectedTimezone === "Local" || currentTimeZone === systemClock.timeZone
            ? i18n("Local time") : currentTimeZone) + ")"
    Plasmoid.status: flyoutOpen ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus

    function toggleFlyout(previous = flyoutOpen) {
        if (panelPopup) panelPopup.toggle(previous);
    }

    readonly property string currentTimeZone: currentClock.timeZone
    readonly property var currentTime: currentClock.dateTime

    // Shared notification history, inhibition state, and 26H2 desktop toast presenter.
    readonly property alias notificationModel: notificationModel
    readonly property alias notificationSettings: notificationSettings
    readonly property int unreadNotifications: notificationModel.unreadNotificationsCount
    // KDE's flattened countChanged can fire before the grouping proxy chain
    // has processed rowsInserted. These counters are computed from the
    // filtered source model and update synchronously with notification arrival.
    readonly property int totalNotifications: NotificationPresentation.notificationCount(
        notificationModel.activeNotificationsCount, notificationModel.expiredNotificationsCount)
    readonly property bool notificationsAvailable: NotificationManager.Server.valid
    readonly property double manualDndRemaining: {
        const until = notificationSettings.notificationsInhibitedUntil;
        // Use the independent system clock to reevaluate a real deadline,
        // not the minute-granularity display clock or the selected timezone.
        const tick = systemClock.dateTime;
        void tick;
        return !!until && !isNaN(until.getTime())
            ? Math.max(0, until.getTime() - Date.now()) : 0;
    }
    readonly property bool manualDndActive: manualDndRemaining > 0
    readonly property bool computedInhibited: manualDndActive
        || notificationSettings.notificationsInhibitedByApplication
        || (notificationSettings.inhibitNotificationsWhenScreensMirrored && notificationSettings.screensMirrored)
        || (notificationSettings.inhibitNotificationsWhenFullscreen && notificationSettings.fullscreenFocused)

    property bool ownsInhibitionSync: false
    Component.onDestruction: {
        // Removing the clock must not leave its focus-owned DND deadline
        // active after the shared timer and taskbar suppression disappear.
        // stop() restores only the inhibition still owned by this session.
        if (focusSessionState?.running)
            focusSessionState.stop();
        NotificationPresentation.unregisterOwner("inhibition", root, "ownsInhibitionSync");
    }
    function syncInhibition() {
        if (ownsInhibitionSync && notificationsAvailable)
            NotificationManager.Server.inhibited = computedInhibited;
    }
    onOwnsInhibitionSyncChanged: syncInhibition()
    onComputedInhibitedChanged: syncInhibition()
    onNotificationsAvailableChanged: syncInhibition()

    readonly property bool notificationsInhibited: NotificationManager.Server.inhibited || computedInhibited
    readonly property string notificationIcon: !notificationsAvailable || notificationsInhibited
        ? "notifications-disabled-symbolic"
        : totalNotifications > 0 ? "notification-active-symbolic" : "notification-inactive-symbolic"
    readonly property string notificationStatusText: !notificationsAvailable
        ? i18n("Notification service not available")
        : notificationsInhibited ? i18n("Do not disturb mode active")
        : totalNotifications > 0
            ? i18np("%1 notification", "%1 notifications", totalNotifications)
            : i18n("No new notifications")

    NotificationManager.Settings { id: notificationSettings }

    // All themed panels share the running clock-owned session; no second
    // timer or separate DND state is created when another clock opens.
    readonly property var focusSession: popupCoordinator?.activeFocusSession ?? focusSessionState
    function publishFocusSession() {
        if (focusSessionState && typeof popupCoordinator?.publishFocusSession === "function")
            popupCoordinator.publishFocusSession(focusSessionState, focusSessionState.running);
    }
    onPopupCoordinatorChanged: publishFocusSession()
    FocusSession {
        id: focusSessionState
        settings: root.notificationsAvailable ? notificationSettings : null
        onRunningChanged: root.publishFocusSession()
        onSessionFinished: {
            if (!root.notificationsAvailable) return;
            // Send through the existing native notification service. Preserve
            // an independent manual/automatic DND rule on completion.
            DBus.SessionBus.asyncCall({
                service: "org.freedesktop.Notifications",
                path: "/org/freedesktop/Notifications",
                iface: "org.freedesktop.Notifications",
                member: "Notify",
                signature: "(susssasa{sv}i)",
                arguments: [i18n("Focus"), 0, "preferences-system-time",
                    i18n("Focus session complete"), i18n("Your focus session has ended."), [],
                    {"sound-name": "alarm-clock-elapsed"}, -1]
            });
        }
    }

    NotificationManager.Notifications {
        id: notificationModel
        showExpired: true
        showDismissed: true
        // Shared Plasma notifications and transfer jobs. The custom clock
        // owns notification history; ToastManager handles popup presentation.
        showJobs: notificationSettings.jobsInNotifications
        showAddedDuringInhibition: true
        showNotifications: true
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupApplicationsFlat
        groupLimit: 1
        expandUnread: false
        ignoreBlacklistDuringInhibition: true
        blacklistedDesktopEntries: notificationSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notificationSettings.historyBlacklistedServices
        // ToastManager applies the separate popup blacklist and urgency filters.
        urgencies: NotificationManager.Notifications.CriticalUrgency
                 | NotificationManager.Notifications.NormalUrgency
                 | (notificationSettings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency : 0)
    }

    onFlyoutOpenChanged: {
        if (flyoutOpen) {
            notificationModel.hideInhibitionSummary();
            for (let r = 0; r < notificationModel.count; ++r) {
                const idx = notificationModel.index(r, 0);
                if (idx.valid && !notificationModel.data(idx, NotificationManager.Notifications.ReadRole))
                    notificationModel.setData(idx, true, NotificationManager.Notifications.ReadRole);
            }
        } else {
            notificationModel.lastRead = undefined;
            notificationModel.collapseAllGroups();
        }
    }

    // Time format strings, updated by timeFormatCorrection().
    property string timeFormat
    property string timeFormatWithSeconds
    readonly property var clockTimeLocale: Plasmoid.configuration.use24hFormat === 1
        ? Qt.locale("en_US") : Qt.locale()

    // We need Local to be *always* present, even if not displayed, as it's
    // used for formatting and offset calculations.
    property list<string> allTimeZones

    PlasmaClock.Clock {
        id: currentClock
        timeZone: Plasmoid.configuration.lastSelectedTimezone
        // Second-by-second only while seconds are on screen: the flyout's
        // large clock shows them (it showed :00 with minute updates).
        trackSeconds: (root.flyoutOpen && Plasmoid.configuration.showTimeInNotificationCenter)
            || Plasmoid.configuration.showSeconds === 2
    }

    PlasmaClock.Clock {
        id: systemClock
        // Only the last minute before a manual DND deadline needs
        // second-level precision, not a long-running manual DND session.
        trackSeconds: root.manualDndActive && root.manualDndRemaining <= 60000
    }

    function initTimeZones() {
        const timeZones = [];
        if (Plasmoid.configuration.selectedTimeZones.indexOf("Local") === -1) {
            timeZones.push("Local");
        }
        root.allTimeZones = timeZones.concat(Plasmoid.configuration.selectedTimeZones);
    }

    function formatTime(dateTime: date, showSeconds: bool): string {
        let formattedTime;
        if (showSeconds) {
            formattedTime = DateFormat.formatClockTime(root.clockTimeLocale, dateTime, root.timeFormatWithSeconds);
        } else {
            formattedTime = DateFormat.formatClockTime(root.clockTimeLocale, dateTime, root.timeFormat);
        }

        // If the date differs from the current clock's date, append the day name.
        if (dateTime.getFullYear() !== currentClock.dateTime.getFullYear()
                || dateTime.getMonth() !== currentClock.dateTime.getMonth()
                || dateTime.getDate() !== currentClock.dateTime.getDate()) {
            formattedTime += " " + Qt.locale().toString(dateTime, "dddd");
        }

        return formattedTime;
    }

    function formatOffset(dateTime: date): string {
        const offset = Math.round((dateTime - currentClock.dateTime) / (1000 * 60));

        if (offset === 0) {
            return "";
        }

        // Math.floor rounds negative values away from zero (-7.5 → -8), so
        // take the absolute value first.
        const hourOffset = Math.floor(Math.abs(offset) / 60);
        // % keeps the sign of the dividend; the sign is already expressed by
        // "later"/"earlier", so render "7:30 earlier", not "7:-30 earlier".
        const minuteOffset = Math.abs(offset % 60);
        const paddedMinutes = String(minuteOffset).padStart(2, "0");

        if (offset > 0) {
            if (minuteOffset === 0) {
                return i18ncp("@info offset from current time", " • %1 hour later", " • %1 hours later", hourOffset);
            } else {
                return i18nc("@info offset from current time in hours and minutes", " • %1:%2 later", hourOffset, paddedMinutes);
            }
        } else {
            if (minuteOffset === 0) {
                return i18ncp("@info offset from current time", " • %1 hour earlier", " • %1 hours earlier", hourOffset);
            } else {
                return i18nc("@info offset from current time in hours and minutes", " • %1:%2 earlier", hourOffset, paddedMinutes);
            }
        }
    }

    function selectedTimeZonesDeduplicatingExplicitLocalTimeZone(): /* [string] */ var {
        // Suppress duplicates when the user has added their local city explicitly
        // and is currently back in their normal local time zone.
        const selected = Plasmoid.configuration.selectedTimeZones;
        return DigitalClockPrivate.TimeZoneUtils.sortedTimeZones(selected.includes("Local")
            ? selected.filter(timeZone => timeZone === "Local" || timeZone !== systemClock.timeZone)
            : selected);
    }

    // Computes time format strings based on locale and user settings.
    function timeFormatCorrection(timeFormatString = Qt.locale().timeFormat(Locale.ShortFormat)) {
        const formats = DateFormat.clockFormats(Plasmoid.configuration.use24hFormat, timeFormatString);
        root.timeFormat = formats.time;
        root.timeFormatWithSeconds = formats.seconds;
    }

    // Same shell-role Dialog used by Start. AppletPopup always draws one
    // shared frame; Dialog.NoBackground permits a genuinely clear gap.
    preferredRepresentation: compactRep
    compactRepresentation: compactRep
    fullRepresentation: compactRep
    Component {
        id: compactRep
        CompactRepresentation { plasmoidItem: root }
    }
    function closeFlyout() {
        if (!panelPopup) return;
        if (typeof panelPopup.dismissFromUser === "function")
            panelPopup.dismissFromUser();
        else
            panelPopup.visible = false;
    }
    function closeFlyoutForExternalWindow() {
        if (!panelPopup) return;
        if (typeof panelPopup.dismissForExternalWindow === "function")
            panelPopup.dismissForExternalWindow();
        else
            panelPopup.visible = false;
    }
    activationTogglesExpanded: false
    Connections {
        target: Plasmoid
        ignoreUnknownSignals: true
        function onActivated() { root.toggleFlyout(); }
        function onContainmentChanged() {
            root.closeFlyout();
            ++root.panelCapabilityRevision;
        }
        function onDestroyedChanged() {
            if (Plasmoid.destroyed) {
                root.closeFlyout();
                if (focusSessionState?.running)
                    focusSessionState.stop();
            }
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onSelectedTimeZonesChanged() {
            root.initTimeZones();
        }
        function onUse24hFormatChanged() {
            root.timeFormatCorrection();
        }
        function onShowSecondsChanged() {
            root.timeFormatCorrection();
        }
    }

    Component.onCompleted: {
        // Previous layout templates explicitly stored mode 1 even though
        // the comment said "follow region". Migrate that legacy default
        // once; later deliberate selections of English AM/PM remain valid.
        if (!Plasmoid.configuration.regionalClockDefaultsMigrated) {
            if (Plasmoid.configuration.use24hFormat === 1)
                Plasmoid.configuration.use24hFormat = 3;
            if (Plasmoid.configuration.dateFormat === "shortDate")
                Plasmoid.configuration.dateFormat = "regionalDate";
            Plasmoid.configuration.regionalClockDefaultsMigrated = true;
        }
        Plasmoid.configuration.selectedTimeZones =
            DigitalClockPrivate.TimeZoneUtils.sortedTimeZones(Plasmoid.configuration.selectedTimeZones);

        root.initTimeZones();
        root.timeFormatCorrection();
        NotificationPresentation.registerOwner("inhibition", root, "ownsInhibitionSync");
    }
}
