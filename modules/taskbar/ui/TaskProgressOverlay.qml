/*
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "taskbarGeometry.js" as TaskbarGeometry

T.ProgressBar {
    id: control
    objectName: "wmTaskProgressOverlay"

    required property QtObject smartLauncherItem

    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
        === Kirigami.ColorUtils.Light
    readonly property bool verticalEdge: Plasmoid.location === PlasmaCore.Types.LeftEdge
        || Plasmoid.location === PlasmaCore.Types.RightEdge
    readonly property real tileInset: TaskbarGeometry.panelTileInset()
    readonly property real baseTile: Math.max(0, Math.min(control.width, control.height) - 2 * tileInset)
    readonly property real baseX: (control.width - baseTile) / 2
    readonly property real baseY: (control.height - baseTile) / 2
    readonly property int pillSpan: Math.max(6, Math.round(Math.min(24,
        (verticalEdge ? control.height : control.width) * 0.52)))
    readonly property int pillThickness: 3

    hoverEnabled: false
    padding: 0
    from: 0
    to: 100
    indeterminate: Boolean(control.smartLauncherItem && Number(control.smartLauncherItem.progress) < 0)
    value: control.smartLauncherItem ? Math.max(0, Math.min(100, Number(control.smartLauncherItem.progress) || 0)) : 0

    background: Item {}

    contentItem: Item {
        LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        Rectangle {
            id: trackPill
            objectName: "wmTaskProgressTrack"
            width: control.verticalEdge ? control.pillThickness : control.pillSpan
            height: control.verticalEdge ? control.pillSpan : control.pillThickness
            radius: 1.5
            x: Plasmoid.location === PlasmaCore.Types.LeftEdge
                ? control.baseX + 1
                : Plasmoid.location === PlasmaCore.Types.RightEdge
                ? control.baseX + control.baseTile - width - 1
                : Math.round((control.width - width) / 2)
            y: Plasmoid.location === PlasmaCore.Types.TopEdge
                ? control.baseY + 1
                : control.verticalEdge
                ? Math.round((control.height - height) / 2)
                : control.baseY + control.baseTile - height - 1
            color: control.dark ? "#28FFFFFF" : "#22000000"
            clip: true

            Rectangle {
                id: fillPill
                objectName: "wmTaskProgressFill"
                readonly property real clampedPos: Math.max(0, Math.min(1, control.position))
                readonly property real determinateExtent: clampedPos > 0
                    ? Math.max(control.pillThickness, Math.round((control.verticalEdge ? trackPill.height : trackPill.width) * clampedPos))
                    : 0
                readonly property real indeterminateExtent: Math.max(control.pillThickness,
                    Math.round((control.verticalEdge ? trackPill.height : trackPill.width) * 0.6))

                anchors.left: control.verticalEdge
                    ? parent.left
                    : (control.indeterminate ? undefined : parent.left)
                anchors.bottom: control.verticalEdge && !control.indeterminate ? parent.bottom : undefined
                anchors.centerIn: control.indeterminate ? parent : undefined
                width: control.verticalEdge
                    ? trackPill.width
                    : (control.indeterminate ? indeterminateExtent : determinateExtent)
                height: control.verticalEdge
                    ? (control.indeterminate ? indeterminateExtent : determinateExtent)
                    : trackPill.height
                radius: 1.5
                color: control.dark ? "#6CCB5F" : "#107C10"
                opacity: 1.0

                Behavior on width {
                    enabled: !control.verticalEdge && !control.indeterminate && Kirigami.Units.shortDuration > 0
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }
                Behavior on height {
                    enabled: control.verticalEdge && !control.indeterminate && Kirigami.Units.shortDuration > 0
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                SequentialAnimation on opacity {
                    running: control.visible && control.indeterminate && Kirigami.Units.shortDuration > 0
                    loops: Animation.Infinite
                    alwaysRunToEnd: false
                    NumberAnimation { from: 1.0; to: 0.42; duration: 650; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.42; to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                }
            }
        }
    }
}
