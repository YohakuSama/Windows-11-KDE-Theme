/*
    SPDX-FileCopyrightText: 2026 Jeysef
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "code/lunarCalendar.js" as LunarCalendar

MouseArea {
    id: dayDelegate

    required property var calendarController
    required property var dayData
    required property var colors

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    property point pressedOrigin: Qt.point(0, 0)
    property double pressedDate: NaN
    property int pressedRevision: -1
    onPressed: mouse => {
        pressedDate = NaN;
        pressedRevision = -1;
        // Consume stale gestures during native window repositioning.
        if (calendarController.inputBlocked)
            return;
        const globalPt = dayDelegate.mapToGlobal(mouse.x, mouse.y);
        if (calendarController.pointerShiftGuarded) {
            if (calendarController.isGlobalPointGuarded(globalPt))
                return;
            calendarController.clearPointerShiftGuard();
        }
        pressedOrigin = mapToGlobal(0, 0);
        pressedDate = dayData.date.getTime();
        pressedRevision = calendarController.inputRevision;
    }

    readonly property bool isSelected: {
        const selected = calendarController.selectedDate;
        return !!selected && selected.getFullYear() === dayData.year
            && selected.getMonth() === dayData.month && selected.getDate() === dayData.day;
    }
    readonly property bool showLunar: !!calendarController.showLunarCalendar
    readonly property var lunarInfo: showLunar
        ? LunarCalendar.cellSubtitle(dayData.date, calendarController.calendarLocale.name,
            calendarController.regionalLocale?.name ?? calendarController.calendarLocale.name)
        : ({ text: "", highlight: false })
    // Native calendar data can include appointments as well as holidays.
    // Present the names as a tooltip without treating appointments as holidays.
    readonly property string eventNames: {
        if (!dayData.isCurrentMonth || typeof calendarController.eventsForDay !== "function") return "";
        const events = calendarController.eventsForDay(dayData.date) || [];
        // The event type is already localized by KDE. Never compare it
        // with an English type name or assume all-day events are holidays.
        return Array.from(new Set(Array.from(events, event => {
            const title = String(event.title || "");
            const type = String(event.eventType || "");
            return title && type ? type + ": " + title : title;
        }).filter(Boolean))).join("\n");
    }
    readonly property bool hasSubLabel: showLunar && lunarInfo.text.length > 0 && dayDelegate.height >= 30
    // The same date information is available by hover or touch-and-hold.
    // Keep the grid geometry fixed and use no per-date timers.
    readonly property string detailText: [showLunar ? lunarInfo.text : "", eventNames].filter(Boolean).join("\n")
    property bool holdingDetails: false

    Accessible.role: Accessible.Button
    Accessible.name: dayData.day
        + (showLunar && lunarInfo.text ? " " + lunarInfo.text : "")
        + (eventNames.length > 0 ? " " + eventNames : "")
        + (dayData.isToday ? i18n(", today") : "")
        + (dayDelegate.isSelected ? i18n(", selected") : "")
    Accessible.onPressAction: if (!calendarController.inputBlocked)
        dayDelegate.calendarController.selectDate(dayData.date)

    onClicked: mouse => {
        // Ignore a release if a panel resize moved this cell under the pointer.
        const origin = mapToGlobal(0, 0);
        const globalPt = dayDelegate.mapToGlobal(mouse.x, mouse.y);
        if (!calendarController.inputBlocked
                && pressedRevision === calendarController.inputRevision
                && !calendarController.isGlobalPointGuarded(globalPt)
                && pressedDate === dayData.date.getTime()
                && Math.abs(origin.x - pressedOrigin.x) < 1
                && Math.abs(origin.y - pressedOrigin.y) < 1)
            dayDelegate.calendarController.selectDate(dayData.date);
    }
    onPressAndHold: mouse => {
        if (calendarController.inputBlocked || pressedRevision !== calendarController.inputRevision)
            return;
        if (!dayDelegate.detailText) {
            mouse.accepted = false;
            return;
        }
        dayDelegate.holdingDetails = true;
    }
    onReleased: dayDelegate.holdingDetails = false
    onCanceled: {
        dayDelegate.holdingDetails = false;
        dayDelegate.pressedDate = NaN;
    }

    PlasmaComponents.ToolTip {
        visible: dayDelegate.detailText.length > 0 && (dayDelegate.holdingDetails
            || (!dayDelegate.pressed && dayDelegate.containsMouse
                && (dayDelegate.eventNames.length > 0 || !dayDelegate.hasSubLabel || lunarLabel.truncated)))
        delay: dayDelegate.holdingDetails ? 0 : 500
        // Calendar plugin titles are data, never rich-text instructions.
        text: "<span>" + dayDelegate.detailText.replace(/&/g, "&amp;")
            .replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br/>") + "</span>"
    }

    // Windows 11 26H2: circular hover, press, selected ring, and today fill.
    Rectangle {
        id: dayBackground
        anchors.centerIn: parent
        width: Math.max(1, Math.min(parent.width, parent.height) - 2)
        height: width
        radius: width / 2
        color: {
            if (dayData.isToday) {
                return dayDelegate.containsPress ? dayDelegate.colors.accentPressed
                    : dayDelegate.containsMouse ? dayDelegate.colors.accentHovered
                    : dayDelegate.colors.accent;
            } else if (dayDelegate.containsPress) {
                return dayDelegate.colors.pressed;
            } else if (dayDelegate.containsMouse) {
                return dayDelegate.colors.hover;
            }
            return "transparent";
        }
        border.color: dayDelegate.isSelected && !dayData.isToday ? dayDelegate.colors.accent : "transparent"
        border.width: 2

        Behavior on color {
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.InOutQuad
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 2)
        spacing: 0

        PlasmaComponents.Label {
            id: dayLabel
            Layout.alignment: Qt.AlignHCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            text: calendarController.calendarLocale.toString(dayData.day)
            color: {
                if (dayData.isToday) {
                    return dayDelegate.colors.accentText;
                } else if (dayData.isCurrentMonth) {
                    return dayDelegate.eventNames.length > 0
                        ? dayDelegate.colors.accentLink : dayDelegate.colors.text;
                }
                return dayDelegate.colors.textDisabled;
            }
            font.pixelSize: dayDelegate.hasSubLabel
                ? Math.max(10, Math.min(13, Math.floor(dayDelegate.height * 0.35)))
                : Math.max(9, Math.min(13, Math.floor(dayDelegate.height * 0.38)))
        }

        PlasmaComponents.Label {
            id: lunarLabel
            visible: dayDelegate.hasSubLabel
            Layout.alignment: Qt.AlignHCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            Layout.maximumWidth: Math.max(0, dayDelegate.width - 4)
            elide: Text.ElideRight
            text: dayDelegate.lunarInfo.text
            color: {
                if (dayData.isToday) {
                    return dayDelegate.colors.accentText;
                } else if (!dayData.isCurrentMonth) {
                    return dayDelegate.colors.textDisabled;
                } else if (dayDelegate.lunarInfo.highlight) {
                    return dayDelegate.colors.accentLink;
                }
                return dayDelegate.colors.textSecondary;
            }
            font.pixelSize: Math.max(8, Math.min(11, Math.floor(dayDelegate.height * 0.29)))
        }
    }
}
