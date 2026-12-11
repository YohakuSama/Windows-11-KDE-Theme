/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "js/controlMetrics.js" as ControlMetrics
import "js/trayMetrics.js" as TrayMetrics
import "components/nativeAssetCache.js" as NativeAssets

PlasmaCore.ToolTipArea {
    id: tooltip

    required property SystemTrayState trayState
    active: !tooltip.trayState.overflowSessionOpen
    signal resetHiddenSelectionRequested()

    readonly property int arrowAnimationDuration: Kirigami.Units.shortDuration > 0
        ? TrayMetrics.systemTrayChevronRotateDuration : 0
    property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    property real panelExtent: 48
    property int iconSize: 16
    property int cellLength: 32
    implicitWidth: vertical ? iconSize : cellLength
    implicitHeight: vertical ? cellLength : iconSize
    activeFocusOnTab: true

    Accessible.name: subText
    Accessible.description: i18n("Open or close the hidden icons popup")
    Accessible.role: Accessible.Button
    Accessible.onPressAction: tooltip.trayState.toggleHome(true)

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Enter:
        case Qt.Key_Return:
        case Qt.Key_Select:
            tooltip.trayState.toggleHome(true);
            event.accepted = true;
        }
    }

    subText: tooltip.trayState.overflowSessionOpen ? i18n("Close popup") : i18n("Show hidden icons")

    property bool wasExpanded
    property bool suppressLatchedHover: false
    property bool closingPress: false

    TapHandler {
        id: arrowTap
        onPressedChanged: {
            if (pressed) {
                if (tooltip.focus)
                    tooltip.focus = false;
                tooltip.wasExpanded = tooltip.trayState.overflowSessionOpen;
                tooltip.closingPress = tooltip.wasExpanded;
            }
        }
        onCanceled: tooltip.closingPress = false
        onTapped: (eventPoint, button) => {
            tooltip.trayState.toggleHome(true, tooltip.wasExpanded);
            tooltip.resetHiddenSelectionRequested();
        }
    }

    Rectangle {
        id: arrowTile
        readonly property var hoverRect: TrayMetrics.itemHoverRect(
            tooltip.width, tooltip.height, tooltip.panelExtent, tooltip.vertical)
        readonly property bool darkPanel: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
            === Kirigami.ColorUtils.Light
        readonly property bool arrowActive: tooltip.trayState.overflowSessionOpen
        onArrowActiveChanged: {
            if (!arrowActive) {
                tooltip.closingPress = false;
                if (tooltip.focus)
                    tooltip.focus = false;
                if (arrowHover.hovered)
                    tooltip.suppressLatchedHover = true;
            } else if (arrowHover.hovered && !arrowTap.pressed) {
                tooltip.suppressLatchedHover = true;
            }
        }
        readonly property bool arrowHovered: (!tooltip.closingPress && !tooltip.suppressLatchedHover && arrowHover.hovered)
            || (tooltip.activeFocus && !arrowActive)
        readonly property bool visibleState: arrowHovered || arrowTap.pressed || arrowActive
        readonly property color restFadeFill: ControlMetrics.taskbarTileFill(darkPanel, false, true, false, false)
        property color lastFillColor: restFadeFill
        property color lastStrokeColor: ControlMetrics.taskbarTileStroke(darkPanel, false, true, false, false)
        readonly property color targetFill: ControlMetrics.taskbarTileFill(darkPanel, arrowActive, arrowHovered, arrowTap.pressed, false)
        readonly property color targetStroke: ControlMetrics.taskbarTileStroke(darkPanel, arrowActive, arrowHovered, arrowTap.pressed, false)
        onTargetFillChanged: if (visibleState) lastFillColor = tooltip.closingPress ? restFadeFill : targetFill
        onTargetStrokeChanged: if (visibleState) lastStrokeColor = targetStroke
        x: hoverRect.x
        y: hoverRect.y
        width: hoverRect.width
        height: hoverRect.height
        radius: ControlMetrics.controlCornerRadius
        opacity: visibleState ? 1 : 0
        visible: opacity > 0.01
        color: visibleState ? targetFill : lastFillColor
        border.width: opacity > 0.01 ? 1 : 0
        border.color: visibleState ? targetStroke : lastStrokeColor
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: arrowTile.visibleState; ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    HoverHandler {
        id: arrowHover
        onPointChanged: tooltip.suppressLatchedHover = false
        onHoveredChanged: if (!hovered) {
            tooltip.suppressLatchedHover = false;
            tooltip.closingPress = false;
        }
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: tooltip.vertical ? 0 : 1
        // SegoeIcons U+E70E occupies 0.750x0.406em (cy=0.484) in its 2048 viewBox;
        // 16 DIP + 1 DIP baseline offset renders a crisp 18x10px chevron at 150%
        // aligned horizontally with tray status glyphs, percentage text, and the clock.
        width: TrayMetrics.panelChevronExtent(tooltip.iconSize, Math.min(tooltip.width, tooltip.height))
        height: width

        readonly property string arrowRole: {
            if (Plasmoid.location === PlasmaCore.Types.TopEdge) {
                return "arrow-down-symbolic";
            } else if (Plasmoid.location === PlasmaCore.Types.LeftEdge) {
                return "arrow-right-symbolic";
            } else if (Plasmoid.location === PlasmaCore.Types.RightEdge) {
                return "arrow-left-symbolic";
            } else {
                return "arrow-up-symbolic";
            }
        }

        isMask: true
        color: Kirigami.Theme.textColor
        roundToIconSize: false
        active: false
        fallback: ""
        scale: arrowTap.pressed ? 0.9 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.OutCubic
            }
        }
        rotation: tooltip.trayState.overflowSessionOpen ? 180 : 0
        Behavior on rotation {
            RotationAnimation {
                duration: tooltip.arrowAnimationDuration
                direction: RotationAnimation.Shortest
            }
        }

        source: {
            const nativeFile = NativeAssets.locateCached(
                "windows-modern/native-assets/icons/actions/" + arrowRole + ".svg",
                rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile));
            return nativeFile.length > 0 ? nativeFile : arrowRole;
        }
    }
}
