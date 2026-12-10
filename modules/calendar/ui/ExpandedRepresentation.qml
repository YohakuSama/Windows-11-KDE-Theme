/*
    SPDX-FileCopyrightText: 2026 Jeysef
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "code/popupGeometry.js" as PopupGeometry
import QtQuick.Window
import QtQuick.Controls as QQC2

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "code/dateformat.js" as DateFormat
import "code/lunarCalendar.js" as LunarCalendar
import "code/clockMetrics.js" as ClockMetrics
import "code/controlMetrics.js" as ControlMetrics

FocusScope {
    id: expandedRoot
    required property var clockApplet
    property bool calendarExpanded: true
    property bool popupGeometryPending: false
    property real popupWindowY: 0
    property real popupWindowHeight: 0

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    readonly property var clockTimeLocale: Plasmoid.configuration.use24hFormat === 1
        ? Qt.locale("en_US") : Qt.locale()
    // Display language and regional calendar policy are independent.
    readonly property var regionalLocale: Qt.locale()
    readonly property var calendarLocale: Qt.locale(DateFormat.calendarLocaleName(
        i18nc("@info calendar display locale (translate to a Qt locale name)", "system"),
        regionalLocale.name))

    readonly property bool showLunarHeader: LunarCalendar.isChineseLunarActive(
        Plasmoid.configuration.alternateCalendar, regionalLocale.name)
    readonly property string lunarDateSubtitle: showLunarHeader
        ? LunarCalendar.headerSubtitle(calendarView.today, calendarLocale.name)
        : ""

    Win11Palette { id: wmColors }

    property var splitBlurProvider: null
    property bool allowSplitAcrylic: false
    property bool splitAcrylic: false
    property alias wmPopupAcrylicActive: expandedRoot.splitAcrylic

    function applySplitBlur(preOpen = false) {
        if (!expandedRoot.splitBlurProvider) {
            expandedRoot.splitAcrylic = false;
            return;
        }
        expandedRoot.splitAcrylic = expandedRoot.splitBlurProvider.setSplitPopupBlur(
            expandedRoot, notificationPanel, calendarPanel, notificationPanel.radius,
            expandedRoot.allowSplitAcrylic && (expandedRoot.clockApplet.flyoutOpen || preOpen));
    }

    function scheduleSplitBlur(force = false) {
        void force;
        if (clockApplet && clockApplet.flyoutOpen && splitBlurProvider) {
            applySplitBlur();
        } else if (!allowSplitAcrylic) {
            splitAcrylic = false;
            if (splitBlurProvider) {
                splitBlurProvider.setSplitPopupBlur(
                    expandedRoot, notificationPanel, calendarPanel, notificationPanel.radius, false);
            }
        }
    }

    // The native popup backend already tracks card and content geometry.
    // Re-register only if the first registration could not produce a mask.
    function retrySplitBlurGeometry() {
        if (clockApplet && clockApplet.flyoutOpen && allowSplitAcrylic
                && splitBlurProvider && !splitAcrylic)
            applySplitBlur();
    }

    function scheduleSplitBlurGeometry() {
        if (clockApplet && clockApplet.flyoutOpen && allowSplitAcrylic
                && splitBlurProvider && !splitAcrylic)
            Qt.callLater(expandedRoot.retrySplitBlurGeometry);
    }

    onWidthChanged: scheduleSplitBlurGeometry()
    onHeightChanged: scheduleSplitBlurGeometry()
    onSplitBlurProviderChanged: {
        if (!splitBlurProvider && splitAcrylic && clockApplet && clockApplet.flyoutOpen)
            clockApplet.closeFlyout();
        scheduleSplitBlur();
    }
    onAllowSplitAcrylicChanged: {
        if (!allowSplitAcrylic) {
            splitAcrylic = false;
            if (clockApplet && clockApplet.flyoutOpen && splitBlurProvider) {
                splitBlurProvider.setSplitPopupBlur(expandedRoot,
                    notificationPanel, calendarPanel, notificationPanel.radius, false);
            }
            return;
        }
        scheduleSplitBlur();
    }
    Connections {
        target: expandedRoot.splitBlurProvider
        ignoreUnknownSignals: true
        function onPopupBlurPreferencesChanged() {
            expandedRoot.splitAcrylic = false;
            expandedRoot.scheduleSplitBlur();
        }
    }
    Connections {
        target: expandedRoot.clockApplet
        function onFlyoutOpenChanged() {
            if (expandedRoot.clockApplet.flyoutOpen || !expandedRoot.allowSplitAcrylic)
                expandedRoot.scheduleSplitBlur();
            if (expandedRoot.clockApplet.flyoutOpen) {
                Qt.callLater(() => {
                    if (expandedRoot.clockApplet.flyoutOpen) {
                        expandedRoot.previousCalendarPanelY = calendarPanel.y;
                        expandedRoot.previousPopupWindowY = expandedRoot.popupWindowY;
                        expandedRoot.previousPopupWindowHeight = expandedRoot.popupWindowHeight;
                    }
                });
            } else {
                expandedRoot.previousCalendarPanelY = -1;
                expandedRoot.previousPopupWindowY = -1;
                expandedRoot.previousPopupWindowHeight = -1;
                expandedRoot.focusChangePending = false;
                focusSettleTimer.stop();
                calendarView.clearPointerShiftGuard();
            }
        }
    }

    // Windows 11 26H2 ActionCenter & Calendar split-flyout work-area layout:
    // - 12 DIP gap above taskbar + 12 DIP top screen margin = 24 DIP vertical inset
    // - 12 DIP gap between Notification Center card and Calendar card
    // - Calendar reserves its collapsed or expanded height; Notification Center
    //   sizes tightly to its actual content up to the remaining screen work-area
    //   height, scrolling ONLY once total height reaches the screen work area.
    readonly property int margin: 0
    readonly property int sectionGap: 12
    readonly property int sectionInset: 12
    readonly property int calendarHeaderHeight: lunarDateSubtitle.length > 0 ? 50 : 44
    readonly property int focusFooterHeight: 44
    readonly property int bodyInset: 10
    readonly property var focusSession: clockApplet.focusSession
    property bool focusChangePending: false
    property rect lastFocusTriggerGlobalRect: Qt.rect(-10000, -10000, 0, 0)
    property real previousCalendarPanelY: -1
    property real previousPopupWindowY: -1
    property real previousPopupWindowHeight: -1
    Timer {
        id: focusSettleTimer
        interval: 450
        repeat: false
        onTriggered: expandedRoot.focusChangePending = false
    }
    function captureFocusFooterGlobalRect() {
        if (!focusRow.Window.window || focusRow.width <= 0 || focusRow.height <= 0)
            return lastFocusTriggerGlobalRect;
        const tl = focusRow.mapToGlobal(0, 0);
        const pad = 16;
        const cur = Qt.rect(tl.x - pad, tl.y - pad, focusRow.width + 2 * pad, focusRow.height + 2 * pad);
        if (lastFocusTriggerGlobalRect.width > 0 && lastFocusTriggerGlobalRect.height > 0 && focusChangePending) {
            const left = Math.min(cur.x, lastFocusTriggerGlobalRect.x);
            const top = Math.min(cur.y, lastFocusTriggerGlobalRect.y);
            const right = Math.max(cur.x + cur.width, lastFocusTriggerGlobalRect.x + lastFocusTriggerGlobalRect.width);
            const bottom = Math.max(cur.y + cur.height, lastFocusTriggerGlobalRect.y + lastFocusTriggerGlobalRect.height);
            return Qt.rect(left, top, right - left, bottom - top);
        }
        return cur;
    }
    function notePopupGeometryShift() {
        if (!clockApplet.flyoutOpen)
            return;
        lastFocusTriggerGlobalRect = captureFocusFooterGlobalRect();
        focusChangePending = true;
        focusSettleTimer.restart();
        calendarView.armPointerShiftGuard(lastFocusTriggerGlobalRect);
    }
    onPopupWindowYChanged: {
        if (clockApplet.flyoutOpen && previousPopupWindowY >= 0
                && Math.abs(popupWindowY - previousPopupWindowY) >= 1) {
            notePopupGeometryShift();
        }
        if (clockApplet.flyoutOpen)
            previousPopupWindowY = popupWindowY;
    }
    onPopupWindowHeightChanged: {
        if (clockApplet.flyoutOpen && previousPopupWindowHeight > 0
                && Math.abs(popupWindowHeight - previousPopupWindowHeight) >= 1) {
            notePopupGeometryShift();
        }
        if (clockApplet.flyoutOpen)
            previousPopupWindowHeight = popupWindowHeight;
    }
    function applyFocusChange(session, stop) {
        try {
            if (session && session === focusSession && session.running === stop) {
                if (stop)
                    session.stop();
                else
                    session.start();
            }
        } finally {
            focusSettleTimer.restart();
        }
    }
    function toggleFocusSession() {
        if (focusChangePending || !focusSession)
            return;
        lastFocusTriggerGlobalRect = Qt.rect(-10000, -10000, 0, 0);
        lastFocusTriggerGlobalRect = captureFocusFooterGlobalRect();
        focusChangePending = true;
        focusSettleTimer.restart();
        calendarView.resetWheelInput();
        calendarView.armPointerShiftGuard(lastFocusTriggerGlobalRect);
        // The popup may resize when DND changes. Do not do that inside the
        // button release event; leave the countdown with its existing owner.
        Qt.callLater(applyFocusChange, focusSession, focusSession.running);
    }
    readonly property var panelScreen: clockApplet.popupScreenGeometry
    readonly property real rawScreenWidth: Number(panelScreen?.width || 0)
    readonly property real rawScreenHeight: Number(panelScreen?.height || 0)
    readonly property real effectiveScreenWidth: rawScreenWidth > 0 ? rawScreenWidth : (Screen.width > 0 ? Screen.width : 1280)
    readonly property real effectiveScreenHeight: rawScreenHeight > 0 ? rawScreenHeight : (Screen.height > 0 ? Screen.height : 960)
    readonly property bool verticalPanel: clockApplet.popupVerticalPanel === true
    readonly property real panelExtent: Math.max(0, Number(clockApplet.popupPanelExtent) || 48)
    readonly property int availableScreenHeight: PopupGeometry.availableExtent(effectiveScreenHeight,
        verticalPanel ? 0 : panelExtent, 32, 900)
    readonly property int configuredWidth: Math.max(240, Number(Plasmoid.configuration.expandedWidth) || ClockMetrics.flyoutDefaultWidth)
    readonly property int popupWidth: Math.min(configuredWidth, PopupGeometry.availableExtent(effectiveScreenWidth,
        verticalPanel ? panelExtent : 0, 24, configuredWidth))
    readonly property int notificationMinimum: history.minimumSectionHeight + 2 * sectionInset
    readonly property var configuredTimeZones: clockApplet.selectedTimeZonesDeduplicatingExplicitLocalTimeZone()
    readonly property bool showExtraTimeZones: Array.isArray(configuredTimeZones) && configuredTimeZones.length > 1
    readonly property int extraTimeZonesHeight: showExtraTimeZones
        ? Math.min(116, Math.ceil(timeZoneSection.implicitHeight) + 2 * bodyInset + 1)
        : 0
    readonly property int collapsedCalendarHeight: calendarHeaderHeight + extraTimeZonesHeight + focusFooterHeight + 1
    readonly property real expandedBodyBudget: Math.max(0, availableScreenHeight
        - 2 * margin - sectionGap - notificationMinimum - collapsedCalendarHeight - 1 - 2 * bodyInset)
    readonly property bool calendarCanExpand: expandedBodyBudget >= calendarView.chromeHeight + 6 * 24
    readonly property bool calendarBodyShown: calendarExpanded && calendarCanExpand
    readonly property int calendarFixedHeight: collapsedCalendarHeight
        + (calendarBodyShown ? 1 + 2 * bodyInset : 0)
    readonly property int targetDayRowHeight: showLunarHeader ? 38 : 36
    readonly property int calendarPanelHeight: Math.max(calendarFixedHeight, Math.min(
        Math.max(calendarFixedHeight, availableScreenHeight - sectionGap - notificationMinimum),
        Math.ceil(calendarFixedHeight + (calendarBodyShown ? calendarView.naturalHeight : 0))))
    readonly property int maxNotificationPanelHeight: Math.max(1,
        availableScreenHeight - sectionGap - calendarPanelHeight - 2 * margin)
    readonly property int notificationPanelHeight: Math.min(maxNotificationPanelHeight, Math.max(
        notificationMinimum,
        history.preferredSectionHeight + 2 * sectionInset))
    readonly property int popupHeight: Math.min(availableScreenHeight,
        notificationPanelHeight + sectionGap + calendarPanelHeight + 2 * margin)

    implicitWidth: popupWidth
    implicitHeight: popupHeight
    Layout.minimumWidth: popupWidth
    Layout.preferredWidth: popupWidth
    Layout.maximumWidth: popupWidth
    Layout.minimumHeight: popupHeight
    Layout.preferredHeight: popupHeight
    Layout.maximumHeight: popupHeight
    clip: true
    focus: true
    Keys.onEscapePressed: event => {
        if (history.actionMenuOpen) {
            history.closeActionMenu();
        } else {
            clockApplet.closeFlyout();
        }
        event.accepted = true;
    }

    Connections {
        target: expandedRoot.clockApplet
        ignoreUnknownSignals: true
        function onFlyoutOpenChanged() {
            if (!expandedRoot.clockApplet.flyoutOpen)
                history.closeActionMenu();
        }
    }

    readonly property real calendarBodyBudget: expandedBodyBudget

    Item {
        id: mainColumn
        objectName: "wmClockContent"
        anchors.fill: parent
        anchors.margins: expandedRoot.margin

        Rectangle {
            id: notificationPanel
            objectName: "wmNotificationPanel"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: expandedRoot.notificationPanelHeight
            clip: true
            radius: ClockMetrics.flyoutCardRadius
            color: expandedRoot.splitAcrylic ? wmColors.acrylicPanel : wmColors.detachedPanel
            onXChanged: expandedRoot.scheduleSplitBlurGeometry()
            onYChanged: expandedRoot.scheduleSplitBlurGeometry()
            onWidthChanged: expandedRoot.scheduleSplitBlurGeometry()
            onHeightChanged: expandedRoot.scheduleSplitBlurGeometry()
            onRadiusChanged: expandedRoot.scheduleSplitBlur()
            border.width: ClockMetrics.flyoutCardBorderWidth
            border.color: wmColors.surfaceBorder

            NotificationHistory {
                id: history
                anchors.fill: parent
                anchors.margins: expandedRoot.sectionInset
                currentTime: expandedRoot.clockApplet.currentTime
                notificationsAvailable: expandedRoot.clockApplet.notificationsAvailable
                effectiveDnd: expandedRoot.clockApplet.notificationsInhibited
                manualDnd: expandedRoot.clockApplet.manualDndActive
                notificationModel: expandedRoot.clockApplet.notificationModel
                settings: expandedRoot.clockApplet.notificationSettings
                timeLocale: expandedRoot.clockTimeLocale
                timeFormat: expandedRoot.clockApplet.timeFormat || "h:mm AP"
                onCloseHostRequested: expandedRoot.clockApplet.closeFlyout()
                onOpenExternalWindowRequested: {
                    if (typeof expandedRoot.clockApplet.closeFlyoutForExternalWindow === "function")
                        expandedRoot.clockApplet.closeFlyoutForExternalWindow();
                    else
                        expandedRoot.clockApplet.closeFlyout();
                }
            }
        }

        Rectangle {
            id: calendarPanel
            objectName: "wmCalendarPanel"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: expandedRoot.calendarPanelHeight
            radius: ClockMetrics.flyoutCardRadius
            color: expandedRoot.splitAcrylic ? wmColors.acrylicPanel : wmColors.detachedPanel
            onXChanged: expandedRoot.scheduleSplitBlurGeometry()
            onYChanged: {
                expandedRoot.scheduleSplitBlurGeometry();
                if (expandedRoot.clockApplet.flyoutOpen
                        && expandedRoot.previousCalendarPanelY >= 0
                        && Math.abs(y - expandedRoot.previousCalendarPanelY) >= 1) {
                    expandedRoot.notePopupGeometryShift();
                }
                expandedRoot.previousCalendarPanelY = y;
            }
            onWidthChanged: expandedRoot.scheduleSplitBlurGeometry()
            onHeightChanged: expandedRoot.scheduleSplitBlurGeometry()
            onRadiusChanged: expandedRoot.scheduleSplitBlur()
            border.width: ClockMetrics.flyoutCardBorderWidth
            border.color: wmColors.surfaceBorder

            Rectangle {
                visible: expandedRoot.calendarBodyShown
                anchors.fill: parent
                anchors.margins: 1
                anchors.topMargin: expandedRoot.calendarHeaderHeight
                anchors.bottomMargin: expandedRoot.focusFooterHeight
                radius: 0
                color: wmColors.calendarBodyTint
            }

            Item {
                id: calendarContent
                anchors.fill: parent

                RowLayout {
                    id: dateRow
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: expandedRoot.sectionInset
                    anchors.rightMargin: expandedRoot.sectionInset
                    height: expandedRoot.calendarHeaderHeight
                    spacing: 8

                    Item {
                        id: dateHeaderHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property bool canJumpToToday: calendarView.displayedYear !== calendarView.today.getFullYear()
                            || calendarView.displayedMonth !== calendarView.today.getMonth()
                            || calendarView.zoom !== CalendarView.Zoom.Month
                            || calendarView.selectedDate.getFullYear() !== calendarView.today.getFullYear()
                            || calendarView.selectedDate.getMonth() !== calendarView.today.getMonth()
                            || calendarView.selectedDate.getDate() !== calendarView.today.getDate()

                        function jumpToToday() {
                            if (!canJumpToToday)
                                return;
                            if (!expandedRoot.calendarExpanded && expandedRoot.calendarCanExpand)
                                expandedRoot.calendarExpanded = true;
                            calendarView.resetToToday();
                        }

                        activeFocusOnTab: canJumpToToday
                        Accessible.role: canJumpToToday ? Accessible.Button : Accessible.StaticText
                        Accessible.name: dateHeader.text + (lunarHeaderLabel.visible ? ", " + lunarHeaderLabel.text : "")
                        Accessible.onPressAction: jumpToToday()
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) jumpToToday(); }
                        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) jumpToToday(); }
                        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) jumpToToday(); }

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 4
                            anchors.bottomMargin: 4
                            anchors.leftMargin: -4
                            anchors.rightMargin: 4
                            radius: ControlMetrics.controlCornerRadius
                            color: !dateHeaderHost.canJumpToToday ? "transparent"
                                : (dateHeaderMouse.containsPress ? wmColors.pressed
                                    : (dateHeaderMouse.containsMouse || dateHeaderHost.activeFocus
                                        ? wmColors.hover : "transparent"))
                            Behavior on color {
                                enabled: Kirigami.Units.shortDuration > 0
                                ColorAnimation { duration: ControlMetrics.microInteractionDuration }
                            }
                        }

                        ColumnLayout {
                            id: dateHeaderColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            PlasmaComponents.Label {
                                id: dateHeader
                                objectName: "wmCalendarDateHeading"
                                Layout.fillWidth: true
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: DateFormat.calendarLongDate(expandedRoot.calendarLocale,
                                    calendarView.today, Locale.LongFormat)
                                color: wmColors.text
                                font.pixelSize: 14
                            }

                            PlasmaComponents.Label {
                                id: lunarHeaderLabel
                                objectName: "wmCalendarLunarHeading"
                                visible: expandedRoot.lunarDateSubtitle.length > 0
                                Layout.fillWidth: true
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: expandedRoot.lunarDateSubtitle
                                color: wmColors.textSecondary
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: dateHeaderMouse
                            objectName: "wmCalendarJumpToTodayArea"
                            anchors.fill: parent
                            enabled: dateHeaderHost.canJumpToToday
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: dateHeaderHost.jumpToToday()
                        }
                    }

                    FlyoutButton {
                        Layout.preferredWidth: textFallback ? Math.min(88, implicitWidth) : ClockMetrics.compactActionButtonExtent
                        Layout.minimumWidth: Layout.preferredWidth
                        Layout.maximumWidth: Layout.preferredWidth
                        Layout.preferredHeight: ClockMetrics.compactActionButtonExtent
                        Layout.minimumHeight: Layout.preferredHeight
                        Layout.maximumHeight: Layout.preferredHeight
                        missingIconText: expandedRoot.calendarBodyShown ? i18n("Hide") : i18n("Show")
                        enabled: expandedRoot.calendarCanExpand
                        text: expandedRoot.calendarBodyShown ? i18n("Collapse calendar") : i18n("Expand calendar")
                        nativeIconName: expandedRoot.calendarBodyShown ? "go-down-symbolic" : "go-up-symbolic"
                        display: PlasmaComponents.AbstractButton.IconOnly
                        onClicked: expandedRoot.calendarExpanded = !expandedRoot.calendarExpanded
                        PlasmaComponents.ToolTip { text: parent.text }
                    }
                }

                Rectangle {
                    id: headerDivider
                    anchors.top: dateRow.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    visible: expandedRoot.calendarBodyShown
                    color: wmColors.panelBorder
                }

                // Keep the calendar's width independent of visibility so its
                // natural height does not change while the body is collapsed.
                Item {
                    id: calendarBody
                    anchors.top: headerDivider.bottom
                    anchors.topMargin: expandedRoot.bodyInset
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: expandedRoot.sectionInset
                    anchors.rightMargin: expandedRoot.sectionInset
                    height: calendarView.naturalHeight
                    visible: expandedRoot.calendarBodyShown
                    property real revealOffsetY: 0
                    transform: Translate { y: calendarBody.revealOffsetY }

                    ParallelAnimation {
                        id: calendarBodyRevealAnim
                        NumberAnimation {
                            target: calendarBody
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: 167
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                        }
                        NumberAnimation {
                            target: calendarBody
                            property: "revealOffsetY"
                            from: 14
                            to: 0
                            duration: 167
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                        }
                    }

                    onVisibleChanged: {
                        if (visible && expandedRoot.clockApplet.flyoutOpen && Kirigami.Units.shortDuration > 0) {
                            calendarBodyRevealAnim.restart();
                        } else {
                            calendarBodyRevealAnim.stop();
                            opacity = 1.0;
                            revealOffsetY = 0;
                        }
                    }

                    CalendarView {
                        id: calendarView
                        objectName: "wmCalendarSection"
                        anchors.fill: parent
                        calendarLocale: expandedRoot.calendarLocale
                        regionalLocale: expandedRoot.regionalLocale
                        applet: expandedRoot.clockApplet
                        focus: false
                        inputBlocked: expandedRoot.focusChangePending || expandedRoot.popupGeometryPending
                        dayHeightLimit: Math.max(24, Math.min(expandedRoot.targetDayRowHeight, Math.floor(
                            (expandedRoot.calendarBodyBudget - chromeHeight) / 6)))
                    }
                }

                Rectangle {
                    visible: expandedRoot.showExtraTimeZones
                    anchors.bottom: timeZoneHost.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: wmColors.panelBorder
                }

                Item {
                    id: timeZoneHost
                    visible: expandedRoot.showExtraTimeZones
                    anchors.bottom: focusDivider.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: expandedRoot.sectionInset
                    anchors.rightMargin: expandedRoot.sectionInset
                    height: expandedRoot.showExtraTimeZones
                        ? Math.max(0, expandedRoot.extraTimeZonesHeight - 1)
                        : 0
                    clip: true

                    TimeZoneView {
                        id: timeZoneSection
                        anchors.fill: parent
                        anchors.topMargin: expandedRoot.bodyInset
                        anchors.bottomMargin: expandedRoot.bodyInset
                        applet: expandedRoot.clockApplet
                    }
                }

                Rectangle {
                    id: focusDivider
                    anchors.bottom: focusRow.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: wmColors.panelBorder
                }

                // Anchor the footer to the calendar card rather than laying
                // it out again when the calendar body changes visibility.
                RowLayout {
                    id: focusRow
                    objectName: "wmFocusFooter"
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: expandedRoot.sectionInset
                    anchors.rightMargin: expandedRoot.sectionInset
                    height: expandedRoot.focusFooterHeight
                    spacing: 6

                    readonly property bool running: !!expandedRoot.focusSession && expandedRoot.focusSession.running

                    FlyoutButton {
                        objectName: "wmFocusDecrease"
                        visible: !focusRow.running
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        enabled: !!expandedRoot.focusSession && expandedRoot.focusSession.canStart
                            && expandedRoot.focusSession.durationMinutes > 5
                        text: i18n("Decrease focus duration")
                        nativeIconName: "list-remove"
                        missingIconText: "−"
                        display: PlasmaComponents.AbstractButton.IconOnly
                        onClicked: expandedRoot.focusSession.adjust(-5)
                        PlasmaComponents.ToolTip { text: parent.text }
                    }
                    PlasmaComponents.Label {
                        objectName: "wmFocusDuration"
                        visible: !focusRow.running
                        id: focusDurationLabel
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: Math.max(76, implicitWidth)
                        Layout.maximumWidth: Math.max(0, focusRow.width - 52 - 4 * focusRow.spacing - focusButton.Layout.preferredWidth)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: i18n("%1 mins", expandedRoot.focusSession ? expandedRoot.focusSession.durationMinutes : 30)
                        color: wmColors.text
                        font.pixelSize: 13
                        font.features: { "tnum": 1 }
                        HoverHandler { id: focusDurationHover }
                        PlasmaComponents.ToolTip {
                            visible: focusDurationHover.hovered && focusDurationLabel.truncated
                            text: focusDurationLabel.text
                        }
                    }
                    FlyoutButton {
                        objectName: "wmFocusIncrease"
                        visible: !focusRow.running
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        enabled: !!expandedRoot.focusSession && expandedRoot.focusSession.canStart
                            && expandedRoot.focusSession.durationMinutes < 240
                        text: i18n("Increase focus duration")
                        nativeIconName: "list-add"
                        missingIconText: "+"
                        display: PlasmaComponents.AbstractButton.IconOnly
                        onClicked: expandedRoot.focusSession.adjust(5)
                        PlasmaComponents.ToolTip { text: parent.text }
                    }

                    PlasmaComponents.Label {
                        objectName: "wmFocusRunningLabel"
                        visible: focusRow.running
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: i18n("Focusing") + "  " + (expandedRoot.focusSession?.countdown ?? "")
                        color: wmColors.text
                        font.pixelSize: 14
                        font.features: { "tnum": 1 }
                        elide: Text.ElideRight
                        Accessible.description: expandedRoot.focusSession ? expandedRoot.focusSession.countdown : ""
                        HoverHandler { id: focusRemainingHover }
                        PlasmaComponents.ToolTip {
                            visible: focusRemainingHover.hovered && focusRow.running
                            text: expandedRoot.focusSession ? expandedRoot.focusSession.countdown : ""
                        }
                    }

                    Item { Layout.fillWidth: !focusRow.running; visible: !focusRow.running }

                    FlyoutButton {
                        id: focusButton
                        objectName: "wmFocusButton"
                        enabled: !!expandedRoot.focusSession
                            && (focusRow.running || expandedRoot.focusSession.canStart)
                        Layout.alignment: Qt.AlignVCenter
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: Math.min(implicitWidth, Math.max(0, focusRow.width * 0.48))
                        Layout.maximumWidth: Layout.preferredWidth
                        Layout.preferredHeight: 26
                        Layout.minimumHeight: Layout.preferredHeight
                        Layout.maximumHeight: Layout.preferredHeight
                        text: focusRow.running ? i18n("End session") : i18n("Focus")
                        nativeIconName: focusRow.running ? "media-playback-stop" : "media-playback-start"
                        Accessible.description: !enabled ? i18n("Notification service not available") : text
                        PlasmaComponents.ToolTip {
                            visible: focusButton.hovered && focusButton.textTruncated
                            text: focusButton.text
                        }
                        onClicked: expandedRoot.toggleFocusSession()
                    }
                }
            }
        }
    }
}
