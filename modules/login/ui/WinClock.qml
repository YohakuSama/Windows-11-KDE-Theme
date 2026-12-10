/*
 * SPDX-FileCopyrightText: 2026 Jeysef
 * SPDX-FileCopyrightText: 2026 Windows Modern contributors
 *
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import Qt5Compat.GraphicalEffects
import org.kde.kirigami as Kirigami

import "dateformat.js" as DateFormat

Item {
    id: root

    property real opacityWhenInactive: 1
    property real opacityWhenActive: 0
    property bool uiVisible: false

    implicitWidth: clockColumn.implicitWidth
    implicitHeight: clockColumn.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // The locale's long date without the year, as the Windows login screen
    // shows it. dateformat.js is a copy of the digital clock's.
    function dateLine(d: date): string {
        return Qt.locale().toString(d, DateFormat.longDateWithoutYear(Qt.locale().dateFormat(Locale.LongFormat)));
    }

    function refresh() {
        const now = new Date();
        timeText.text = Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat));
        dateText.text = root.dateLine(now);
    }

    readonly property bool clockActive: visible && opacity > 0.001
    onClockActiveChanged: if (clockActive) refresh()

    property real wakeOffsetY: uiVisible ? -120 : 0
    transform: Translate { y: root.wakeOffsetY }
    opacity: uiVisible ? opacityWhenActive : opacityWhenInactive
    visible: opacity > 0.001

    Behavior on opacity {
        enabled: Kirigami.Units.shortDuration > 0
        NumberAnimation {
            duration: root.uiVisible ? 167 : 250
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.uiVisible
                ? [1, 0, 1, 1, 1, 1]
                : [0, 0, 0, 1, 1, 1]
        }
    }

    Behavior on wakeOffsetY {
        enabled: Kirigami.Units.shortDuration > 0
        NumberAnimation {
            duration: root.uiVisible ? 167 : 250
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.uiVisible
                ? [1, 0, 1, 1, 1, 1]
                : [0, 0, 0, 1, 1, 1]
        }
    }

    DropShadow {
        anchors.fill: clockColumn
        source: clockColumn
        visible: GraphicsInfo.api !== GraphicsInfo.Software
        radius: 7
        verticalOffset: 0.8
        samples: 15
        spread: 0.2
        color: Qt.rgba(0, 0, 0, 0.7)
    }

    Column {
        id: clockColumn
        spacing: Kirigami.Units.smallSpacing * WinStyle.clockLineSpacingFactor

        Text {
            id: timeText
            text: Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
            textFormat: Text.PlainText
            font.family: WinStyle.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: WinStyle.clockTimePixelSize
            color: WinStyle.foregroundColor
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
            antialiasing: true
        }

        Text {
            id: dateText
            text: root.dateLine(new Date())
            textFormat: Text.PlainText
            font.family: WinStyle.fontFamily
            font.pixelSize: WinStyle.clockDatePixelSize
            color: WinStyle.secondaryForegroundColor
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
            antialiasing: true
        }
    }

    Timer {
        interval: 1000
        running: root.clockActive
        repeat: true
        onTriggered: root.refresh()
    }
}
