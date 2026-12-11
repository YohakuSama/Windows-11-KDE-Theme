/*
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami

import "Calendar.js" as Calendar
import "code/dateformat.js" as DateFormat
import "code/lunarCalendar.js" as LunarCalendar
import "code/clockMetrics.js" as ClockMetrics
import "code/controlMetrics.js" as ControlMetrics

ColumnLayout {
    id: calendarView

    Win11Palette { id: wmColors }
    readonly property alias calendarPalette: wmColors

    // Zoom levels: clicking the header zooms out, picking a tile zooms in.
    enum Zoom { Month, Year, Decade }

    // The applet root (main.qml): the clock and the popup's expanded state.
    required property var applet
    property var calendarLocale: Qt.locale()
    property var regionalLocale: Qt.locale()
    // The applet updates every second while open. The month model needs
    // only the day; a clock tick must not recreate its 42 delegates.
    readonly property int todayKey: applet.currentTime.getFullYear() * 10000
        + (applet.currentTime.getMonth() + 1) * 100 + applet.currentTime.getDate()
    readonly property date today: new Date(Math.floor(todayKey / 10000),
        Math.floor(todayKey / 100) % 100 - 1, todayKey % 100)
    // Use the same row pitch in the month and zoomed-out views.
    property real dayHeightLimit: 36
    readonly property real chromeHeight: Math.ceil(Math.max(ClockMetrics.flyoutButtonExtent, monthNavigation.implicitHeight)
        + weekdayMetrics.height + 2 * spacing + 5 * calendarGrid.spacing)
    readonly property int naturalHeight: Math.ceil(chromeHeight + 6 * zoomHost.dayCellHeight)

    // Year/month currently displayed by the calendar (0-based month).
    // One month index avoids publishing two intermediate months at year boundaries.
    property int displayedMonthIndex: today.getFullYear() * 12 + today.getMonth()
    readonly property int displayedYear: Math.floor(displayedMonthIndex / 12)
    readonly property int displayedMonth: displayedMonthIndex - displayedYear * 12
    property date selectedDate: today
    property bool inputBlocked: false
    property int inputRevision: 0
    property bool pointerShiftGuarded: false
    property point guardedLocalPoint: Qt.point(-10000, -10000)
    property bool guardedLocalPointValid: false
    Timer {
        id: focusFooterGuardTimer
        interval: 360
        repeat: false
        onTriggered: {
            if (!calendarView.inputBlocked)
                calendarView.clearPointerShiftGuard();
        }
    }
    onInputBlockedChanged: {
        if (inputBlocked) {
            ++inputRevision;
            resetWheelInput();
            focusFooterGuardTimer.restart();
        } else if (pointerShiftGuarded && !focusFooterGuardTimer.running) {
            focusFooterGuardTimer.restart();
        }
    }
    function isPointerSelectionBlocked() {
        return inputBlocked || pointerShiftGuarded;
    }
    function armFocusFooterGuard() {
        ++inputRevision;
        resetWheelInput();
        pointerShiftGuarded = true;
        guardedLocalPointValid = false;
        focusFooterGuardTimer.restart();
    }
    function clearPointerShiftGuard() {
        focusFooterGuardTimer.stop();
        pointerShiftGuarded = false;
        guardedLocalPointValid = false;
        guardedLocalPoint = Qt.point(-10000, -10000);
    }
    HoverHandler {
        id: calendarPointerObserver
        onPointChanged: {
            if (!calendarView.pointerShiftGuarded || calendarView.inputBlocked)
                return;
            const pos = point.position;
            if (!calendarView.guardedLocalPointValid) {
                calendarView.guardedLocalPoint = Qt.point(pos.x, pos.y);
                calendarView.guardedLocalPointValid = true;
                return;
            }
            const dx = pos.x - calendarView.guardedLocalPoint.x;
            const dy = pos.y - calendarView.guardedLocalPoint.y;
            if ((dx * dx + dy * dy) >= 36)
                calendarView.clearPointerShiftGuard();
        }
    }
    function showMonth(year, month) {
        displayedMonthIndex = year * 12 + month;
    }
    property int zoom: CalendarView.Zoom.Month

    // A wheel event is not necessarily a physical detent. Wayland can
    // deliver fractional angle events or pixel events for touchpad gestures,
    // and also populates pixelDelta (~15 px) alongside ±120 angleDelta on
    // physical mouse wheels even when event.device.type is Unknown/TouchPad.
    property real wheelAngleRemainder: 0
    property real wheelPixelRemainder: 0
    property int wheelPixelLastSign: 0
    property bool wheelPixelGesture: false
    readonly property int wheelPixelThreshold: 56

    Timer {
        id: wheelIdle
        interval: 160
        repeat: false
        onTriggered: calendarView.resetWheelInput()
    }

    function resetWheelInput() {
        wheelAngleRemainder = 0;
        wheelPixelRemainder = 0;
        wheelPixelLastSign = 0;
        wheelPixelGesture = false;
    }

    function handleWheel(angleX, angleY, pixelX, pixelY, isDiscreteWheel = false) {
        if (isPointerSelectionBlocked()) {
            resetWheelInput();
            return;
        }
        const isDiscreteNotch = isDiscreteWheel
            || (pixelX === 0 && pixelY === 0)
            || (Math.abs(angleY) >= 120 && (Math.abs(angleY) % 120) === 0);
        const hasPixels = !isDiscreteNotch && (pixelX !== 0 || pixelY !== 0);
        const dx = hasPixels ? pixelX : angleX;
        const dy = hasPixels ? pixelY : angleY;
        if (dy === 0 || Math.abs(dx) > Math.abs(dy))
            return;

        if (hasPixels) {
            const sign = dy > 0 ? 1 : -1;
            if (!wheelPixelGesture) {
                resetWheelInput();
                wheelPixelGesture = true;
            } else if (wheelPixelLastSign !== 0 && wheelPixelLastSign !== sign) {
                wheelPixelRemainder = 0;
            }
            wheelPixelLastSign = sign;
            wheelIdle.restart();
            wheelPixelRemainder += dy;
            if (Math.abs(wheelPixelRemainder) >= wheelPixelThreshold) {
                const step = wheelPixelRemainder > 0 ? -1 : 1;
                wheelPixelRemainder %= wheelPixelThreshold;
                page(step);
            }
            return;
        }

        if (wheelPixelGesture)
            resetWheelInput();

        wheelIdle.restart();
        if (wheelAngleRemainder * dy < 0)
            wheelAngleRemainder = 0;
        wheelAngleRemainder += dy;
        if (Math.abs(wheelAngleRemainder) >= 120) {
            const step = wheelAngleRemainder > 0 ? -1 : 1;
            wheelAngleRemainder %= 120;
            page(step);
        }
    }

    onZoomChanged: resetWheelInput()

    readonly property int decadeStart: Math.floor(displayedYear / 10) * 10

    readonly property int firstDayOfWeek: Plasmoid.configuration.firstDayOfWeek > -1
        ? Plasmoid.configuration.firstDayOfWeek
        : regionalLocale.firstDayOfWeek % 7

    // Windows-style default has no week numbers. Honor the existing opt-in.
    readonly property bool showWeekNumbers: Plasmoid.configuration.showWeekNumbers
    readonly property bool showLunarCalendar: LunarCalendar.isChineseLunarActive(
        Plasmoid.configuration.alternateCalendar, regionalLocale.name)

    readonly property PlasmaCalendar.EventPluginsManager eventPluginsManager: PlasmaCalendar.EventPluginsManager {
        enabledPlugins: Plasmoid.configuration.enabledCalendarPlugins
    }

    readonly property PlasmaCalendar.Calendar calendarBackend: PlasmaCalendar.Calendar {
        days: 7
        weeks: 6
        firstDayOfWeek: calendarView.firstDayOfWeek
        today: calendarView.today
        displayedDate: new Date(Math.floor(calendarView.displayedMonthIndex / 12),
            calendarView.displayedMonthIndex % 12, 1)

        Component.onCompleted: {
            calendarBackend.daysModel.setPluginsManager(calendarView.eventPluginsManager);
        }
    }

    // Plugins (holidays, your calendars) deliver events asynchronously; the
    // day model announces each batch. Bindings that read events depend on
    // this counter so they refresh when events arrive.
    property int eventsRevision: 0
    Connections {
        target: calendarView.calendarBackend.daysModel
        // The plugin delivers dates asynchronously and clears the model
        // when changing months. Both additions and removal/reset must
        // invalidate the calendar's event labels in the same coalesced pass.
        function onAgendaUpdated(updatedDate) { agendaRefresh.restart(); }
        function onDataChanged() { agendaRefresh.restart(); }
        function onModelReset() { agendaRefresh.restart(); }
    }
    Timer {
        id: agendaRefresh
        interval: 0
        onTriggered: calendarView.eventsRevision++
    }

    // Reuse the native calendar plugin's regional events, including holidays.
    function eventsForDay(date) {
        calendarView.eventsRevision;
        const model = calendarView.calendarBackend.daysModel;
        return model ? model.eventsForDate(date) : [];
    }

    readonly property var selectedDayEvents: eventsForDay(selectedDate)

    // First date shown in the 6-week grid.
    readonly property date gridStartDate: Calendar.firstGridDate(displayedYear, displayedMonth, firstDayOfWeek)

    spacing: Kirigami.Units.smallSpacing
    focus: true

    property real pageSlideOffsetY: 0

    NumberAnimation {
        id: pageSlideAnim
        target: calendarView
        property: "pageSlideOffsetY"
        from: 36
        to: 0
        duration: 167
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0, 0, 0, 1, 1, 1]
    }

    function triggerPageSlide(direction) {
        if (!calendarView.visible || !calendarView.applet.flyoutOpen
                || Kirigami.Units.shortDuration <= 0 || direction === 0) {
            pageSlideAnim.stop();
            pageSlideOffsetY = 0;
            return;
        }
        pageSlideAnim.stop();
        const travel = Math.max(28, Math.round(zoomHost.dayCellHeight));
        pageSlideAnim.from = direction > 0 ? travel : -travel;
        pageSlideAnim.restart();
    }

    function resetToToday(animateSlide = true) {
        const prevMonthIndex = displayedMonthIndex;
        const targetMonthIndex = today.getFullYear() * 12 + today.getMonth();
        const wasMonthZoom = zoom === CalendarView.Zoom.Month;
        resetWheelInput();
        clearPointerShiftGuard();
        selectDate(today);
        zoom = CalendarView.Zoom.Month;
        if (animateSlide && wasMonthZoom && targetMonthIndex !== prevMonthIndex) {
            triggerPageSlide(targetMonthIndex > prevMonthIndex ? 1 : -1);
        } else if (!animateSlide) {
            pageSlideAnim.stop();
            pageSlideOffsetY = 0;
        }
    }

    function selectDate(date) {
        showMonth(date.getFullYear(), date.getMonth());
        if (selectedDate.getTime() !== date.getTime())
            selectedDate = date;
    }

    function previousMonth() {
        --displayedMonthIndex;
        triggerPageSlide(-1);
    }

    function nextMonth() {
        ++displayedMonthIndex;
        triggerPageSlide(1);
    }

    // The chevrons, Page Up/Down and the wheel page by month, year or
    // decade, depending on the zoom level.
    function page(step) {
        if (inputBlocked)
            return;
        switch (zoom) {
        case CalendarView.Zoom.Month:
            if (step < 0) {
                previousMonth();
            } else {
                nextMonth();
            }
            break;
        case CalendarView.Zoom.Year:
            displayedMonthIndex += 12 * step;
            triggerPageSlide(step);
            break;
        case CalendarView.Zoom.Decade:
            displayedMonthIndex += 120 * step;
            triggerPageSlide(step);
            break;
        }
    }

    function zoomOut() {
        if (!inputBlocked && zoom < CalendarView.Zoom.Decade) {
            pageSlideAnim.stop();
            pageSlideOffsetY = 0;
            zoom++;
        }
    }

    // Like Windows, the flyout always opens on today's month.
    Connections {
        target: calendarView.applet
        function onFlyoutOpenChanged() {
            if (calendarView.applet.flyoutOpen) {
                calendarView.resetToToday(false);
            }
        }
    }

    Keys.onPressed: event => {
        if (inputBlocked) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
            calendarView.page(event.key === Qt.Key_PageUp ? -1 : 1);
            event.accepted = true;
            return;
        }
        // The arrow keys move the selected day, so only the month view uses them.
        if (calendarView.zoom !== CalendarView.Zoom.Month && event.key !== Qt.Key_Home) {
            return;
        }
        // Paging intentionally keeps the selected day's agenda until a new
        // day is picked. Arrow navigation must start in the displayed month,
        // rather than jumping back to the old selection's month.
        const selected = calendarView.selectedDate;
        const d = new Date(calendarView.displayedYear, calendarView.displayedMonth,
            Math.min(selected.getDate(), Calendar.daysInMonth(calendarView.displayedYear, calendarView.displayedMonth)));
        const horizontalStep = calendarView.LayoutMirroring.enabled ? -1 : 1;
        switch (event.key) {
        case Qt.Key_Left:
            d.setDate(d.getDate() - horizontalStep);
            calendarView.selectDate(d);
            event.accepted = true;
            break;
        case Qt.Key_Right:
            d.setDate(d.getDate() + horizontalStep);
            calendarView.selectDate(d);
            event.accepted = true;
            break;
        case Qt.Key_Up:
            d.setDate(d.getDate() - 7);
            calendarView.selectDate(d);
            event.accepted = true;
            break;
        case Qt.Key_Down:
            d.setDate(d.getDate() + 7);
            calendarView.selectDate(d);
            event.accepted = true;
            break;
        case Qt.Key_Home:
            calendarView.resetToToday();
            event.accepted = true;
            break;
        }
    }

    // A zoom level's content: the active level is shown at full size, the
    // others are faded out, smaller (finer levels) or larger (coarser ones).
    component ZoomLevel: Item {
        required property int level
        readonly property bool active: calendarView.zoom === level

        visible: opacity > 0
        enabled: active
        opacity: active ? 1 : 0
        scale: active ? 1 : (calendarView.zoom > level ? 0.92 : 1.08)

        Behavior on opacity {
            enabled: Kirigami.Units.shortDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0, 1, 1, 1]
            }
        }
        Behavior on scale {
            enabled: Kirigami.Units.shortDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0, 1, 1, 1]
            }
        }
    }

    // Month/year navigation header. The title zooms out when clicked.
    RowLayout {
        id: monthNavigation
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const isMouse = !!event.device && event.device.type === PointerDevice.Mouse;
                calendarView.handleWheel(event.angleDelta.x, event.angleDelta.y,
                                         event.pixelDelta.x, event.pixelDelta.y, isMouse);
                event.accepted = true;
            }
        }

        PlasmaComponents.Label {
            id: headerTitle
            objectName: "wmCalendarMonthHeading"
            Layout.fillWidth: true
            horizontalAlignment: calendarView.LayoutMirroring.enabled ? Text.AlignRight : Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: {
                switch (calendarView.zoom) {
                case CalendarView.Zoom.Year:
                    return String(calendarView.displayedYear);
                case CalendarView.Zoom.Decade:
                    return calendarView.decadeStart + " – " + (calendarView.decadeStart + 9);
                }
                return DateFormat.calendarMonthTitle(calendarView.calendarLocale,
                    calendarView.displayedYear, calendarView.displayedMonth, Locale.LongFormat);
            }
            // The decade is the last level: greyed like the dimmed years.
            color: headerButton.enabled ? wmColors.text : wmColors.textDisabled
            font {
                weight: Font.DemiBold
                pixelSize: 14
            }

            activeFocusOnTab: headerButton.enabled
            Accessible.role: headerButton.enabled ? Accessible.Button : Accessible.StaticText
            Accessible.onPressAction: if (headerButton.enabled) calendarView.zoomOut()
            Keys.onReturnPressed: event => { if (headerButton.enabled && !event.isAutoRepeat) calendarView.zoomOut(); }
            Keys.onEnterPressed: event => { if (headerButton.enabled && !event.isAutoRepeat) calendarView.zoomOut(); }
            Keys.onSpacePressed: event => { if (headerButton.enabled && !event.isAutoRepeat) calendarView.zoomOut(); }

            // Hover/press background around the title text, behind it; the
            // decade level is the last one, so there it is plain text.
            MouseArea {
                id: headerButton
                z: -1
                x: calendarView.LayoutMirroring.enabled
                    ? headerTitle.width - width + Kirigami.Units.smallSpacing
                    : -Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(headerTitle.width, headerTitle.contentWidth) + 2 * Kirigami.Units.smallSpacing
                height: Kirigami.Units.gridUnit * 1.5
                enabled: calendarView.zoom !== CalendarView.Zoom.Decade
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: calendarView.zoomOut()

                Rectangle {
                    objectName: "wmCalendarHeaderButtonBackground"
                    anchors.fill: parent
                    radius: ControlMetrics.controlCornerRadius
                    color: headerButton.containsPress ? wmColors.pressed
                                                      : (headerButton.containsMouse || headerTitle.activeFocus ? wmColors.hover : "transparent")

                    Behavior on color {
                        enabled: Kirigami.Units.shortDuration > 0
                        ColorAnimation {
                            duration: Kirigami.Units.shortDuration > 0 ? ControlMetrics.microInteractionDuration : 0
                            easing.type: Easing.InOutQuad
                        }
                    }
                }
            }
        }

        CalendarNavButton {
            up: true
            glyphColor: wmColors.textSecondary
            hoverColor: wmColors.hover
            pressedColor: wmColors.pressed
            onClicked: calendarView.page(-1)
            Accessible.name: i18n("Previous")
        }

        CalendarNavButton {
            up: false
            glyphColor: wmColors.textSecondary
            hoverColor: wmColors.hover
            pressedColor: wmColors.pressed
            onClicked: calendarView.page(1)
            Accessible.name: i18n("Next")
        }
    }

    // The month view, or the year/decade view zoomed out in its place.
    Item {
        id: zoomHost
        Layout.fillWidth: true
        // Do not derive the host height from the hidden Month layout:
        // zooming to Year/Decade or opening a hidden popup can collapse it.
        readonly property real weekColumnWidth: calendarView.showWeekNumbers
            ? Kirigami.Units.gridUnit * 1.5 : 0
        readonly property real dayCellSize: Math.max(1,
            (width - weekColumnWidth - 6 * calendarGrid.spacing) / 7)
        readonly property real dayCellHeight: Math.max(1, Math.min(dayCellSize, calendarView.dayHeightLimit))
        Layout.preferredHeight: Math.ceil(dayCellHeight * 6 + 5 * calendarGrid.spacing
            + weekdayMetrics.height + calendarView.spacing)
        Layout.minimumHeight: Layout.preferredHeight
        clip: true

        FontMetrics {
            id: weekdayMetrics
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        ZoomLevel {
            anchors.fill: parent
            level: CalendarView.Zoom.Month

            ColumnLayout {
                id: monthView
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                spacing: calendarView.spacing

                // Day-of-week header: stationary across month paging like Windows 11 26H2.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PlasmaComponents.Label {
                        visible: calendarView.showWeekNumbers
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                        text: i18nc("@label week number column header", "Wk")
                        color: wmColors.textSecondary
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: calendarGrid.spacing
                        Repeater {
                            model: 7
                            delegate: PlasmaComponents.Label {
                                required property int index
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                text: calendarView.calendarLocale.standaloneDayName((calendarView.firstDayOfWeek + index) % 7, Locale.ShortFormat)
                                color: wmColors.text
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                // Clipped 6-row day grid viewport: only the day rows slide vertically below the stationary weekday row.
                Item {
                    id: monthGridClipViewport
                    Layout.fillWidth: true
                    Layout.preferredHeight: calendarGrid.cellHeight * 6 + calendarGrid.spacing * 5
                    clip: true

                    RowLayout {
                        width: parent.width
                        spacing: 0
                        transform: Translate { y: calendarView.pageSlideOffsetY }

                        ColumnLayout {
                            visible: calendarView.showWeekNumbers
                            spacing: calendarGrid.spacing
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5

                            Repeater {
                                model: 6
                                delegate: PlasmaComponents.Label {
                                    required property int index
                                    Layout.preferredHeight: calendarGrid.cellHeight
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                    text: Calendar.isoWeekNumber(Calendar.dateAfterDays(calendarView.gridStartDate,
                                        index * 7 + (11 - (calendarView.firstDayOfWeek % 7)) % 7))
                                    color: wmColors.textSecondary
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                }
                            }
                        }

                        CalendarGrid {
                            id: calendarGrid
                            calendarController: calendarView
                            rowHeight: zoomHost.dayCellHeight
                            Layout.fillWidth: true
                            Layout.preferredHeight: calendarGrid.cellHeight * 6 + calendarGrid.spacing * 5
                        }
                    }
                }
            }
        }

        ZoomLevel {
            anchors.fill: parent
            level: CalendarView.Zoom.Year

            CalendarZoomGrid {
                id: yearGrid
                anchors.fill: parent
                transform: Translate { y: calendarView.pageSlideOffsetY }
                tiles: Calendar.generateYearGrid(calendarView.displayedYear, calendarView.today,
                    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].map(m => calendarView.calendarLocale.standaloneMonthName(m, Locale.ShortFormat)))
                onPicked: index => {
                    if (calendarView.isPointerSelectionBlocked()) return;
                    const tile = tiles[index];
                    calendarView.showMonth(tile.year, tile.month);
                    calendarView.zoom = CalendarView.Zoom.Month;
                }
            }
        }

        ZoomLevel {
            anchors.fill: parent
            level: CalendarView.Zoom.Decade

            CalendarZoomGrid {
                id: decadeGrid
                anchors.fill: parent
                transform: Translate { y: calendarView.pageSlideOffsetY }
                tiles: Calendar.generateDecadeGrid(calendarView.displayedYear, calendarView.today)
                onPicked: index => {
                    if (calendarView.isPointerSelectionBlocked()) return;
                    calendarView.showMonth(tiles[index].year, calendarView.displayedMonth);
                    calendarView.zoom = CalendarView.Zoom.Year;
                }
            }
        }

        // Scroll wheel over the grid pages at the current zoom level.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                const isMouse = !!wheel.device && wheel.device.type === PointerDevice.Mouse;
                calendarView.handleWheel(wheel.angleDelta.x, wheel.angleDelta.y,
                                         wheel.pixelDelta.x, wheel.pixelDelta.y, isMouse);
                // The calendar owns this surface; do not let a parent
                // scroll handler process the same wheel event a second time.
                wheel.accepted = true;
            }
        }

        // Absorb all pointer and wheel events across the grid while the flyout
        // window is resizing or guarded after a Focus / DND state transition.
        MouseArea {
            z: 100
            anchors.fill: parent
            visible: calendarView.isPointerSelectionBlocked()
            enabled: visible
            hoverEnabled: false
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => { mouse.accepted = true; }
            onWheel: wheel => { wheel.accepted = true; }
        }
    }
}
