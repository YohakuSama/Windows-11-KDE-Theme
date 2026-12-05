/*
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "Calendar.js" as Calendar

Item {
    id: calendarGrid
    objectName: "wmCalendarDayGrid"
    required property var calendarController

    // Keep seven columns and six rows visible even on a shorter screen.
    readonly property real cellWidth: Math.max(1, (width - (columns - 1) * spacing) / columns)
    property real rowHeight: cellWidth
    readonly property real cellHeight: Math.max(1, Math.min(cellWidth, rowHeight))

    readonly property int columns: 7
    readonly property int rows: 6
    property real spacing: 2

    Layout.preferredHeight: cellHeight * rows + spacing * (rows - 1)
    Layout.minimumHeight: Layout.preferredHeight

    Grid {
        id: grid
        anchors.fill: parent
        columns: calendarGrid.columns
        rows: calendarGrid.rows
        spacing: calendarGrid.spacing

        Repeater {
            id: gridRepeater

            model: {
                const monthIndex = calendarGrid.calendarController.displayedMonthIndex;
                return Calendar.generateMonthGrid(Math.floor(monthIndex / 12),
                    monthIndex % 12, calendarGrid.calendarController.today,
                    null, calendarGrid.calendarController.firstDayOfWeek);
            }

            delegate: CalendarDayDelegate {
                required property var modelData

                width: calendarGrid.cellWidth
                height: calendarGrid.cellHeight

                calendarController: calendarGrid.calendarController
                colors: calendarGrid.calendarController.calendarPalette
                // Keep day data stable: selection only changes the ring,
                // not the lunar calculation or calendar-plugin lookup.
                dayData: modelData
            }
        }

    }

}
