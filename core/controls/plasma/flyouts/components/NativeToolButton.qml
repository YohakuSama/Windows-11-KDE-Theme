// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../js/controlMetrics.js" as ControlMetrics

PlasmaComponents3.ToolButton {
    id: control
    property string nativeRole: ""
    readonly property string nativeIcon: paint.nativeSource
    readonly property bool iconOnlyMode: nativeIcon.length > 0
    icon.name: ""
    icon.source: nativeIcon
    icon.width: 16
    icon.height: 16
    padding: 0
    topPadding: iconOnlyMode ? 0 : 4
    bottomPadding: iconOnlyMode ? 0 : 4
    leftPadding: iconOnlyMode ? 0 : 8
    rightPadding: iconOnlyMode ? 0 : 8
    implicitWidth: iconOnlyMode ? Math.max(28, icon.width + 12) : Math.max(32, paint.implicitWidth + leftPadding + rightPadding)
    implicitHeight: iconOnlyMode ? Math.max(28, icon.height + 12) : Math.max(28, paint.implicitHeight + topPadding + bottomPadding)
    display: iconOnlyMode ? PlasmaComponents3.AbstractButton.IconOnly
        : PlasmaComponents3.AbstractButton.TextOnly
    background: Rectangle {
        radius: ControlMetrics.controlCornerRadius
        readonly property color fg: Kirigami.Theme.textColor
        color: Qt.rgba(fg.r, fg.g, fg.b,
            control.down ? 0.11
                : (control.hovered || (control.activeFocus && control.visualFocus)) ? 0.065
                : control.checked ? 0.08 : 0)
        border.width: control.activeFocus && control.visualFocus ? 1 : 0
        border.color: Kirigami.Theme.focusColor
    }
    contentItem: NativeButtonContent {
        id: paint
        button: control
        roleName: control.nativeRole
    }
}
