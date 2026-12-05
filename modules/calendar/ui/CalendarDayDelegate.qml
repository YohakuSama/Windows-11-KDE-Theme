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

    Accessible.role: Accessible.Button
    Accessible.name: dayData.day
        + (hasSubLabel ? " " + lunarInfo.text : "")
        + (eventNames.length > 0 ? " " + eventNames : "")
        + (dayData.isToday ? i18n(", today") : "")
        + (dayData.isSelected ? i18n(", selected") : "")
    Accessible.onPressAction: dayDelegate.calendarController.selectDate(dayData.date)

    onClicked: {
        dayDelegate.calendarController.selectDate(dayData.date);
    }

    PlasmaComponents.ToolTip {
        visible: dayDelegate.containsMouse && dayDelegate.eventNames.length > 0
        text: dayDelegate.eventNames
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
        border.color: dayData.isSelected && !dayData.isToday ? dayDelegate.colors.accent : "transparent"
        border.width: 2

        Behavior on color {
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.InOutQuad
            }
        }
    }

    scale: dayDelegate.containsPress ? 0.96 : 1.0

    Behavior on scale {
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.InOutQuad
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
