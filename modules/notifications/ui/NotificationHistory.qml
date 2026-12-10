/*
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls as QQC2
import QtQml.Models
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.notificationmanager as NotificationManager
import org.kde.kcmutils as KCMUtils
import "code/dateformat.js" as DateFormat
import "code/clockMetrics.js" as ClockMetrics
import "code/controlMetrics.js" as ControlMetrics
import "code/notificationPresentation.js" as NotificationPresentation
import "nativeAssetCache.js" as NativeAssets

// 1:1 Windows 11 26H2 Notification Center over Plasma's shared notification history.
ColumnLayout {
    id: history
    required property date currentTime
    readonly property string todayKey: currentTime.toDateString()
    required property bool notificationsAvailable
    required property bool effectiveDnd
    property var timeLocale: Qt.locale()
    property string timeFormat: "h:mm AP"
    spacing: 8

    readonly property int headerHeight: 28
    readonly property int emptyHeight: 64
    readonly property int dndHeight: Math.ceil(22 + 4 + Math.max(28, dndMessage.implicitHeight) + 6 + 20)
    readonly property int activeChromeHeight: headerHeight + (effectiveDnd ? spacing + dndHeight : 0) + spacing
    readonly property int minimumSectionHeight: activeChromeHeight + emptyHeight
    readonly property int preferredSectionHeight: notificationModel.count > 0
        ? activeChromeHeight + Math.max(76, Math.ceil(list.contentHeight) + 2)
        : activeChromeHeight + emptyHeight
    readonly property bool actionMenuOpen: actionMenu.menuOpen

    signal closeHostRequested()
    signal openExternalWindowRequested()

    function closeActionMenu() {
        actionMenu.close();
    }

    function openNotificationSettings() {
        // Launch while the flyout window still holds Wayland focus so Qt mints a valid
        // XDG_ACTIVATION_TOKEN, then dismiss without restoring previous popup focus.
        KCMUtils.KCMLauncher.openSystemSettings("kcm_notifications");
        actionMenu.close();
        history.openExternalWindowRequested();
    }

    readonly property var highPriorityList: Plasmoid.configuration.highPriorityApplications || []

    function senderPriorityKey(desktopEntry, notifyRcName, applicationName) {
        const de = String(desktopEntry || "").trim();
        if (de.length > 0) return "app:" + de;
        const rc = String(notifyRcName || "").trim();
        if (rc.length > 0) return "svc:" + rc;
        const nm = String(applicationName || "").trim();
        return nm.length > 0 ? "name:" + nm.toLowerCase() : "";
    }

    function senderRawIdentifier(desktopEntry, notifyRcName, applicationName) {
        const de = String(desktopEntry || "").trim();
        if (de.length > 0) return de;
        const rc = String(notifyRcName || "").trim();
        if (rc.length > 0) return rc;
        return senderPriorityKey(desktopEntry, notifyRcName, applicationName);
    }

    function isSenderHighPriority(desktopEntry, notifyRcName, applicationName) {
        const list = history.highPriorityList;
        if (!list || list.length === 0) return false;
        const key = senderPriorityKey(desktopEntry, notifyRcName, applicationName);
        const raw = senderRawIdentifier(desktopEntry, notifyRcName, applicationName);
        return (key.length > 0 && list.indexOf(key) !== -1)
            || (raw.length > 0 && list.indexOf(raw) !== -1);
    }

    function toggleSenderHighPriority(desktopEntry, notifyRcName, applicationName) {
        const raw = senderRawIdentifier(desktopEntry, notifyRcName, applicationName);
        const key = senderPriorityKey(desktopEntry, notifyRcName, applicationName);
        if (raw.length === 0 && key.length === 0) return;
        const current = (Plasmoid.configuration.highPriorityApplications || []).slice();
        const filtered = current.filter(item => item !== raw && item !== key);
        if (filtered.length === current.length) {
            filtered.push(raw.length > 0 ? raw : key);
        }
        Plasmoid.configuration.highPriorityApplications = filtered;
    }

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

    property int modelRevision: 0
    readonly property bool contextMenuOnHeader: !!actionMenu.actionTarget && actionMenu.actionTarget.onHeader

    function menuRowMatches(row, target) {
        if (!target || row < 0 || row >= notificationModel.count)
            return false;
        const isGroup = !!rowData(row, "isGroup", NotificationManager.Notifications.IsGroupRole);
        if (isGroup !== target.isGroup)
            return false;
        const sender = senderPriorityKey(
            rowData(row, "desktopEntry", NotificationManager.Notifications.DesktopEntryRole),
            rowData(row, "notifyRcName", NotificationManager.Notifications.NotifyRcNameRole),
            rowData(row, "applicationName", NotificationManager.Notifications.ApplicationNameRole));
        if (sender !== target.senderKey)
            return false;
        if (isGroup)
            return sender.length > 0 && String(rowData(row, "originName",
                NotificationManager.Notifications.OriginNameRole) || "") === target.originName;
        return target.id !== undefined && target.id !== null
            && NotificationPresentation.sameId(rowData(row, "notificationId", NotificationManager.Notifications.IdRole), target.id)
            && Number(rowData(row, "type", NotificationManager.Notifications.TypeRole)) === Number(target.type);
    }

    function menuTargetRow(target) {
        if (!target)
            return -1;
        if (target.persistentIndex) {
            // A removed persistent row is invalid. Do not substitute a new
            // notification from the same sender after the original disappears.
            const index = target.persistentIndex;
            return index.valid && menuRowMatches(index.row, target) ? index.row : -1;
        }
        if (target.card && menuRowMatches(target.card.sourceRow, target))
            return target.card.sourceRow;
        let match = -1;
        for (let row = 0; row < notificationModel.count; ++row) {
            if (menuRowMatches(row, target)) {
                if (match !== -1)
                    return -1;
                match = row;
            }
        }
        return match;
    }

    function rowData(row, roleName, roleEnum) {
        if (row < 0 || row >= notificationModel.count) return undefined;
        if (typeof notificationModel.get === "function") {
            const entry = notificationModel.get(row);
            return entry ? entry[roleName] : undefined;
        }
        return notificationModel.data(notificationModel.index(row, 0), roleEnum);
    }

    function parentGroupRow(row) {
        const revision = modelRevision;
        void revision;
        if (row < 0 || row >= notificationModel.count) return -1;
        if (!rowData(row, "isInGroup", NotificationManager.Notifications.IsInGroupRole))
            return rowData(row, "isGroup", NotificationManager.Notifications.IsGroupRole) ? row : -1;
        if (typeof notificationModel.groupIndex === "function") {
            const gIdx = notificationModel.groupIndex(notificationModel.index(row, 0));
            if (gIdx && gIdx.valid && gIdx.row >= 0)
                return gIdx.row;
        }
        for (let r = row - 1; r >= 0; --r) {
            if (!rowData(r, "isInGroup", NotificationManager.Notifications.IsInGroupRole))
                return rowData(r, "isGroup", NotificationManager.Notifications.IsGroupRole) ? r : -1;
        }
        return -1;
    }

    function toggleGroupExpanded(groupRow) {
        if (groupRow < 0 || groupRow >= notificationModel.count) return;
        const current = !!rowData(groupRow, "isGroupExpanded", NotificationManager.Notifications.IsGroupExpandedRole);
        if (typeof notificationModel.setProperty === "function") {
            notificationModel.setProperty(groupRow, "isGroupExpanded", !current);
        } else if (typeof notificationModel.setData === "function") {
            notificationModel.setData(notificationModel.index(groupRow, 0),
                !current, NotificationManager.Notifications.IsGroupExpandedRole);
        }
        history.modelRevision++;
    }

    function closeRowOrGroup(row) {
        if (row < 0 || row >= notificationModel.count) return;
        if (typeof notificationModel.close === "function") {
            notificationModel.close(notificationModel.index(row, 0));
        } else if (typeof notificationModel.remove === "function") {
            notificationModel.remove(row);
        }
    }

    readonly property bool hasClearable: {
        const revision = modelRevision;
        void revision;
        for (let row = 0; row < notificationModel.count; ++row) {
            if (rowData(row, "closable", NotificationManager.Notifications.ClosableRole))
                return true;
        }
        return false;
    }

    function scheduleGroupSort() {
        Qt.callLater(sortedModel.resortGroups);
    }

    function modelStructureChanged() {
        history.modelRevision++;
        scheduleGroupSort();
    }

    Connections {
        target: history.notificationModel
        ignoreUnknownSignals: true
        function onDataChanged(topLeft, bottomRight, roles) {
            // Jobs update their progress, timestamps and text frequently.
            // Only role changes affecting grouping, identity or closability
            // invalidate our derived rows. Unknown role lists remain conservative.
            const unknown = !roles || roles.length === 0
                || typeof history.notificationModel.get === "function";
            const affectsOrder = unknown || [
                NotificationManager.Notifications.IsGroupRole,
                NotificationManager.Notifications.IsInGroupRole,
                NotificationManager.Notifications.DesktopEntryRole,
                NotificationManager.Notifications.NotifyRcNameRole,
                NotificationManager.Notifications.ApplicationNameRole
            ].some(role => roles.indexOf(role) !== -1);
            if (affectsOrder || [
                NotificationManager.Notifications.IdRole,
                NotificationManager.Notifications.TypeRole,
                NotificationManager.Notifications.ClosableRole,
                NotificationManager.Notifications.HasReplyActionRole,
                NotificationManager.Notifications.ExpiredRole,
                NotificationManager.Notifications.GroupChildrenCountRole,
                NotificationManager.Notifications.ExpandedGroupChildrenCountRole,
                NotificationManager.Notifications.IsGroupExpandedRole
            ].some(role => roles.indexOf(role) !== -1))
                history.modelRevision++;
            if (affectsOrder)
                history.scheduleGroupSort();
        }
        function onModelReset() { history.modelStructureChanged(); }
        function onRowsInserted() { history.modelStructureChanged(); }
        function onRowsRemoved() { history.modelStructureChanged(); }
        function onRowsMoved() { history.modelStructureChanged(); }
        function onLayoutChanged() { history.modelStructureChanged(); }
    }

    onHighPriorityListChanged: history.modelStructureChanged()

    Win11Palette { id: wmColors }
    readonly property alias themePalette: wmColors

    required property var notificationModel
    required property var settings

    NotificationActionMenu {
        id: actionMenu
        inlineOverlay: true
        settings: history.settings
        onToggleExpandRequested: target => {
            const row = history.menuTargetRow(target);
            if (row >= 0 && target.card && target.card.sourceRow === row)
                target.card.toggleExpandFromMenu();
        }
        onTogglePriorityRequested: target => {
            if (target)
                history.toggleSenderHighPriority(target.desktopEntry, target.notifyRcName, target.applicationName);
        }
        onSettingsOpened: history.openExternalWindowRequested()
        onSenderDisabled: target => {
            const targetRow = history.menuTargetRow(target);
            if (targetRow >= 0) {
                const gRow = history.parentGroupRow(targetRow);
                history.closeRowOrGroup(gRow >= 0 ? gRow : targetRow);
            }
        }
    }

    property bool manualDnd: {
        const until = settings.notificationsInhibitedUntil;
        return !!until && !isNaN(until.getTime()) && until.getTime() > history.currentTime.getTime();
    }

    function toggleDnd() {
        if (manualDnd) {
            settings.notificationsInhibitedUntil = undefined;
        } else {
            const until = new Date();
            until.setFullYear(until.getFullYear() + 1);
            settings.notificationsInhibitedUntil = until;
        }
        settings.save();
    }

    function clearAll() {
        if (typeof notificationModel.makePersistentModelIndex !== "function") {
            for (let row = notificationModel.count - 1; row >= 0; --row) {
                if (rowData(row, "closable", NotificationManager.Notifications.ClosableRole))
                    closeRowOrGroup(row);
            }
            return;
        }
        const targets = [];
        for (let row = notificationModel.count - 1; row >= 0; --row) {
            const idx = notificationModel.index(row, 0);
            if (!notificationModel.data(idx, NotificationManager.Notifications.IsInGroupRole)
                    && notificationModel.data(idx, NotificationManager.Notifications.ClosableRole))
                targets.push(notificationModel.makePersistentModelIndex(idx));
        }
        for (const target of targets) {
            if (target && target.valid) {
                const idx = notificationModel.index(target.row, 0);
                notificationModel.close(idx);
            }
        }
    }

    component QuietIconButton: Rectangle {
        id: qbtn
        property string glyph: "close"
        property string tooltipText: ""
        property int glyphSize: 12
        signal clicked()

        implicitWidth: 24
        implicitHeight: 24
        radius: ControlMetrics.controlCornerRadius
        color: btnTap.pressed ? history.themePalette.pressed
            : (btnHover.hovered || activeFocus ? history.themePalette.hover : "transparent")
        activeFocusOnTab: visible && opacity > 0
        Accessible.role: Accessible.Button
        Accessible.name: tooltipText
        Accessible.onPressAction: qbtn.clicked()
        Keys.onReturnPressed: qbtn.clicked()
        Keys.onEnterPressed: qbtn.clicked()
        Keys.onSpacePressed: qbtn.clicked()

        HoverHandler { id: btnHover }
        TapHandler {
            id: btnTap
            acceptedButtons: Qt.LeftButton
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: qbtn.clicked()
        }

        NotificationFluentIcon {
            anchors.centerIn: parent
            width: qbtn.glyphSize
            height: qbtn.glyphSize
            glyph: qbtn.glyph
            color: history.themePalette.textSecondary
        }

        PlasmaComponents.ToolTip {
            text: qbtn.tooltipText
            visible: btnHover.hovered && qbtn.tooltipText.length > 0 && qbtn.opacity > 0.5
        }
    }

    RowLayout {
        id: historyHeader
        Layout.fillWidth: true
        Layout.preferredHeight: history.headerHeight
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight
        spacing: 6

        PlasmaComponents.Label {
            Layout.fillWidth: true
            text: i18n("Notifications")
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: history.themePalette.text
            elide: Text.ElideRight
        }

        FlyoutButton {
            id: dndToggle
            objectName: "wmDndToggleButton"
            quiet: true
            implicitHeight: ClockMetrics.compactActionButtonExtent
            padding: 4
            leftPadding: 4
            rightPadding: 4
            Layout.preferredWidth: textFallback ? Math.min(84, implicitWidth) : ClockMetrics.compactActionButtonExtent
            Layout.preferredHeight: ClockMetrics.compactActionButtonExtent
            missingIconText: i18n("DND")
            text: history.effectiveDnd && !history.manualDnd
                ? i18n("Do not disturb is active due to a rule or application")
                : i18n("Do not disturb")
            nativeIconName: "notification-disabled-symbolic"
            attentionActive: history.effectiveDnd
            enabled: history.notificationsAvailable
            display: PlasmaComponents.AbstractButton.IconOnly
            checkable: true
            checked: history.manualDnd
            onClicked: history.toggleDnd()
            PlasmaComponents.ToolTip { text: parent.text }
        }

        FlyoutButton {
            objectName: "wmClearNotifications"
            text: i18n("Clear all")
            visible: history.hasClearable
            enabled: visible
            onClicked: history.clearAll()
        }
    }

    Item {
        objectName: "wmDoNotDisturbBanner"
        Layout.fillWidth: true
        Layout.preferredHeight: history.dndHeight
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight
        visible: history.effectiveDnd

        RowLayout {
            id: dndTitle
            anchors.left: parent.left
            anchors.right: parent.right
            height: 22
            spacing: 6
            Item {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                Kirigami.Icon {
                    anchors.fill: parent
                    source: dndToggle.nativeIconSource
                    fallback: ""
                    visible: dndToggle.nativeIconSource.length > 0
                    isMask: true
                    roundToIconSize: false
                    color: history.themePalette.text
                }
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: i18n("Do not disturb is on")
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: history.themePalette.text
                elide: Text.ElideRight
            }
        }

        PlasmaComponents.Label {
            id: dndMessage
            anchors.top: dndTitle.bottom
            anchors.topMargin: 4
            anchors.left: parent.left
            anchors.right: parent.right
            text: history.highPriorityList.length > 0
                ? i18n("You'll only see banners for priority notifications and alarms.")
                : i18n("Based on your do not disturb settings, you'll only see banners for alarms.")
            textFormat: Text.PlainText
            color: history.themePalette.textSecondary
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        PlasmaComponents.Label {
            objectName: "wmNotificationSettingsLink"
            anchors.top: dndMessage.bottom
            anchors.topMargin: 6
            anchors.left: parent.left
            text: i18n("Notification settings")
            textFormat: Text.PlainText
            color: history.themePalette.accentLink
            font.pixelSize: 12
            font.underline: linkHover.hovered
            activeFocusOnTab: true
            Accessible.role: Accessible.Link
            Accessible.name: text
            Accessible.onPressAction: history.openNotificationSettings()
            Keys.onReturnPressed: history.openNotificationSettings()
            Keys.onEnterPressed: history.openNotificationSettings()
            Keys.onSpacePressed: history.openNotificationSettings()
            TapHandler { onTapped: history.openNotificationSettings() }
            HoverHandler { id: linkHover; cursorShape: Qt.PointingHandCursor }
        }
    }

    PlasmaComponents.Label {
        objectName: "wmEmptyNotifications"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        Layout.preferredHeight: history.emptyHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: history.notificationsAvailable ? i18n("No new notifications") : i18n("Notification service not available")
        color: history.themePalette.textSecondary
        font.pixelSize: 12
        visible: notificationModel.count === 0
    }

    ListView {
        id: list
        objectName: "wmNotificationList"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        Layout.preferredHeight: Math.max(history.emptyHeight, contentHeight)
        visible: count > 0
        interactive: contentHeight > height + 2
        // Keep a bounded look-ahead without instantiating several screens of
        // image probes for a long notification history.
        cacheBuffer: 600
        model: sortedModel
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        HoverHandler { id: listHover }
        add: Transition {
            enabled: Kirigami.Units.shortDuration > 0
            ParallelAnimation {
                NumberAnimation {
                    property: "opacity"
                    from: 0.0
                    to: 1.0
                    duration: Kirigami.Units.shortDuration > 0 ? 180 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
                NumberAnimation {
                    property: "x"
                    from: list.LayoutMirroring.enabled ? -24 : 24
                    to: 0
                    duration: Kirigami.Units.shortDuration > 0 ? 180 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
        }
        displaced: Transition {
            enabled: Kirigami.Units.shortDuration > 0
            ParallelAnimation {
                NumberAnimation {
                    property: "y"
                    duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
                NumberAnimation {
                    property: "x"
                    to: 0
                    duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
                NumberAnimation {
                    property: "opacity"
                    to: 1.0
                    duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
        }
        QQC2.ScrollBar.vertical: FluentScrollBar {
            objectName: "wmNotificationScrollBar"
            dark: history.themePalette.isDark
            viewportHovered: listHover.hovered
            scrolling: list.moving || list.flicking
        }
        Kirigami.WheelHandler {
            target: list
            filterMouseEvents: true
            blockTargetWheel: true
            keyNavigationEnabled: false
            verticalStepSize: 120
        }
    }

    DelegateModel {
        id: sortedModel
        model: history.notificationModel

        function sourceRowForVisual(visIdx) {
            if (visIdx < 0 || visIdx >= items.count) return -1;
            // modelIndex() takes a source row, not a reordered visual index.
            return NotificationPresentation.sourceRow(items.get(visIdx).model, history.notificationModel.count);
        }

        function resortGroups() {
            const total = history.notificationModel ? history.notificationModel.count : 0;
            if (total <= 1 || items.count !== total) return;

            const highRows = [];
            const normalRows = [];
            let currentBlock = [];
            let currentHigh = false;

            for (let r = 0; r < total; ++r) {
                const inGrp = !!history.rowData(r, "isInGroup", NotificationManager.Notifications.IsInGroupRole);
                if (!inGrp) {
                    if (currentBlock.length > 0) {
                        if (currentHigh) highRows.push(...currentBlock);
                        else normalRows.push(...currentBlock);
                    }
                    currentBlock = [r];
                    const de = history.rowData(r, "desktopEntry", NotificationManager.Notifications.DesktopEntryRole);
                    const rc = history.rowData(r, "notifyRcName", NotificationManager.Notifications.NotifyRcNameRole);
                    const an = history.rowData(r, "applicationName", NotificationManager.Notifications.ApplicationNameRole);
                    currentHigh = history.isSenderHighPriority(de, rc, an);
                } else {
                    currentBlock.push(r);
                }
            }
            if (currentBlock.length > 0) {
                if (currentHigh) highRows.push(...currentBlock);
                else normalRows.push(...currentBlock);
            }

            const desired = highRows.concat(normalRows);
            // Query the native model once per row. Move contiguous runs and
            // maintain the permutation locally instead of repeatedly crossing
            // the QML/model boundary in the inner scan.
            const current = [];
            const seen = new Set();
            for (let i = 0; i < total; ++i) {
                const row = sourceRowForVisual(i);
                if (row < 0 || seen.has(row))
                    return;
                seen.add(row);
                current.push(row);
            }
            for (let targetVis = 0; targetVis < desired.length;) {
                if (current[targetVis] === desired[targetVis]) {
                    ++targetVis;
                    continue;
                }
                const scan = current.indexOf(desired[targetVis], targetVis + 1);
                if (scan < 0)
                    return;
                let count = 1;
                while (scan + count < total && targetVis + count < total
                        && current[scan + count] === desired[targetVis + count])
                    ++count;
                items.move(scan, targetVis, count);
                const moved = current.splice(scan, count);
                current.splice(targetVis, 0, ...moved);
                targetVis += count;
            }
        }

        Component.onCompleted: history.scheduleGroupSort()

        delegate: Item {
            id: card
            required property int index
            required property var model
            readonly property int sourceRow: {
                const rev = history.modelRevision;
                void rev;
                return NotificationPresentation.sourceRow(card.model, history.notificationModel.count);
            }
            readonly property bool isGroup: !!model?.isGroup
            readonly property bool inGroup: !!model?.isInGroup
            readonly property bool isJob: Number(model?.type ?? -1) === Number(NotificationManager.Notifications.JobType)
            readonly property bool runningJob: isJob
                && Number(model?.jobState ?? NotificationManager.Notifications.JobStateStopped)
                    !== Number(NotificationManager.Notifications.JobStateStopped)
            readonly property var notificationId: model?.notificationId
            readonly property bool canReply: {
                // Plasma may clear inline reply on actual expiry without
                // including HasReplyActionRole in the changed roles.
                void history.modelRevision;
                const idx = actionIndex();
                return !!idx && !!notificationModel.data(idx, NotificationManager.Notifications.HasReplyActionRole);
            }
            property bool bodyExpanded: false
            property real swipeOffset: 0
            property bool swipingOut: false

            readonly property int groupRow: history.parentGroupRow(sourceRow)
            readonly property int groupTotalCount: {
                const rev = history.modelRevision;
                void rev;
                if (isGroup)
                    return Number(model?.groupChildrenCount) || 0;
                if (groupRow >= 0)
                    return Number(history.rowData(groupRow, "groupChildrenCount", NotificationManager.Notifications.GroupChildrenCountRole)) || 0;
                return 0;
            }
            readonly property int groupExpandedCount: {
                const rev = history.modelRevision;
                void rev;
                if (isGroup)
                    return Number(model?.expandedGroupChildrenCount) || 1;
                if (groupRow >= 0)
                    return Number(history.rowData(groupRow, "expandedGroupChildrenCount", NotificationManager.Notifications.ExpandedGroupChildrenCountRole)) || 1;
                return 1;
            }
            readonly property bool groupExpanded: {
                const rev = history.modelRevision;
                void rev;
                if (isGroup)
                    return !!model?.isGroupExpanded;
                if (groupRow >= 0)
                    return !!history.rowData(groupRow, "isGroupExpanded", NotificationManager.Notifications.IsGroupExpandedRole);
                return false;
            }
            readonly property int hiddenGroupCount: Math.max(0, groupTotalCount - groupExpandedCount)
            readonly property bool showExpandGroupPill: inGroup && !groupExpanded && hiddenGroupCount > 0 && sourceRow === groupRow + 1
            readonly property bool showCollapseGroupPill: inGroup && groupExpanded && groupTotalCount > 1 && sourceRow === groupRow + groupExpandedCount
            readonly property bool bodyExpandable: !isGroup && (summaryLabel.truncated || bodyLabel.truncated || bodyExpanded)
            readonly property bool menuOpenForThis: actionMenu.menuOpen && !!actionMenu.actionTarget
                && actionMenu.actionTarget.card === card && actionMenu.actionTarget.id === notificationId
            readonly property bool senderHighPriority: {
                const rev = history.modelRevision;
                void rev;
                return history.isSenderHighPriority(model?.desktopEntry, model?.notifyRcName, model?.applicationName);
            }
            readonly property bool canSetSenderPriority: !history.isSystemDaemon(model?.applicationName, model?.applicationIconName)
                && history.senderPriorityKey(model?.desktopEntry, model?.notifyRcName, model?.applicationName).length > 0

            readonly property string senderDisplayName: history.displaySenderName(model?.applicationName, model?.applicationIconName)
            readonly property string distinctIconName: history.distinctNotificationIcon(
                model?.iconName, model?.applicationIconName, model?.desktopEntry, model?.notifyRcName, model?.applicationName)
            readonly property bool hasImageCandidate: !isGroup
                && model?.image !== undefined && model?.image !== null && model?.image !== ""
            property bool leadingImageFailed: false
            readonly property var watchedImage: model?.image
            onWatchedImageChanged: leadingImageFailed = false

            onNotificationIdChanged: {
                if (replyInput) replyInput.clear();
                bodyExpanded = false;
                swipeOffset = 0;
                swipingOut = false;
                leadingImageFailed = false;
                appLogoIcon.fallbackStage = 0;
            }

            width: Math.max(1, list.width - (list.contentHeight > list.height + 2 ? 12 : 2))
            implicitHeight: content.implicitHeight
            height: implicitHeight

            function toggleExpandFromMenu() {
                if (card.bodyExpandable)
                    card.bodyExpanded = !card.bodyExpanded;
            }

            function openContextMenu(anchorItem, lx, ly, onHeader) {
                const idx = sourceIndex();
                if (!idx) return;
                actionMenu.openFor(anchorItem, lx, ly, {
                    target: {
                        card: card,
                        id: card.notificationId,
                        persistentIndex: typeof history.notificationModel.makePersistentModelIndex === "function"
                            ? history.notificationModel.makePersistentModelIndex(idx) : null,
                        originName: String(card.model?.originName || ""),
                        type: card.model?.type,
                        isGroup: card.isGroup,
                        onHeader: !!onHeader,
                        senderKey: history.senderPriorityKey(card.model?.desktopEntry, card.model?.notifyRcName, card.model?.applicationName),
                        desktopEntry: card.model?.desktopEntry || "",
                        notifyRcName: card.model?.notifyRcName || "",
                        applicationName: card.model?.applicationName || ""
                    },
                    senderName: card.senderDisplayName,
                    desktopEntry: card.model?.desktopEntry || "",
                    notifyRcName: card.model?.notifyRcName || "",
                    isGroupMenu: !!onHeader,
                    canDisableSender: !history.isSystemDaemon(card.model?.applicationName, card.model?.applicationIconName)
                        && (String(card.model?.desktopEntry || "").length > 0 || String(card.model?.notifyRcName || "").length > 0),
                    canToggleExpand: !onHeader && card.bodyExpandable,
                    isExpanded: card.bodyExpanded,
                    canTogglePriority: !!onHeader && card.canSetSenderPriority,
                    isHighPriority: card.senderHighPriority
                });
            }

            function sourceIndex() {
                const row = sourceRow;
                if (row < 0)
                    return null;
                const idx = notificationModel.index(row, 0);
                if (!idx.valid || !!notificationModel.data(idx, NotificationManager.Notifications.IsGroupRole) !== isGroup)
                    return null;
                if (!isGroup && (!NotificationPresentation.sameId(
                            notificationModel.data(idx, NotificationManager.Notifications.IdRole), notificationId)
                        || Number(notificationModel.data(idx, NotificationManager.Notifications.TypeRole)) !== Number(model?.type)))
                    return null;
                return idx;
            }

            function dismissCurrent() {
                const idx = sourceIndex();
                if (idx)
                    history.closeRowOrGroup(idx.row);
            }

            function actionIndex() {
                return isGroup || isJob ? null : sourceIndex();
            }

            function submitReply() {
                const text = replyInput.text;
                const idx = actionIndex();
                if (!idx || !text.trim()
                        || !notificationModel.data(idx, NotificationManager.Notifications.HasReplyActionRole))
                    return;
                const behavior = model?.resident ? NotificationManager.Notifications.None
                                                 : NotificationManager.Notifications.Close;
                replyInput.clear();
                notificationModel.reply(idx, text, behavior);
            }

            function invoke(name) {
                const idx = actionIndex();
                if (!idx)
                    return;
                // Setting ExpiredRole for presentation is not the same as
                // native expiry, which removes these action capabilities.
                if (name === "default") {
                    if (!notificationModel.data(idx, NotificationManager.Notifications.HasDefaultActionRole))
                        return;
                } else {
                    const names = notificationModel.data(idx, NotificationManager.Notifications.ActionNamesRole);
                    if (!names || !Array.from(names).includes(name))
                        return;
                }
                const resident = !!model?.resident;
                const behavior = resident ? NotificationManager.Notifications.None
                                          : NotificationManager.Notifications.Close;
                // Use the window that received the click for Wayland activation.
                if (history.Window.window)
                    notificationModel.window = history.Window.window;
                if (name === "default")
                    notificationModel.invokeDefaultAction(idx, behavior);
                else
                    notificationModel.invokeAction(idx, name, behavior);
                if (!resident)
                    history.openExternalWindowRequested();
            }

            NumberAnimation {
                id: snapBackAnim
                target: card
                property: "swipeOffset"
                to: 0
                duration: Kirigami.Units.shortDuration > 0 ? 180 : 0
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                id: swipeDismissAnim
                target: card
                property: "swipeOffset"
                duration: Kirigami.Units.shortDuration > 0 ? 140 : 0
                easing.type: Easing.OutQuad
                onFinished: {
                    if (card.swipingOut) {
                        card.swipingOut = false;
                        card.dismissCurrent();
                    }
                }
            }

            DragHandler {
                id: swipeDrag
                enabled: !!card.model?.closable && !card.runningJob
                target: null
                xAxis.enabled: true
                yAxis.enabled: false
                dragThreshold: 10
                onActiveTranslationChanged: {
                    if (active) {
                        snapBackAnim.stop();
                        card.swipeOffset = activeTranslation.x;
                    }
                }
                onActiveChanged: {
                    if (!active && !card.swipingOut) {
                        const threshold = Math.max(72, card.width * 0.28);
                        if (Math.abs(card.swipeOffset) >= threshold) {
                            card.swipingOut = true;
                            swipeDismissAnim.to = card.swipeOffset >= 0 ? card.width : -card.width;
                            swipeDismissAnim.restart();
                        } else {
                            snapBackAnim.restart();
                        }
                    }
                }
            }

            ColumnLayout {
                id: content
                x: card.swipeOffset
                width: parent.width
                anchors.top: parent.top
                spacing: 4
                opacity: Math.max(0.08, 1.0 - Math.abs(card.swipeOffset) / Math.max(120, card.width * 0.85))

                // 26H2 Group Header: [16x16 App Icon] App Name ... [hover-only ×]
                Item {
                    id: groupHeaderContainer
                    objectName: "wmNotificationGroupHeader"
                    Layout.fillWidth: true
                    Layout.minimumHeight: ClockMetrics.groupHeaderMinHeight
                    Layout.preferredHeight: ClockMetrics.groupHeaderMinHeight
                    visible: !card.inGroup

                    HoverHandler { id: groupHover }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: eventPoint => {
                            const p = eventPoint.position;
                            card.openContextMenu(groupHeaderContainer, p.x, p.y, true);
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 2
                        spacing: 8

                        Kirigami.Icon {
                            id: appLogoIcon
                            objectName: "wmNotificationAppIcon"
                            Layout.preferredWidth: ClockMetrics.appLogoIconSize
                            Layout.preferredHeight: ClockMetrics.appLogoIconSize
                            readonly property string requestedSource: !card.inGroup
                                && !history.isSystemDaemon(card.model?.applicationName, card.model?.applicationIconName)
                                ? String(card.model?.applicationIconName || "").trim() : ""
                            readonly property string nativeFallbackSource: history.resolveNativeIcon("configure-symbolic")
                                || history.resolveNativeIcon("notifications-symbolic")
                            property int fallbackStage: 0
                            onRequestedSourceChanged: fallbackStage = 0
                            readonly property int effectiveStage: requestedSource.length > 0
                                ? fallbackStage : Math.max(1, fallbackStage)
                            function checkAdvanceFallback() {
                                if (card.inGroup || String(source).length === 0)
                                    return;
                                if (!valid || status === Kirigami.Icon.Error
                                        || (status === Kirigami.Icon.Ready && paintedWidth <= 0)) {
                                    if (effectiveStage === 0)
                                        fallbackStage = 1;
                                    else if (effectiveStage === 1 && nativeFallbackSource.length > 0)
                                        fallbackStage = 2;
                                }
                            }
                            source: card.inGroup ? ""
                                : (effectiveStage === 0 ? requestedSource
                                    : (effectiveStage === 1 ? "org.kde.systemsettings" : nativeFallbackSource))
                            fallback: ""
                            onValidChanged: Qt.callLater(appLogoIcon.checkAdvanceFallback)
                            onStatusChanged: Qt.callLater(appLogoIcon.checkAdvanceFallback)
                            Component.onCompleted: Qt.callLater(appLogoIcon.checkAdvanceFallback)
                            visible: !card.inGroup && String(source).length > 0 && valid
                            roundToIconSize: false
                            isMask: effectiveStage >= 2
                            color: history.themePalette.text
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: card.inGroup ? "" : card.senderDisplayName
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: history.themePalette.text
                            font.pixelSize: 12
                        }

                        QuietIconButton {
                            id: groupMoreBtn
                            objectName: "wmNotificationGroupMore"
                            implicitWidth: 24
                            implicitHeight: 22
                            glyph: "more"
                            glyphSize: 13
                            tooltipText: i18n("More options")
                            opacity: (groupHover.hovered || activeFocus || groupCloseBtn.activeFocus || (card.menuOpenForThis && history.contextMenuOnHeader)) ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration > 0 ? 100 : 0 } }
                            onClicked: card.openContextMenu(groupMoreBtn, 0, groupMoreBtn.height + 4, true)
                        }

                        QuietIconButton {
                            id: groupCloseBtn
                            objectName: "wmNotificationGroupClose"
                            implicitWidth: 24
                            implicitHeight: 22
                            glyph: "close"
                            glyphSize: 10
                            tooltipText: i18n("Clear all notifications from %1", card.senderDisplayName)
                            visible: !!card.model?.closable
                            opacity: (groupHover.hovered || activeFocus || groupMoreBtn.activeFocus || (card.menuOpenForThis && history.contextMenuOnHeader)) ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration > 0 ? 100 : 0 } }
                            onClicked: card.dismissCurrent()
                        }
                    }
                }

                // 26H2 Notification Card Surface
                Rectangle {
                    id: cardSurface
                    objectName: "wmNotificationCard"
                    Layout.fillWidth: true
                    visible: !card.isGroup
                    implicitHeight: messageContent.implicitHeight + 24
                    radius: ControlMetrics.cardSurfaceRadius
                    color: history.themePalette.isDark ? Qt.rgba(1, 1, 1, cardHover.hovered ? 0.065 : 0.048)
                                          : Qt.rgba(1, 1, 1, cardHover.hovered ? 0.85 : 0.72)
                    border.width: ClockMetrics.flyoutCardBorderWidth
                    border.color: history.themePalette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)

                    HoverHandler { id: cardHover }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: eventPoint => {
                            const p = eventPoint.position;
                            card.openContextMenu(cardSurface, p.x, p.y, false);
                        }
                    }

                    ColumnLayout {
                        id: messageContent
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 12
                        spacing: 6

                        // Top Row: Timestamp + optional chevron on left; hover-only [...] and [×] on right
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.minimumHeight: 20
                            spacing: 4

                            PlasmaComponents.Label {
                                text: {
                                    const updated = card.model?.updated;
                                    const created = card.model?.created;
                                    const timestamp = updated && !isNaN(updated.getTime()) ? updated : created;
                                    if (!timestamp || isNaN(timestamp.getTime())) return "";
                                    const sameDay = timestamp.toDateString() === history.todayKey;
                                    return (sameDay ? "" : history.timeLocale.toString(timestamp, DateFormat.shortDateFullYear(history.timeLocale.dateFormat(Locale.ShortFormat))) + " ")
                                        + DateFormat.formatClockTime(history.timeLocale, timestamp, history.timeFormat);
                                }
                                color: history.themePalette.textSecondary
                                font.pixelSize: 11
                            }

                            QuietIconButton {
                                id: expandBodyBtn
                                objectName: "wmNotificationExpandButton"
                                implicitWidth: 20
                                implicitHeight: 20
                                glyph: card.bodyExpanded ? "chevron-up" : "chevron-down"
                                glyphSize: 10
                                visible: card.bodyExpandable
                                tooltipText: card.bodyExpanded ? i18n("Collapse notification") : i18n("Expand notification")
                                onClicked: card.bodyExpanded = !card.bodyExpanded
                            }

                            Item { Layout.fillWidth: true }

                            QuietIconButton {
                                id: moreOptionsBtn
                                objectName: !card.isGroup ? "wmNotificationMoreButton" : ""
                                implicitWidth: 24
                                implicitHeight: 22
                                glyph: "more"
                                glyphSize: 13
                                tooltipText: i18n("More options")
                                opacity: (cardHover.hovered || (card.menuOpenForThis && !history.contextMenuOnHeader) || activeFocus || cardCloseBtn.activeFocus) ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration > 0 ? 100 : 0 } }
                                onClicked: card.openContextMenu(moreOptionsBtn, 0, moreOptionsBtn.height + 4, false)
                            }

                            QuietIconButton {
                                id: cardCloseBtn
                                objectName: !card.isGroup ? "wmNotificationDismissButton" : ""
                                implicitWidth: 24
                                implicitHeight: 22
                                glyph: "close"
                                glyphSize: 10
                                visible: !!card.model?.closable
                                tooltipText: i18n("Dismiss notification")
                                opacity: (cardHover.hovered || (card.menuOpenForThis && !history.contextMenuOnHeader) || activeFocus || moreOptionsBtn.activeFocus) ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration > 0 ? 100 : 0 } }
                                onClicked: card.dismissCurrent()
                            }
                        }

                        // Main Content Row: Optional 48x48 leading image + [Summary + Body]
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            TapHandler {
                                enabled: !!card.model?.hasDefaultAction && !card.isGroup && !card.isJob
                                acceptedButtons: Qt.LeftButton
                                onTapped: card.invoke("default")
                            }

                            Kirigami.Icon {
                                id: leadingNotificationIcon
                                readonly property bool tryingImage: card.hasImageCandidate && !card.leadingImageFailed
                                readonly property bool hasCandidate: !card.isGroup
                                    && (tryingImage || card.distinctIconName.length > 0)
                                function checkLeadingVisual() {
                                    if (!tryingImage)
                                        return;
                                    if (!valid || status === Kirigami.Icon.Error
                                            || (status === Kirigami.Icon.Ready && paintedWidth <= 0)) {
                                        card.leadingImageFailed = true;
                                    }
                                }
                                Layout.preferredWidth: 48
                                Layout.preferredHeight: 48
                                Layout.alignment: Qt.AlignTop
                                source: tryingImage ? card.model?.image
                                    : (!card.isGroup ? card.distinctIconName : "")
                                fallback: ""
                                roundToIconSize: false
                                onValidChanged: Qt.callLater(leadingNotificationIcon.checkLeadingVisual)
                                onStatusChanged: Qt.callLater(leadingNotificationIcon.checkLeadingVisual)
                                Component.onCompleted: Qt.callLater(leadingNotificationIcon.checkLeadingVisual)
                                visible: hasCandidate && valid && (status !== Kirigami.Icon.Ready || paintedWidth > 0)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                PlasmaComponents.Label {
                                    id: summaryLabel
                                    Layout.fillWidth: true
                                    text: card.model?.summary || ""
                                    textFormat: Text.PlainText
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 13
                                    color: history.themePalette.text
                                    wrapMode: Text.Wrap
                                    maximumLineCount: card.bodyExpanded ? 6 : 2
                                    elide: Text.ElideRight
                                    visible: !card.isGroup && text.length > 0
                                }

                                PlasmaComponents.Label {
                                    id: bodyLabel
                                    Layout.fillWidth: true
                                    text: card.model?.body || ""
                                    textFormat: Text.StyledText
                                    onLinkActivated: link => Qt.openUrlExternally(link)
                                    color: history.themePalette.textSecondary
                                    font.pixelSize: 13
                                    wrapMode: Text.Wrap
                                    maximumLineCount: card.bodyExpanded ? 12 : 2
                                    elide: Text.ElideRight
                                    visible: !card.isGroup && text.length > 0
                                }
                            }
                        }

                        // 26H2 "+N notifications" / "Show less" pill inside the card bottom-left
                        Rectangle {
                            id: groupCountPill
                            objectName: (card.showExpandGroupPill || card.showCollapseGroupPill) ? "wmNotificationGroupCountPill" : ""
                            visible: card.showExpandGroupPill || card.showCollapseGroupPill
                            Layout.topMargin: 4
                            Layout.preferredWidth: Math.ceil(pillLabel.implicitWidth + 20)
                            Layout.preferredHeight: 24
                            radius: ControlMetrics.controlCornerRadius
                            color: pillTap.pressed ? history.themePalette.pressed
                                : (pillHover.hovered || activeFocus ? history.themePalette.hover
                                    : (history.themePalette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)))
                            border.width: 1
                            border.color: history.themePalette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                            activeFocusOnTab: visible
                            Accessible.role: Accessible.Button
                            Accessible.name: pillLabel.text
                            Accessible.onPressAction: if (card.groupRow >= 0) history.toggleGroupExpanded(card.groupRow)
                            Keys.onReturnPressed: if (card.groupRow >= 0) history.toggleGroupExpanded(card.groupRow)
                            Keys.onEnterPressed: if (card.groupRow >= 0) history.toggleGroupExpanded(card.groupRow)
                            Keys.onSpacePressed: if (card.groupRow >= 0) history.toggleGroupExpanded(card.groupRow)

                            HoverHandler { id: pillHover }
                            TapHandler {
                                id: pillTap
                                acceptedButtons: Qt.LeftButton
                                onTapped: if (card.groupRow >= 0) history.toggleGroupExpanded(card.groupRow)
                            }

                            PlasmaComponents.Label {
                                id: pillLabel
                                anchors.centerIn: parent
                                text: card.showExpandGroupPill
                                    ? i18np("+%1 notification", "+%1 notifications", card.hiddenGroupCount)
                                    : i18n("Show less")
                                textFormat: Text.PlainText
                                font.pixelSize: 12
                                color: history.themePalette.text
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: card.runningJob && !card.isGroup
                            QQC2.ProgressBar {
                                id: transferProgress
                                Layout.fillWidth: true
                                Layout.preferredHeight: 4
                                padding: 0
                                from: 0
                                to: 100
                                value: Math.max(0, Math.min(100, Number(card.model?.percentage) || 0))
                                Accessible.name: i18n("Transfer progress")
                                background: Rectangle {
                                    radius: 2
                                    color: history.themePalette.progressTrack
                                }
                                contentItem: Item {
                                    Rectangle {
                                        anchors.left: transferProgress.mirrored ? undefined : parent.left
                                        anchors.right: transferProgress.mirrored ? parent.right : undefined
                                        width: parent.width * transferProgress.position
                                        height: parent.height
                                        radius: 2
                                        color: history.themePalette.accent
                                    }
                                }
                            }
                            PlasmaComponents.Label {
                                text: Math.round(Number(card.model?.percentage) || 0) + "%"
                                color: history.themePalette.textSecondary
                                font.pixelSize: 12
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: card.runningJob && !card.isGroup
                            FlyoutButton {
                                visible: !!card.model?.suspendable
                                text: Number(card.model?.jobState ?? -1) === Number(NotificationManager.Notifications.JobStateSuspended)
                                    ? i18n("Resume") : i18n("Pause")
                                onClicked: {
                                    const idx = history.notificationModel.index(card.sourceRow, 0);
                                    if (Number(card.model?.jobState ?? -1) === Number(NotificationManager.Notifications.JobStateSuspended))
                                        history.notificationModel.resumeJob(idx);
                                    else
                                        history.notificationModel.suspendJob(idx);
                                }
                            }
                            FlyoutButton {
                                visible: !!card.model?.killable
                                text: i18n("Cancel")
                                onClicked: history.notificationModel.killJob(history.notificationModel.index(card.sourceRow, 0))
                            }
                            Item { Layout.fillWidth: true }
                        }

                        Flow {
                            id: actions
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            readonly property bool showDefault: !!card.model?.hasDefaultAction
                                && !(card.model?.actionLabels || []).includes(defaultAction.actionLabel)
                            readonly property int actionCount: (showDefault ? 1 : 0) + (card.model?.actionNames || []).length
                            visible: !card.isGroup && !card.isJob && actionCount > 0

                            FlyoutButton {
                                id: defaultAction
                                readonly property string actionLabel: card.model?.defaultActionLabel || i18n("Open")
                                text: actionLabel
                                visible: actions.showDefault
                                width: actions.actionCount === 1 ? actions.width : Math.min(implicitWidth, actions.width)
                                onClicked: card.invoke("default")
                            }

                            Repeater {
                                model: card.model?.actionNames || []
                                delegate: FlyoutButton {
                                    required property int index
                                    required property string modelData
                                    text: (card.model?.actionLabels || [])[index] || modelData
                                    width: actions.actionCount === 1 ? actions.width : Math.min(implicitWidth, actions.width)
                                    onClicked: card.invoke(modelData)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: card.canReply
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents.TextField {
                                id: replyInput
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.minimumHeight: ControlMetrics.menuItemMinimumHeight
                                placeholderText: card.model?.replyPlaceholderText || i18n("Reply")
                                Accessible.name: card.model?.replyActionLabel || i18n("Reply to notification")
                                onAccepted: card.submitReply()
                            }

                            FlyoutButton {
                                text: card.model?.replySubmitButtonText || i18n("Send")
                                nativeIconName: "document-send-symbolic"
                                enabled: replyInput.text.trim().length > 0
                                onClicked: card.submitReply()
                            }
                        }
                    }
                }
            }
        }
    }
}
