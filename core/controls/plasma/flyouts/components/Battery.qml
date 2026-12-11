// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import org.kde.plasma.private.battery
import org.kde.plasma.private.batterymonitor
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../js/funcs.js" as Funcs

Item {
    id: root

    property alias hasBattery: batteryControl.hasCumulative
    property alias percent: batteryControl.percent
    property alias pluggedIn: batteryControl.pluggedIn
    readonly property real displayPercent: Funcs.boundedBatteryPercent(percent)
    readonly property bool percentKnown: hasBattery && displayPercent >= 0
    readonly property bool charging: pluggedIn && batteryControl.state === BatteryControlModel.Charging
    readonly property bool full: pluggedIn && batteryControl.state === BatteryControlModel.FullyCharged

    property bool showPercentage: true
    property real glyphSize: 18
    property real labelPixelSize: 12
    property real percentageWidth: 0
    readonly property real dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)

    implicitWidth: row.implicitWidth
    implicitHeight: Math.max(glyphSize, row.implicitHeight)

    BatteryControlModel { id: batteryControl }
    PowerProfilesControl { id: powerProfiles }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        BatteryGlyph {
            glyphSize: root.glyphSize
            width: implicitWidth
            height: implicitHeight
            anchors.verticalCenter: parent.verticalCenter
            // Sysbatt.ttf already centers the 0.625em battery body at cy=0.498 (y=448..1600);
            // +1 physical pixel (1 / dpr) matches panelBaselineOffsetY across Wi-Fi, Volume, IME, and percentage text.
            anchors.verticalCenterOffset: root.glyphSize >= 15 ? (1 / root.dpr) : 0
            percent: root.percentKnown ? root.displayPercent : -1
            charging: root.charging
            full: root.full
            pluggedIn: root.pluggedIn
            saver: powerProfiles.activeProfile === "power-saver"
        }

        PlasmaComponents3.Label {
            visible: root.showPercentage && root.percentKnown
            text: i18n("%1%", Math.round(root.displayPercent))
            width: Math.max(implicitWidth, root.percentageWidth)
            color: Kirigami.Theme.textColor
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: root.labelPixelSize
            font.features: { "tnum": 1 }
            horizontalAlignment: Text.AlignLeft
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
