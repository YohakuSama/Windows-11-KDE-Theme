/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>
    SPDX-FileCopyrightText: 2024 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQml.Models
import QtQuick
import QtQuick.Layouts
import QtQuick.Window

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami
import "controlMetrics.js" as ControlMetrics

import org.kde.plasma.plasmoid

Loader {
    id: toolTipDelegate

    required property Item tasksRoot
    readonly property var tasksModel: tasksRoot.tasksModel
    readonly property var backend: tasksRoot.backend
    readonly property var virtualDesktopInfo: tasksRoot.virtualDesktopInfo
    readonly property var activityInfo: tasksRoot.activityInfo
    readonly property var mpris2Source: tasksRoot.mpris2Source

    property Task parentTask
    property /*QModelIndex*/var rootIndex

    property string appName
    property int pidParent
    property bool isGroup

    property /*list<WId> where WId = int|string*/ var windows: []
    readonly property bool isWin: !!windows && windows.length > 0

    property /*QIcon*/ var icon
    property url launcherUrl
    property bool isLauncher
    property bool isMinimized

    // Needed for generateSubtext()
    property string display
    property string genericName
    property /*list<var>*/ var virtualDesktops: [] // Can't use list<var> because of QTBUG-127600
    property bool isOnAllVirtualDesktops
    property list<string> activities: []

    property bool smartLauncherCountVisible
    property int smartLauncherCount

    property bool blockingUpdates: false
    property rect windowGeometry: Qt.rect(0, 0, 0, 0)

    readonly property bool isVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var panelWindow: parentTask ? parentTask.Window.window : null
    readonly property real panelExtent: panelWindow
        ? (isVerticalPanel ? panelWindow.width : panelWindow.height) : 0
    // Thumbnail cards (Windows 11): one height, the window's width up to 16:9,
    // and the same padding on every side of the hover highlight.
    readonly property int thumbnailHeight: Kirigami.Units.gridUnit * 7
    readonly property int thumbnailMaximumWidth: Math.round(thumbnailHeight * 16 / 9)
    readonly property int thumbnailMinimumWidth: Kirigami.Units.gridUnit * 6   // room for a short title
    readonly property int cardPadding: 4
    readonly property int closeButtonSize: 32
    // normalizedPanelIcon paints 84/96 of its canvas. A 14px canvas
    // therefore produces about 12.25px of visible cross at 100% DPI.
    readonly property int closeGlyphCanvas: 14
    // Widest card; also the width of text-only tooltips (no thumbnails)
    readonly property int tooltipInstanceMaximumWidth: Plasmoid.configuration.showToolTips
        ? thumbnailMaximumWidth + 2 * cardPadding
        : Kirigami.Units.gridUnit * 13
    // No gap between thumbnail cards: each card has cardPadding inside, so
    // two thumbnails are 2 × cardPadding apart, the same as a thumbnail and
    // the popup's edge (the popup's own margin is about cardPadding too).
    readonly property int tileSpacing: 0
    readonly property rect panelScreenGeometry: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Plasmoid.screenGeometry
    readonly property real effectiveScreenWidth: panelScreenGeometry.width > 0
        ? panelScreenGeometry.width : Screen.desktopAvailableWidth
    readonly property bool groupExceedsThumbnailCapacity: isGroup
        && !isVerticalPanel
        && Plasmoid.configuration.showToolTips
        && (windows?.length ?? 0) > 1
        && ((windows?.length ?? 0) * (thumbnailMinimumWidth + 2 * cardPadding) > effectiveScreenWidth * 0.9)

    // These properties are required to make tooltip interactive when there is a player but no window is present.
    readonly property Mpris.PlayerContainer playerData: mpris2Source.playerForLauncherUrl(launcherUrl, pidParent)

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    active: !blockingUpdates && rootIndex !== undefined && !!parentTask
        && parentTask.mainItem === toolTipDelegate
        && (parentTask.containsMouse || parentTask.toolTipOpen
            || parentTask.tasksRoot.toolTipOpenedByClick === parentTask)
    // Lay out the frame before the native popup maps. The PipeWire
    // thumbnail itself remains asynchronous inside ToolTipInstance.
    asynchronous: false

    sourceComponent: !isWin ? launcherToolTip
        : (isGroup ? (groupExceedsThumbnailCapacity ? groupOverflowList : groupToolTip) : singleTooltip)

    Component {
        id: groupOverflowList
        Item {
            id: overflowRoot
            objectName: "wmTaskGroupOverflowList"
            readonly property real maxListHeight: Math.max(72,
                ((toolTipDelegate.panelScreenGeometry.height > 0
                    ? toolTipDelegate.panelScreenGeometry.height : Screen.desktopAvailableHeight)
                 - toolTipDelegate.panelExtent) * 0.56)
            readonly property int rowExtent: 36
            readonly property real wantedWidth: Math.max(220,
                Math.min(320, Math.ceil(overflowModel.maxTextWidth) + 84 + (overflowListView.overflowing ? 12 : 0)))
            readonly property real wantedHeight: Math.max(rowExtent,
                overflowModel.count * rowExtent + Math.max(0, overflowModel.count - 1) * overflowListView.spacing)
            implicitWidth: wantedWidth
            implicitHeight: Math.min(maxListHeight, wantedHeight)

            ListView {
                id: overflowListView
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2
                readonly property bool overflowing: contentHeight > height + 1

                PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {
                    policy: PlasmaComponents3.ScrollBar.AsNeeded
                    visible: overflowListView.overflowing && size < 0.995
                }

                model: DelegateModel {
                    id: overflowModel
                    readonly property TextMetrics metrics: TextMetrics { font: Kirigami.Theme.defaultFont }
                    property real maxTextWidth: 0
                    model: toolTipDelegate.tasksModel
                    rootIndex: toolTipDelegate.rootIndex

                    function updateWidth(): void {
                        let widest = 0;
                        const limit = Math.min(overflowModel.count, 24);
                        for (let i = 0; i < limit; ++i) {
                            overflowModel.metrics.text = String(overflowModel.items.get(i).model.display || "");
                            if (overflowModel.metrics.advanceWidth > widest)
                                widest = overflowModel.metrics.advanceWidth;
                        }
                        overflowModel.maxTextWidth = widest;
                    }

                    delegate: Item {
                        id: overflowRow
                        required property var model
                        required property int index

                        width: Math.max(1, overflowListView.width - (overflowListView.overflowing ? 12 : 0))
                        height: overflowRoot.rowExtent

                        readonly property var subIndex: toolTipDelegate.tasksModel.makeModelIndex(
                            toolTipDelegate.rootIndex.row, overflowRow.index)
                        readonly property bool isActiveWin: Boolean(overflowRow.model?.IsActive)
                        readonly property bool isMinWin: Boolean(overflowRow.model?.IsMinimized)
                        readonly property string titleText: String(overflowRow.model?.display || toolTipDelegate.appName || "")
                        readonly property var winId: (overflowRow.model?.WinIdList ?? [])[0]

                        onTitleTextChanged: Qt.callLater(overflowModel.updateWidth)
                        Component.onCompleted: if (overflowModel.maxTextWidth === 0) overflowModel.updateWidth()
                        ListView.onRemove: Qt.callLater(overflowModel.updateWidth)
                        Component.onDestruction: {
                            if (overflowHover.hovered)
                                toolTipDelegate.tasksRoot.cancelHighlightWindows();
                        }

                        HoverHandler {
                            id: overflowHover
                            onHoveredChanged: {
                                if (overflowRow.winId !== undefined)
                                    toolTipDelegate.tasksRoot.windowsHovered([String(overflowRow.winId)], hovered);
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: ControlMetrics.controlCornerRadius
                            color: Qt.alpha(Kirigami.Theme.textColor,
                                overflowMouse.containsPress ? 0.11
                                    : (overflowHover.hovered ? 0.075 : (overflowRow.isActiveWin ? 0.045 : 0)))
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: ControlMetrics.listSelectionPillWidth
                            height: overflowMouse.containsPress
                                ? ControlMetrics.listSelectionPillPressedHeight
                                : ControlMetrics.listSelectionPillHeight
                            radius: 1.5
                            color: Kirigami.Theme.focusColor.a > 0
                                ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
                            visible: overflowRow.isActiveWin
                        }

                        Accessible.role: Accessible.Button
                        Accessible.name: overflowRow.titleText
                        Accessible.onPressAction: {
                            toolTipDelegate.tasksRoot.cancelHighlightWindows();
                            toolTipDelegate.tasksModel.requestActivate(overflowRow.subIndex);
                            toolTipDelegate.parentTask?.hideImmediately();
                        }

                        MouseArea {
                            id: overflowMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    toolTipDelegate.tasksRoot.cancelHighlightWindows();
                                    toolTipDelegate.tasksModel.requestClose(overflowRow.subIndex);
                                } else if (mouse.button === Qt.RightButton && toolTipDelegate.parentTask) {
                                    const menu = toolTipDelegate.tasksRoot.createContextMenu(
                                        toolTipDelegate.parentTask, overflowRow.subIndex);
                                    if (menu)
                                        menu.show();
                                } else {
                                    toolTipDelegate.tasksRoot.cancelHighlightWindows();
                                    if (overflowRow.isMinWin) {
                                        toolTipDelegate.tasksModel.requestToggleMinimized(overflowRow.subIndex);
                                        toolTipDelegate.tasksModel.requestActivate(overflowRow.subIndex);
                                    } else if (overflowRow.isActiveWin && Plasmoid.configuration.minimizeActiveTaskOnClick) {
                                        toolTipDelegate.tasksModel.requestToggleMinimized(overflowRow.subIndex);
                                    } else {
                                        toolTipDelegate.tasksModel.requestActivate(overflowRow.subIndex);
                                    }
                                    toolTipDelegate.parentTask?.hideImmediately();
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 4
                            spacing: 8

                            Kirigami.Icon {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                roundToIconSize: false
                                active: false
                                source: toolTipDelegate.icon
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: overflowRow.titleText
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                wrapMode: Text.NoWrap
                                font.weight: overflowRow.isActiveWin ? Font.DemiBold : Font.Normal
                                color: Kirigami.Theme.textColor
                                opacity: overflowRow.isMinWin ? 0.72 : 1.0
                            }

                            Item {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                opacity: overflowHover.hovered ? 1 : 0
                                enabled: overflowHover.hovered
                                Accessible.role: Accessible.Button
                                Accessible.name: i18nc("@info:tooltip Close this window", "Close window")
                                Accessible.onPressAction: {
                                    toolTipDelegate.tasksRoot.cancelHighlightWindows();
                                    toolTipDelegate.tasksModel.requestClose(overflowRow.subIndex);
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ControlMetrics.controlCornerRadius
                                    color: overflowCloseMouse.containsPress ? "#9E1B1B"
                                        : (overflowCloseMouse.containsMouse ? "#C42B1C" : "transparent")
                                }

                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: toolTipDelegate.closeGlyphCanvas
                                    height: toolTipDelegate.closeGlyphCanvas
                                    source: toolTipDelegate.backend.normalizedPanelIcon("window-close")
                                    roundToIconSize: false
                                    isMask: true
                                    active: false
                                    color: (overflowCloseMouse.containsMouse || overflowCloseMouse.containsPress)
                                        ? "#FFFFFF" : Kirigami.Theme.textColor
                                }

                                MouseArea {
                                    id: overflowCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        toolTipDelegate.tasksRoot.cancelHighlightWindows();
                                        toolTipDelegate.tasksModel.requestClose(overflowRow.subIndex);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: launcherToolTip
        Item {
            objectName: "wmTaskLauncherNameTooltip"
            // FloatingToolTipDialog ("widgets/tooltip") already grows the window by
            // 26H2 ToolTipBorderPadding [9, 6, 9, 8] (+18 W, +14 H); keep 0 internal margin.
            implicitWidth: Math.min(302, Math.max(1, Math.ceil(launcherName.implicitWidth)))
            implicitHeight: Math.max(16, Math.ceil(launcherName.implicitHeight))

            PlasmaComponents3.Label {
                id: launcherName
                anchors.fill: parent
                text: toolTipDelegate.display || toolTipDelegate.appName || toolTipDelegate.genericName
                font.pixelSize: 12
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                color: Kirigami.Theme.textColor
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }

    Component {
        id: singleTooltip

        ToolTipInstance {
            hostDelegate: toolTipDelegate
            index: 0 // TODO: maybe set to -1, because that's what the component checks against?
            submodelIndex: toolTipDelegate.rootIndex
            appPid: toolTipDelegate.pidParent
            display: toolTipDelegate.display
            isMinimized: toolTipDelegate.isMinimized
            isOnAllVirtualDesktops: toolTipDelegate.isOnAllVirtualDesktops
            virtualDesktops: toolTipDelegate.virtualDesktops
            activities: toolTipDelegate.activities
            windowGeometry: toolTipDelegate.windowGeometry
            model: null
        }
    }

    Component {
        id: groupToolTip

        PlasmaComponents3.ScrollView {
            // Constrain a group to the panel's own monitor rather than the
            // combined virtual desktop. Keep the native available-size fallback.
            readonly property rect panelScreen: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 0, 0)
            readonly property real maximumWidth: Math.max(1,
                (panelScreen.width > 0 ? panelScreen.width : Screen.desktopAvailableWidth)
                - (toolTipDelegate.isVerticalPanel ? toolTipDelegate.panelExtent : 0)
                - 2 * Kirigami.Units.smallSpacing)
            readonly property real maximumHeight: Math.max(1,
                (panelScreen.height > 0 ? panelScreen.height : Screen.desktopAvailableHeight)
                - (toolTipDelegate.isVerticalPanel ? 0 : toolTipDelegate.panelExtent)
                - 2 * Kirigami.Units.gridUnit)

            implicitWidth: {
                // when vertical, all delegates have the same fixed width, but with an extra
                // gridUnit when thumbnails are disabled to match the default tooltip margins
                let listContentWidth = groupToolTipListView.orientation == ListView.Vertical
                   ? toolTipDelegate.tooltipInstanceMaximumWidth + (toolTipDelegate.isWin && Plasmoid.configuration.showToolTips ? 0 : Kirigami.Units.gridUnit)
                   : groupToolTipListView.contentWidth

                // Thumbnail cards follow their window's shape, so the estimate
                // (every card at its widest) is only a stand-in until the
                // cards exist; a floor would leave empty space at the end.
                const width = (groupToolTipListView.orientation == ListView.Horizontal && listContentWidth > 0)
                    ? listContentWidth
                    : Math.max(delegateModel.estimatedWidth, listContentWidth)
                return Math.min(maximumWidth, leftPadding + rightPadding + width)
            }

            implicitHeight: {
                // not using bottomPadding; in PC3 it's either 0 or the scrollbar height, and here
                // this causes binding loops when turning it off - manually computing the width
                // avoids this.
                let scrollBarRequired = groupToolTipListView.contentWidth > maximumWidth
                let scrollBarHeight = scrollBarRequired ? PlasmaComponents3.ScrollBar.horizontal.height : 0
                // currentItem is never unloaded, so we use it for sizing. Default to the same value
                // that estimatedHeight while it's not available
                let listContentHeight = groupToolTipListView.orientation == ListView.Vertical
                    ? groupToolTipListView.contentHeight
                    : groupToolTipListView.currentItem?.implicitHeight ?? toolTipDelegate.tooltipInstanceMaximumWidth

                return Math.min(maximumHeight, Math.max(delegateModel.estimatedHeight, listContentHeight + scrollBarHeight))
            }

            ListView {
                id: groupToolTipListView

                model: delegateModel

                orientation: toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? ListView.Vertical : ListView.Horizontal
                reuseItems: true

                // Win11: spacing between tiles matches tooltip SVG margin
                spacing: Plasmoid.configuration.showToolTips ? toolTipDelegate.tileSpacing : 0

                // Required to know whether to display the media player buttons on the first window or not
                property bool hasTrackInATitle: {
                    // An empty track (Chromium's idle player) matches every title.
                    const track = toolTipDelegate.playerData?.track ?? ""
                    if (track.length === 0) {
                        return false
                    }
                    var found = false
                    for (var i=0; i<model.items.count && !found; i++) {
                        found = model.items.get(i).model.display.includes(track)
                    }
                    return found
                }

                Component.onCompleted: if (toolTipDelegate.parentTask?.model.IsActive) {
                    groupToolTipListView.positionViewAtIndex(toolTipDelegate.tasksModel.activeTask.row, ListView.Center)
                }
            }

            DelegateModel {
                id: delegateModel

                // On Wayland, a tooltip has a significant resizing process, so estimate the size first.
                readonly property real estimatedWidth: (toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? 1 : count) * (toolTipDelegate.tooltipInstanceMaximumWidth + toolTipDelegate.tileSpacing) - toolTipDelegate.tileSpacing
                readonly property real estimatedHeight: (toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? count : 1) * (Plasmoid.configuration.showToolTips ? (toolTipDelegate.tooltipInstanceMaximumWidth / 2 + toolTipDelegate.tileSpacing) : Kirigami.Units.gridUnit * 2) - toolTipDelegate.tileSpacing

                model: toolTipDelegate.tasksModel

                rootIndex: toolTipDelegate.rootIndex
                onRootIndexChanged: {
                    if (toolTipDelegate.parentTask?.model.IsActive) {
                            groupToolTipListView.positionViewAtIndex(toolTipDelegate.tasksModel.activeTask.row, ListView.Center)
                    } else {
                        groupToolTipListView.positionViewAtBeginning() // Fix a visual glitch (when the mouse moves from a tooltip with a moved scrollbar to another tooltip without a scrollbar)
                    }
                }

                delegate: ToolTipInstance {
                    hostDelegate: toolTipDelegate
                    submodelIndex: toolTipDelegate.tasksModel.makeModelIndex(toolTipDelegate.rootIndex.row, index)
                    appPid: model.AppPid
                    // 'display' is required already
                    isMinimized: model.IsMinimized
                    isOnAllVirtualDesktops: model.IsOnAllVirtualDesktops
                    virtualDesktops: model.VirtualDesktops
                    activities: model.Activities
                    hasTrackInATitle: groupToolTipListView.hasTrackInATitle
                    orientation: groupToolTipListView.orientation
                    windowGeometry: model.Geometry
                }
            }
        }
    }
}
