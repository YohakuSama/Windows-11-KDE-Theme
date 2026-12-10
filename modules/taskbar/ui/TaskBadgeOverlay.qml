/*
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root
    objectName: "wmTaskBadgeOverlay"

    required property Item taskItem
    required property Item iconItem

    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
        === Kirigami.ColorUtils.Light
    readonly property color rawAccent: Kirigami.Theme.focusColor.a > 0
        ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
    readonly property bool urgentBadge: Boolean(root.taskItem.smartLauncherItem?.urgent)
        || Boolean((root.taskItem as Task)?.isAttentionState)
    readonly property color badgeFill: urgentBadge
        ? Qt.color(dark ? "#FF99A4" : "#C42B1C")
        : Qt.rgba(rawAccent.r, rawAccent.g, rawAccent.b, 1.0)

    function relativeLuminance(c: color): real {
        const r = c.r <= 0.04045 ? c.r / 12.92 : Math.pow((c.r + 0.055) / 1.055, 2.4);
        const g = c.g <= 0.04045 ? c.g / 12.92 : Math.pow((c.g + 0.055) / 1.055, 2.4);
        const b = c.b <= 0.04045 ? c.b / 12.92 : Math.pow((c.b + 0.055) / 1.055, 2.4);
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }

    readonly property color badgeForeground: relativeLuminance(badgeFill) <= 0.179
        ? "#FFFFFF" : "#000000"
    readonly property int unreadCount: root.taskItem.smartLauncherItem?.count ?? 0
    readonly property string badgeText: unreadCount > 99
        ? "99+"
        : unreadCount.toLocaleString(Qt.locale(), 'f', 0)

    Rectangle {
        id: badgeRect
        objectName: "wmTaskBadgePill"
        z: 2
        visible: Boolean(root.taskItem.smartLauncherItem?.countVisible)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 16
        width: Math.max(16, Math.ceil(badgeLabel.implicitWidth) + (badgeLabel.text.length >= 2 ? 8 : 0))
        radius: 8
        color: root.badgeFill
        scale: root.iconItem ? root.iconItem.scale : 1.0

        Behavior on color {
            enabled: Kirigami.Units.shortDuration > 0
            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Text {
            id: badgeLabel
            objectName: "wmTaskBadgeLabel"
            anchors.centerIn: parent
            text: root.badgeText
            textFormat: Text.PlainText
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: root.badgeForeground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
