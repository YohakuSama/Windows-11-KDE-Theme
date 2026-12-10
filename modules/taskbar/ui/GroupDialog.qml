/*
    SPDX-FileCopyrightText: 2012-2013 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Fushan Wen <qydwhotmail@gmail.com>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQml.Models

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "controlMetrics.js" as ControlMetrics

PlasmaCore.PopupPlasmaWindow {
    id: groupDialog
    objectName: "wmTaskGroupDialog"

    required property Item tasksRoot
    readonly property var tasksModel: tasksRoot.tasksModel

    width: mouseHandler.implicitWidth + leftPadding + rightPadding
    height: mouseHandler.implicitHeight + topPadding + bottomPadding

    animated: true
    removeBorderStrategy: PlasmaCore.AppletPopup.AtScreenEdges
    margin: 12

    onActiveChanged: {
        if (!active) {
            visible = false;
        }
    }

    popupDirection: switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge:
            return Qt.BottomEdge
        case PlasmaCore.Types.LeftEdge:
            return Qt.RightEdge
        case PlasmaCore.Types.RightEdge:
            return Qt.LeftEdge
        default:
            return Qt.TopEdge
    }

    readonly property bool darkPopup: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
        === Kirigami.ColorUtils.Light
    readonly property color accentColor: Kirigami.Theme.focusColor.a > 0
        ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
    readonly property rect panelScreen: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Plasmoid.screenGeometry
    readonly property var panelWindow: visualParent ? visualParent.Window.window : null
    readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property real panelExtent: panelWindow ? (verticalPanel ? panelWindow.width : panelWindow.height) : 0
    readonly property real availableWidth: Math.max(1, (panelScreen.width || Screen.width)
        - (verticalPanel ? panelExtent : 0) - 24)
    readonly property real availableHeight: Math.max(1, (panelScreen.height || Screen.height)
        - (verticalPanel ? 0 : panelExtent) - 24)
    readonly property real preferredWidth: Math.max(200, Math.min(availableWidth - leftPadding - rightPadding,
        Math.min(340, (panelScreen.width || Screen.width) * 0.36)))
    readonly property real preferredHeight: Math.max(36, Math.min(availableHeight - topPadding - bottomPadding,
        (panelScreen.height || Screen.height) * 0.56))
    readonly property real contentWidth: mainItem.width
    readonly property int rowHeight: 36

    property /*PlasmaCore.ItemStatus*/int _oldAppletStatus: PlasmaCore.Types.UnknownStatus

    function parentTaskIndex(): int {
        const parentTask = groupDialog.visualParent as Task;
        return parentTask ? parentTask.index : -1;
    }

    function childModelIndex(row: int): var {
        const pIdx = groupDialog.parentTaskIndex();
        return pIdx >= 0 ? groupDialog.tasksModel.makeModelIndex(pIdx, row) : groupDialog.tasksModel.makeModelIndex(row);
    }

    function activateChildRow(row: int): void {
        if (row < 0 || row >= groupFilter.count) {
            return;
        }
        const idx = groupDialog.childModelIndex(row);
        const entryModel = groupFilter.items.get(row).model;
        groupDialog.tasksRoot.cancelHighlightWindows();
        if (Boolean(entryModel?.IsMinimized)) {
            groupDialog.tasksModel.requestToggleMinimized(idx);
            groupDialog.tasksModel.requestActivate(idx);
        } else if (Boolean(entryModel?.IsActive) && Plasmoid.configuration.minimizeActiveTaskOnClick) {
            groupDialog.tasksModel.requestToggleMinimized(idx);
        } else {
            groupDialog.tasksModel.requestActivate(idx);
        }
        groupDialog.visible = false;
    }

    function findActiveTaskIndex(): void {
        const pIdx = groupDialog.parentTaskIndex();
        if (pIdx < 0 || !groupDialog.tasksModel.activeTask) {
            return;
        }
        for (let i = 0; i < groupListView.count; i++) {
            if (groupDialog.tasksModel.makeModelIndex(pIdx, i) === groupDialog.tasksModel.activeTask) {
                groupListView.positionViewAtIndex(i, ListView.Contain);
                groupListView.currentIndex = i;
                return;
            }
        }
    }

    Component.onCompleted: {
        // Don't bind visible at creation, otherwise it will be made visible
        // before assigning visualParent and flicker in the center of the screen.
        visible = true;
    }

    mainItem: MouseHandler {
        id: mouseHandler
        tasksRoot: groupDialog.tasksRoot
        implicitWidth: Math.min(groupDialog.preferredWidth, Math.max(220, groupListView.maxWidth))
        implicitHeight: Math.min(groupDialog.preferredHeight, Math.max(groupDialog.rowHeight, groupListView.maxHeight))

        target: groupListView
        handleWheelEvents: !groupListView.overflowing
        isGroupDialog: true

        LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        HoverHandler { id: popupViewportHover }

        Keys.onEscapePressed: event => {
            event.accepted = true;
            groupDialog.visible = false;
        }

        function moveRow(event: KeyEvent, insertAt: int): void {
            if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
                const pIdx = groupDialog.parentTaskIndex();
                if (pIdx < 0 || insertAt < 0 || insertAt >= groupListView.count) {
                    return;
                }
                const parentModelIndex = groupDialog.tasksModel.makeModelIndex(pIdx);
                if (groupDialog.tasksModel.move(groupListView.currentIndex, insertAt, parentModelIndex)) {
                    groupListView.currentIndex = insertAt;
                    groupListView.positionViewAtIndex(insertAt, ListView.Contain);
                }
                event.accepted = true;
                return;
            }
            if (groupListView.count <= 0) {
                return;
            }
            const clamped = Math.max(0, Math.min(groupListView.count - 1, insertAt));
            groupListView.currentIndex = clamped;
            groupListView.positionViewAtIndex(clamped, ListView.Contain);
            event.accepted = true;
        }

        ListView {
            id: groupListView
            objectName: "wmTaskGroupListView"
            rotation: Plasmoid.configuration.reverseMode && Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 180 : 0
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            currentIndex: -1
            reuseItems: false

            readonly property bool overflowing: contentHeight > height + 1
            readonly property real scrollReserve: overflowing ? 12 : 0
            readonly property real maxWidth: Math.ceil(groupFilter.maxTextWidth) + 84 + scrollReserve
            readonly property real maxHeight: groupFilter.count * groupDialog.rowHeight
                + Math.max(0, groupFilter.count - 1) * spacing

            PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {
                id: groupScrollBar
                policy: PlasmaComponents3.ScrollBar.AsNeeded
                visible: groupListView.overflowing && size < 0.995
                width: 12
                padding: 0
                hoverEnabled: true
                background: Item {}
                contentItem: Item {
                    implicitWidth: 12
                    implicitHeight: 30
                    Rectangle {
                        x: groupScrollBar.mirrored ? 2 : parent.width - width - 2
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: groupScrollBar.hovered || groupScrollBar.pressed ? 6 : 2
                        radius: width / 2
                        color: groupDialog.darkPopup ? "#8BFFFFFF" : "#72000000"
                        opacity: (groupScrollBar.hovered || groupScrollBar.pressed
                            || groupListView.moving || popupViewportHover.hovered) ? 1 : 0
                        Behavior on width {
                            enabled: Kirigami.Units.shortDuration > 0
                            NumberAnimation { duration: 167; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            enabled: Kirigami.Units.shortDuration > 0
                            NumberAnimation { duration: 83 }
                        }
                    }
                }
            }

            model: DelegateModel {
                id: groupFilter

                readonly property TextMetrics textMetrics: TextMetrics {
                    font: Kirigami.Theme.defaultFont
                }
                property real maxTextWidth: 0

                model: groupDialog.tasksModel
                rootIndex: groupDialog.tasksModel.makeModelIndex(groupDialog.parentTaskIndex())

                function updateMaxTextWidth(): void {
                    let widest = 0;
                    const limit = Math.min(groupFilter.count, 24);
                    for (let i = 0; i < limit; i++) {
                        const title = String(groupFilter.items.get(i).model.display || "");
                        groupFilter.textMetrics.text = title;
                        if (groupFilter.textMetrics.advanceWidth > widest) {
                            widest = groupFilter.textMetrics.advanceWidth;
                        }
                    }
                    groupFilter.maxTextWidth = widest;
                }

                delegate: Item {
                    id: rowDelegate
                    objectName: "wmTaskGroupRow"

                    required property var model
                    required property int index

                    width: Math.max(1, groupListView.width - groupListView.scrollReserve)
                    height: groupDialog.rowHeight

                    readonly property bool isActiveWindow: Boolean(rowDelegate.model?.IsActive)
                    readonly property bool isMinimizedWindow: Boolean(rowDelegate.model?.IsMinimized)
                    readonly property bool isCurrent: ListView.isCurrentItem && groupListView.activeFocus
                    readonly property string windowTitle: String(rowDelegate.model?.display || rowDelegate.model?.AppName || "")
                    readonly property var firstWinId: {
                        const list = rowDelegate.model?.WinIdList;
                        return list && list.length > 0 ? list[0] : undefined;
                    }

                    function modelIndex(): var {
                        return groupDialog.childModelIndex(rowDelegate.index);
                    }

                    function activateWindow(): void {
                        groupDialog.activateChildRow(rowDelegate.index);
                    }

                    function closeWindow(): void {
                        groupDialog.tasksRoot.cancelHighlightWindows();
                        groupDialog.tasksModel.requestClose(rowDelegate.modelIndex());
                    }

                    onWindowTitleChanged: {
                        if (rowDelegate.index < 24) {
                            if (groupFilter.maxTextWidth === 0)
                                groupFilter.updateMaxTextWidth();
                            else
                                Qt.callLater(groupFilter.updateMaxTextWidth);
                        }
                    }
                    Component.onCompleted: {
                        if (rowDelegate.index < 24 && groupFilter.maxTextWidth === 0)
                            groupFilter.updateMaxTextWidth();
                    }
                    ListView.onRemove: Qt.callLater(groupFilter.updateMaxTextWidth)
                    Component.onDestruction: {
                        if (rowHover.hovered)
                            groupDialog.tasksRoot.cancelHighlightWindows();
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: windowTitle
                    Accessible.onPressAction: activateWindow()

                    HoverHandler {
                        id: rowHover
                        onHoveredChanged: {
                            if (hovered) {
                                groupListView.currentIndex = rowDelegate.index;
                            }
                            if (rowDelegate.firstWinId !== undefined) {
                                groupDialog.tasksRoot.windowsHovered([String(rowDelegate.firstWinId)], hovered);
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: ControlMetrics.controlCornerRadius
                        color: Qt.alpha(Kirigami.Theme.textColor,
                            rowMouse.containsPress ? 0.11
                                : (rowHover.hovered || rowDelegate.isCurrent ? 0.075
                                    : (rowDelegate.isActiveWindow ? 0.045 : 0)))
                        Behavior on color {
                            enabled: Kirigami.Units.shortDuration > 0
                            ColorAnimation { duration: ControlMetrics.microInteractionDuration }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: ControlMetrics.listSelectionPillWidth
                        height: rowMouse.containsPress
                            ? ControlMetrics.listSelectionPillPressedHeight
                            : ControlMetrics.listSelectionPillHeight
                        radius: 1.5
                        color: groupDialog.accentColor
                        visible: rowDelegate.isActiveWindow
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                rowDelegate.closeWindow();
                            } else if (mouse.button === Qt.RightButton) {
                                const parentTask = groupDialog.visualParent as Task;
                                if (parentTask) {
                                    const menu = groupDialog.tasksRoot.createContextMenu(parentTask, rowDelegate.modelIndex());
                                    if (menu)
                                        menu.show();
                                }
                            } else {
                                rowDelegate.activateWindow();
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 4
                        spacing: 8

                        Kirigami.Icon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            Layout.alignment: Qt.AlignVCenter
                            roundToIconSize: false
                            active: false
                            source: groupDialog.tasksRoot.backend.normalizedPanelIcon(
                                rowDelegate.model.decoration,
                                rowDelegate.model.LauncherUrlWithoutIcon,
                                groupDialog.tasksRoot.backend.iconThemeRevision) || rowDelegate.model.decoration
                        }

                        PlasmaComponents3.Label {
                            id: titleLabel
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: rowDelegate.windowTitle
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            wrapMode: Text.NoWrap
                            font.weight: rowDelegate.isActiveWindow ? Font.DemiBold : Font.Normal
                            color: Kirigami.Theme.textColor
                            opacity: rowDelegate.isMinimizedWindow ? 0.72 : 1.0
                        }

                        Item {
                            id: closeBtn
                            objectName: "wmTaskGroupRowClose"
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            readonly property bool shown: rowHover.hovered || rowDelegate.isCurrent
                            opacity: shown ? 1 : 0
                            enabled: shown

                            Accessible.role: Accessible.Button
                            Accessible.name: i18nc("@info:tooltip Close this window", "Close window")
                            Accessible.onPressAction: rowDelegate.closeWindow()

                            Behavior on opacity {
                                enabled: Kirigami.Units.shortDuration > 0
                                NumberAnimation { duration: 83; easing.type: Easing.OutQuad }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: ControlMetrics.controlCornerRadius
                                color: closeMouse.containsPress ? "#9E1B1B"
                                    : (closeMouse.containsMouse ? "#C42B1C" : "transparent")
                                Behavior on color {
                                    enabled: Kirigami.Units.shortDuration > 0
                                    ColorAnimation { duration: 83 }
                                }
                            }

                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: 12
                                height: 12
                                source: groupDialog.tasksRoot.backend.normalizedPanelIcon("window-close")
                                roundToIconSize: false
                                isMask: true
                                active: false
                                color: (closeMouse.containsMouse || closeMouse.containsPress)
                                    ? "#FFFFFF" : Kirigami.Theme.textColor
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: rowDelegate.closeWindow()
                            }
                        }
                    }
                }
            }

            Keys.onUpPressed: event => mouseHandler.moveRow(event,
                groupListView.currentIndex <= 0 ? groupListView.count - 1 : groupListView.currentIndex - 1)
            Keys.onDownPressed: event => mouseHandler.moveRow(event,
                groupListView.currentIndex < 0 || groupListView.currentIndex >= groupListView.count - 1
                    ? 0 : groupListView.currentIndex + 1)
            Keys.onReturnPressed: event => {
                if (!event.isAutoRepeat && groupListView.currentIndex >= 0 && groupListView.currentIndex < groupFilter.count) {
                    event.accepted = true;
                    groupDialog.activateChildRow(groupListView.currentIndex);
                }
            }
            Keys.onEnterPressed: event => Keys.returnPressed(event)
            Keys.onSpacePressed: event => Keys.returnPressed(event)

            onCountChanged: {
                if (count > 0) {
                    groupDialog.tasksRoot.cancelHighlightWindows();
                } else {
                    groupDialog.visible = false;
                }
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            _oldAppletStatus = Plasmoid.status;
            Plasmoid.status = PlasmaCore.Types.RequiresAttentionStatus;

            groupDialog.requestActivate();
            groupListView.forceActiveFocus();
            Qt.callLater(findActiveTaskIndex);
        } else {
            groupDialog.tasksRoot.cancelHighlightWindows();
            Plasmoid.status = _oldAppletStatus;
            groupDialog.tasksRoot.groupDialog = null;
            destroy();
        }
    }
}
