/*
    Action Panel — Windows 11 Quick Settings, separate from tray overflow.
    Existing KDE toggle/slider backends are preserved.
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "components" as Components
import "lib" as Lib
import "js/quickSettingsOrder.js" as Order
import "js/colorType.js" as ColorType
import "js/trayMetrics.js" as TrayMetrics

ColumnLayout {
    id: actionPanel

    signal requestPage(string name)

    property real uiScale: Plasmoid.configuration.scale / 100
    property real availableHeight: Infinity
    property color shellAccent: ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)
    property bool acrylic: false
    property bool editMode: false

    readonly property var editableTileSpecs: [
        {
            tile: airplaneTile,
            configKey: "showAirplane",
            shown: Plasmoid.configuration.showAirplane,
            capable: airplaneTile.available,
            title: i18n("Airplane mode"),
            icon: "network-flightmode-on-symbolic"
        },
        {
            tile: batterySaverTile,
            configKey: "showBatterySaver",
            shown: Plasmoid.configuration.showBatterySaver,
            capable: batterySaverTile.available,
            title: i18n("Energy saver"),
            icon: "wm-energy-saver-symbolic"
        },
        {
            tile: nightLightTile,
            configKey: "showNightLight",
            shown: Plasmoid.configuration.showNightLight,
            capable: nightLightTile.available,
            title: i18n("Night Light"),
            icon: "wm-night-light-symbolic"
        },
        {
            tile: colorSchemeTile,
            configKey: "showColorScheme",
            shown: Plasmoid.configuration.showColorScheme,
            capable: true,
            title: i18n("Dark Mode"),
            icon: "wm-dark-mode-symbolic"
        },
        {
            tile: micTile,
            configKey: "showMicMute",
            shown: Plasmoid.configuration.showMicMute,
            capable: micTile.available,
            title: i18n("Microphone"),
            icon: "microphone-sensitivity-high-symbolic"
        },
        {
            tile: hotspotTile,
            configKey: "showHotspot",
            shown: Plasmoid.configuration.showHotspot,
            capable: hotspotTile.hotspotSupported || hotspotTile.hotspotActive,
            title: i18n("Hotspot"),
            icon: "network-wireless-hotspot-symbolic"
        }
    ]
    readonly property var hiddenAvailableTiles: editableTileSpecs.filter(entry => entry.capable && !entry.shown)

    function setTileShown(configKey, shown) {
        switch (configKey) {
        case "showAirplane":
            Plasmoid.configuration.showAirplane = shown;
            break;
        case "showBatterySaver":
            Plasmoid.configuration.showBatterySaver = shown;
            break;
        case "showNightLight":
            Plasmoid.configuration.showNightLight = shown;
            break;
        case "showColorScheme":
            Plasmoid.configuration.showColorScheme = shown;
            break;
        case "showMicMute":
            Plasmoid.configuration.showMicMute = shown;
            break;
        case "showHotspot":
            Plasmoid.configuration.showHotspot = shown;
            break;
        default:
            break;
        }
    }

    // Outer spacing includes the native KSVG dialog frame when present.
    // The separated media window has no native frame and supplies the
    // same total spacing itself.
    property real frameInset: 0
    readonly property int edgeInset: Math.round(TrayMetrics.quickContentInset * uiScale)
    readonly property int contentInset: Math.max(0, edgeInset - Math.round(frameInset))
    // The grid, slider rows and footer use one outer content edge.
    // Keep the extra right-hand pager in the gutter, outside that edge.
    readonly property int gridBottomGap: Math.round(8 * uiScale)
    readonly property int sliderTopInset: Math.round(8 * uiScale)
    readonly property int sliderBottomInset: Math.round(16 * uiScale)
    readonly property int sliderGap: Math.round(24 * uiScale)
    readonly property int sliderHeight: Math.max(TrayMetrics.quickSliderRowHeight, Math.round(TrayMetrics.quickSliderRowHeight * uiScale))
    readonly property int footerHeight: Math.max(24, Math.round(TrayMetrics.quickFooterHeight * uiScale) - Math.round(frameInset))
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)

    Layout.fillWidth: true
    spacing: 0

    // A pre-map size from the hardware/configuration and tile geometry,
    // not visible children. Qt Layout implicitHeight can be zero while
    // the window is hidden. Reserve a complete first viewport in that case.
    readonly property bool brightnessShown: Plasmoid.configuration.showBrightness && brightnessSlider.displayControlsAvailable
    readonly property bool volumeShown: Plasmoid.configuration.showVolume
    // A QML id must not shadow the slider count used for pre-map sizing.
    readonly property int sliderRowCount: (brightnessShown ? 1 : 0) + (volumeShown ? 1 : 0)
    readonly property int sliderBlockHeight: sliderRowCount > 0 ? sliderTopInset + sliderBottomInset
        + sliderRowCount * sliderHeight + (sliderRowCount - 1) * sliderGap : 0
    readonly property int nominalFixedHeight: edgeInset + gridBottomGap + sliderBlockHeight
        + Math.max(24, Math.round(TrayMetrics.quickFooterHeight * uiScale))
    // This lower bound does not depend on the available height. Media
    // allocation can reserve its space first without a binding cycle.
    readonly property int minimumHomeHeight: nominalFixedHeight
        + Math.max(Math.round(64 * uiScale), toggleViewport.rows > 0 ? toggleViewport.rowHeight : 0)
    readonly property int gridHeight: Math.max(0, Math.min(availableHeight - nominalFixedHeight,
        Math.max(Math.round(64 * uiScale), toggleViewport.viewportHeight)))
    readonly property int nominalHomeHeight: nominalFixedHeight + gridHeight
    readonly property int homeHeight: contentInset + gridHeight + gridBottomGap + sliderBlockHeight + footerHeight

    // Only this viewport scrolls; the sliders and footer remain fixed.
    function resetScroll() {
        editMode = false;
        toggleViewport.cancelDrag();
        toggleViewport.setOffsetImmediately(0);
    }

    onVisibleChanged: {
        if (!visible) {
            editMode = false;
            if (toggleViewport)
                toggleViewport.cancelDrag();
        }
    }

    // The 26H2 reference has page dots and a single directional arrow
    // only when more than two rows are available. No idle scrollbar rail.
    Item {
        id: toggleRow
        Layout.fillWidth: true
        objectName: "wmQuickSettingsTileRow"
        Layout.leftMargin: actionPanel.contentInset
        Layout.rightMargin: actionPanel.contentInset
        Layout.topMargin: actionPanel.contentInset
        Layout.bottomMargin: actionPanel.gridBottomGap
        implicitHeight: actionPanel.gridHeight
        Layout.preferredHeight: implicitHeight
        Layout.minimumHeight: implicitHeight
        Layout.maximumHeight: implicitHeight

        Flickable {
            id: toggleViewport
            anchors.fill: parent
            objectName: "wmQuickSettingsGridViewport"
            readonly property var tiles: [networkTile, bluetoothTile, airplaneTile, batterySaverTile, nightLightTile, colorSchemeTile, micTile, hotspotTile, castTile, accessibilityTile]
            readonly property var knownKeys: tiles.map(tile => tile.orderKey)
            readonly property var availableKeys: tiles.filter(tile => tile.included).map(tile => tile.orderKey)
            readonly property var order: Order.normalizeOrder(
                String(Plasmoid.configuration.quickSettingsOrder || "").split(","), knownKeys)
            readonly property var visibleKeys: Order.visibleOrder(order, availableKeys)
            readonly property int rows: Math.ceil(visibleKeys.length / 3)
            readonly property bool hasMoreRows: maxOffset > 0.5
            readonly property bool mirrored: LayoutMirroring.enabled
            readonly property real rowGap: Math.round(12 * actionPanel.uiScale)
            readonly property real columnGap: Math.max(0, Math.min(Math.round(14 * actionPanel.uiScale), (width - 3) / 2))
            readonly property color shellAccent: actionPanel.shellAccent
            readonly property bool acrylic: actionPanel.acrylic
            readonly property real cellWidth: Math.max(0, (width - 2 * columnGap) / 3)
            // Two caption lines are reserved for every tile, keeping
            // the second row aligned even for a long device name.
            readonly property real rowHeight: networkTile.buttonHeight + networkTile.spacing + networkTile.captionHeight
            readonly property real rowStride: rowHeight + rowGap
            readonly property int visibleRows: rows === 0 ? 0 : Math.max(1, Math.min(2, rows,
                Math.floor((actionPanel.availableHeight - actionPanel.nominalFixedHeight + rowGap) / Math.max(1, rowStride))))
            readonly property real viewportHeight: Math.max(0, visibleRows * rowStride - (rows > 0 ? rowGap : 0))
            readonly property real maxOffset: Math.max(0, contentHeight - height)
            readonly property int pageCount: hasMoreRows
                ? Math.max(2, Math.ceil(rows / Math.max(1, visibleRows))) : 1
            readonly property int currentPage: maxOffset > 0 ? Math.round(contentY / maxOffset * (pageCount - 1)) : 0

            property string dragKey: ""
            property int dropIndex: -1
            property point dragStart: Qt.point(0, 0)
            property point pointerPosition: Qt.point(0, 0)
            property real dragStartOffset: 0
            readonly property real dragOffsetX: pointerPosition.x - dragStart.x
            readonly property real dragOffsetY: pointerPosition.y - dragStart.y + contentY - dragStartOffset
            property bool ready: false

            contentWidth: width
            contentHeight: tileGrid.height
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            pixelAligned: true
            interactive: hasMoreRows && dragKey === ""

            // Mouse drags belong to tile reordering; wheel, touchpad and
            // touchscreen gestures still scroll. Qt 6.9 added this property.
            Component.onCompleted: {
                if ("acceptedButtons" in toggleViewport)
                    toggleViewport.acceptedButtons = Qt.NoButton;
                ready = true;
            }

            function tileForKey(key) {
                return tiles.find(tile => tile.orderKey === key) || null;
            }

            function setOffsetImmediately(offset) {
                pageScrollAnim.stop();
                cancelFlick();
                contentY = Order.clampOffset(offset, maxOffset);
            }

            function settleRows() {
                if (dragKey !== "" || moving || flicking || pageScrollAnim.running) return;
                const next = Order.snapOffset(contentY, rowStride, maxOffset);
                if (Math.abs(next - contentY) > 0.5) setOffsetImmediately(next);
            }
            function page(direction) {
                showPage(Math.max(0, Math.min(pageCount - 1, currentPage + direction)));
            }

            function showPage(index) {
                const targetOffset = Order.clampOffset(Order.snapOffset(pageCount > 1
                    ? index * maxOffset / (pageCount - 1) : 0, rowStride, maxOffset), maxOffset);
                cancelFlick();
                if (Kirigami.Units.shortDuration > 0 && Math.abs(targetOffset - contentY) > 0.5) {
                    pageScrollAnim.stop();
                    pageScrollAnim.from = contentY;
                    pageScrollAnim.to = targetOffset;
                    pageScrollAnim.start();
                } else {
                    setOffsetImmediately(targetOffset);
                }
            }

            NumberAnimation {
                id: pageScrollAnim
                target: toggleViewport
                property: "contentY"
                duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0, 1, 1, 1]
            }

            // WheelHandler can move contentY without emitting movementEnded.
            // Settle after the last delta, without interfering with drag/reorder.
            onContentYChanged: if (ready && dragKey === "" && !pageScrollAnim.running) rowSettle.restart()
            onMovementEnded: settleRows()
            onMaxOffsetChanged: if (ready && dragKey === "") {
                Qt.callLater(() => {
                    if (toggleViewport.dragKey === "" && !toggleViewport.moving)
                        toggleViewport.setOffsetImmediately(toggleViewport.contentY);
                });
            }
            Timer {
                id: rowSettle
                interval: 120
                onTriggered: toggleViewport.settleRows()
            }

            // The same native wheel event filter used by Plasma Kickoff.
            // It handles both the grid and the attached vertical scrollbar,
            // including angle/pixel delta conversion on Wayland.
            Kirigami.WheelHandler {
                target: toggleViewport.hasMoreRows && toggleViewport.dragKey === ""
                    ? toggleViewport : null
                filterMouseEvents: true
                blockTargetWheel: true
                keyNavigationEnabled: false
                verticalStepSize: Math.max(1, toggleViewport.rowStride)
            }

            function ensureVisible(key) {
                const index = visibleKeys.indexOf(key);
                if (index < 0 || dragKey !== "")
                    return;
                const top = Math.floor(index / 3) * rowStride;
                const bottom = top + rowHeight;
                if (top < contentY)
                    setOffsetImmediately(top);
                else if (bottom > contentY + height)
                    setOffsetImmediately(bottom - height);
            }

            function saveMove(key, to) {
                const next = Order.moveVisible(order, availableKeys, key, to);
                if (next.join(",") !== order.join(","))
                    Plasmoid.configuration.quickSettingsOrder = next.join(",");
            }

            function handleTileKey(key, pressedKey, modifiers) {
                const from = visibleKeys.indexOf(key);
                let delta = 0;
                switch (pressedKey) {
                case Qt.Key_Left: delta = mirrored ? 1 : -1; break;
                case Qt.Key_Right: delta = mirrored ? -1 : 1; break;
                case Qt.Key_Up: delta = -3; break;
                case Qt.Key_Down: delta = 3; break;
                case Qt.Key_PageUp: page(-1); return true;
                case Qt.Key_PageDown: page(1); return true;
                default: return false;
                }
                const to = from + delta;
                if (from < 0 || to < 0 || to >= visibleKeys.length)
                    return false;
                if (modifiers & Qt.ControlModifier) {
                    saveMove(key, to);
                    Qt.callLater(() => ensureVisible(key));
                } else {
                    const next = tileForKey(visibleKeys[to]);
                    if (next)
                        next.focusForKeyboard();
                }
                return true;
            }

            function beginDrag(key, position) {
                if (dragKey !== "" || visibleKeys.indexOf(key) < 0)
                    return;
                dragStart = position;
                pointerPosition = position;
                dragStartOffset = contentY;
                dropIndex = visibleKeys.indexOf(key);
                dragKey = key;
                cancelFlick();
            }

            function updateDrag(key, position) {
                if (dragKey !== key)
                    return;
                pointerPosition = position;
                dropIndex = position.y >= 0 && position.y < height
                    ? Order.slotAt(position.x, position.y + contentY, width, rowStride,
                        visibleKeys.length, columnGap, mirrored) : -1;
            }

            function finishDrag(key, position) {
                if (dragKey !== key)
                    return;
                updateDrag(key, position);
                const destination = dropIndex;
                cancelDrag();
                if (destination >= 0)
                    saveMove(key, destination);
                setOffsetImmediately(contentY);
            }

            function cancelDrag(key) {
                if (key !== undefined && dragKey !== key)
                    return;
                dragKey = "";
                dropIndex = -1;
            }

            onVisibleKeysChanged: {
                if (ready) {
                    cancelDrag();
                    Qt.callLater(() => {
                        if (!toggleViewport.dragKey)
                            toggleViewport.setOffsetImmediately(toggleViewport.contentY);
                    });
                }
            }
            // Dragging near the edge reaches later rows without requiring
            // the user to drop the tile and scroll separately.
            Timer {
                interval: 30
                repeat: true
                running: toggleViewport.dragKey !== "" && toggleViewport.hasMoreRows
                onTriggered: {
                    const point = toggleViewport.pointerPosition;
                    if (point.x < 0 || point.x >= toggleViewport.width
                            || point.y < 0 || point.y >= toggleViewport.height)
                        return;
                    const edge = Math.round(20 * actionPanel.uiScale);
                    const direction = point.y < edge ? -1
                        : point.y > toggleViewport.height - edge ? 1 : 0;
                    if (direction !== 0) {
                        toggleViewport.contentY = Order.clampOffset(
                            toggleViewport.contentY + direction * 5 * actionPanel.uiScale,
                            toggleViewport.maxOffset);
                        toggleViewport.updateDrag(toggleViewport.dragKey, point);
                    }
                }
            }

            Item {
                id: tileGrid
                width: toggleViewport.width
                height: Math.max(0, toggleViewport.rows * toggleViewport.rowStride
                    - (toggleViewport.rows > 0 ? toggleViewport.rowGap : 0))
                Components.NetworkToggle {
                    id: networkTile
                    orderKey: "network"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: true
                    visible: included
                    onArrowClicked: actionPanel.requestPage("network")
                }
                Components.BluetoothToggle {
                    id: bluetoothTile
                    orderKey: "bluetooth"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: available
                    visible: included
                    onArrowClicked: actionPanel.requestPage("bluetooth")
                }
                Components.AirplaneToggle {
                    id: airplaneTile
                    orderKey: "airplane"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showAirplane && available
                    visible: included
                }
                Components.BatterySaverToggle {
                    id: batterySaverTile
                    orderKey: "battery-saver"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showBatterySaver && available
                    visible: included
                    onRightClicked: actionPanel.requestPage("battery")
                }
                Components.NightLightToggle {
                    id: nightLightTile
                    orderKey: "night-light"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showNightLight && available
                    visible: included
                }
                Components.ColorSchemeToggle {
                    id: colorSchemeTile
                    orderKey: "color-scheme"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showColorScheme
                    visible: included
                }
                Components.MicMuteToggle {
                    id: micTile
                    orderKey: "microphone"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showMicMute && available
                    visible: included
                }
                Lib.Tile {
                    id: castTile
                    orderKey: "cast"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.castAvailable
                    checkable: false
                    label: i18n("Cast")
                    iconSource: "wm-cast-symbolic"
                    tooltipText: i18n("Connect to wireless display")
                    onClicked: Plasmoid.openCast()
                }
                Lib.Tile {
                    id: accessibilityTile
                    orderKey: "accessibility"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    checkable: false
                    included: Plasmoid.accessibilityAvailable
                    label: i18n("Accessibility")
                    iconSource: "preferences-desktop-accessibility-symbolic"
                    tooltipText: i18n("Accessibility settings")
                    onClicked: KCMUtils.KCMLauncher.openSystemSettings("kcm_access")
                }
                Components.HotspotToggle {
                    id: hotspotTile
                    orderKey: "hotspot"
                    orderView: toggleViewport
                    buttonHeight: Math.round(TrayMetrics.quickToggleHeight * actionPanel.uiScale)
                    included: Plasmoid.configuration.showHotspot && (hotspotSupported || hotspotActive)
                    visible: included
                }

                // Edit mode top-right unpin/hide badges on toggleable tiles
                Repeater {
                    model: actionPanel.editableTileSpecs
                    delegate: Item {
                        id: unpinBadge
                        required property var modelData
                        readonly property Item targetTile: modelData.tile
                        readonly property int badgeExtent: Math.max(18, Math.round(20 * actionPanel.uiScale))
                        readonly property int badgeInset: Math.max(2, Math.round(3 * actionPanel.uiScale))
                        objectName: "wmQuickTileUnpin_" + modelData.configKey
                        visible: actionPanel.editMode && targetTile !== null && targetTile.included
                        width: badgeExtent
                        height: badgeExtent
                        x: targetTile
                            ? (toggleViewport.mirrored
                                ? targetTile.x + badgeInset
                                : targetTile.x + targetTile.width - width - badgeInset)
                            : 0
                        y: targetTile ? targetTile.y + badgeInset : 0
                        z: targetTile && targetTile.reordering ? 12 : 3
                        transform: Translate {
                            x: unpinBadge.targetTile && unpinBadge.targetTile.reordering
                                ? toggleViewport.dragOffsetX : 0
                            y: unpinBadge.targetTile && unpinBadge.targetTile.reordering
                                ? toggleViewport.dragOffsetY : 0
                        }
                        activeFocusOnTab: visible
                        Accessible.role: Accessible.Button
                        Accessible.name: i18n("Unpin %1", modelData.title)
                        Accessible.onPressAction: actionPanel.setTileShown(modelData.configKey, false)
                        Keys.onReturnPressed: event => {
                            if (!event.isAutoRepeat)
                                actionPanel.setTileShown(unpinBadge.modelData.configKey, false);
                        }
                        Keys.onEnterPressed: event => {
                            if (!event.isAutoRepeat)
                                actionPanel.setTileShown(unpinBadge.modelData.configKey, false);
                        }
                        Keys.onSpacePressed: event => {
                            if (!event.isAutoRepeat)
                                actionPanel.setTileShown(unpinBadge.modelData.configKey, false);
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: actionPanel.dark
                                ? (badgeMouse.containsPress ? "#474747"
                                    : (badgeMouse.containsMouse || unpinBadge.activeFocus) ? "#545454" : "#3A3A3A")
                                : (badgeMouse.containsPress ? "#DFDFDF"
                                    : (badgeMouse.containsMouse || unpinBadge.activeFocus) ? "#EDEDED" : "#FFFFFF")
                            border.width: 1
                            border.color: unpinBadge.activeFocus
                                ? actionPanel.shellAccent
                                : ColorType.cardBorder(actionPanel.dark)
                        }

                        Components.NativeGlyph {
                            anchors.centerIn: parent
                            width: Math.max(11, Math.round(12 * actionPanel.uiScale))
                            height: width
                            roleName: "window-unpin-symbolic"
                            fallbackRoleName: "list-remove-symbolic"
                            foreground: Kirigami.Theme.textColor
                        }

                        MouseArea {
                            id: badgeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: actionPanel.setTileShown(unpinBadge.modelData.configKey, false)
                        }

                        PlasmaComponents3.ToolTip {
                            visible: badgeMouse.containsMouse
                            text: i18n("Unpin %1", unpinBadge.modelData.title)
                        }
                    }
                }
            }

            Rectangle {
                readonly property Item destination: toggleViewport.dropIndex >= 0
                    ? toggleViewport.tileForKey(toggleViewport.visibleKeys[toggleViewport.dropIndex]) : null
                visible: toggleViewport.dragKey !== "" && destination !== null
                    && destination.orderKey !== toggleViewport.dragKey
                x: destination ? destination.x : 0
                y: destination ? destination.y : 0
                width: destination ? destination.width : 0
                height: destination ? destination.buttonHeight : 0
                radius: TrayMetrics.quickTileRadius(actionPanel.uiScale)
                color: "transparent"
                border.width: 2
                border.color: actionPanel.shellAccent
                z: 1
            }


        }

        Column {
            id: pageControls
            objectName: "wmQuickSettingsPageControls"
            visible: toggleViewport.hasMoreRows
            // The existing trailing gutter mirrors with the grid, not the
            // tile pitch or the content width.
            width: Math.round(14 * actionPanel.uiScale)
            anchors.left: parent.right
            anchors.leftMargin: Math.round(1 * actionPanel.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(2 * actionPanel.uiScale)

            Repeater {
                model: toggleViewport.pageCount
                delegate: Item {
                    id: pageDot
                    required property int index
                    width: pageControls.width
                    height: Math.round(12 * actionPanel.uiScale)
                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Page %1", index + 1)
                    Accessible.onPressAction: toggleViewport.showPage(index)
                    activeFocusOnTab: true
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) toggleViewport.showPage(index); }
                    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) toggleViewport.showPage(index); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) toggleViewport.showPage(index); }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round((toggleViewport.currentPage === pageDot.index ? 5 : 3) * actionPanel.uiScale)
                        height: width
                        radius: width / 2
                        color: actionPanel.dark ? "#CCCCCC" : "#737373"
                        opacity: toggleViewport.currentPage === pageDot.index || pageDot.activeFocus ? 1 : 0.55
                    }
                    MouseArea { anchors.fill: parent; onClicked: toggleViewport.showPage(pageDot.index) }
                }
            }

            Item {
                id: pageArrow
                width: pageControls.width
                height: Math.round(16 * actionPanel.uiScale)
                readonly property bool atEnd: toggleViewport.contentY >= toggleViewport.maxOffset - 1
                function navigate() { toggleViewport.page(atEnd ? -1 : 1); }
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: atEnd ? i18n("Previous page") : i18n("Next page")
                Accessible.onPressAction: navigate()
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) navigate(); }
                Keys.onEnterPressed: event => { if (!event.isAutoRepeat) navigate(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) navigate(); }
                Components.NativeGlyph {
                    anchors.centerIn: parent
                    width: Math.max(10, Math.round(12 * actionPanel.uiScale))
                    height: width
                    roleName: pageArrow.atEnd ? "wm-quick-page-up-symbolic" : "wm-quick-page-down-symbolic"
                    foreground: actionPanel.dark ? "#CCCCCC" : "#737373"
                }
                MouseArea { anchors.fill: parent; onClicked: pageArrow.navigate() }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
    }

    ColumnLayout {
        id: sliderLayout
        objectName: "wmQuickSettingsSliderRows"
        visible: actionPanel.sliderRowCount > 0
        Layout.fillWidth: true
        // Bind to the actual grid margins, not a separate set of guesses.
        Layout.leftMargin: toggleRow.Layout.leftMargin
        Layout.rightMargin: toggleRow.Layout.rightMargin
        Layout.topMargin: actionPanel.sliderTopInset
        Layout.bottomMargin: actionPanel.sliderBottomInset
        spacing: actionPanel.sliderGap

        Components.BrightnessSlider {
            id: brightnessSlider
            Layout.fillWidth: true
            controlScale: actionPanel.uiScale
            shellAccent: actionPanel.shellAccent
            iconSize: Math.round(TrayMetrics.quickSliderGlyphSize * controlScale)
            visible: actionPanel.brightnessShown
            showArrow: displayControlsAvailable && !brightnessAvailable
            reserveDetailsSpace: true
            Layout.preferredHeight: actionPanel.sliderHeight
            implicitHeight: actionPanel.sliderHeight
            panelScreenGeometry: Plasmoid.screenGeometry
            panelScreenIndex: Plasmoid.containment ? Plasmoid.containment.screen : -1
            onArrowClicked: actionPanel.requestPage("brightness")
            onRightClicked: actionPanel.requestPage("brightness")
        }
        Components.VolumeSlider {
            id: volumeSlider
            Layout.fillWidth: true
            controlScale: actionPanel.uiScale
            shellAccent: actionPanel.shellAccent
            iconSize: Math.round(TrayMetrics.quickSliderGlyphSize * controlScale)
            Layout.preferredHeight: actionPanel.sliderHeight
            implicitHeight: actionPanel.sliderHeight
            visible: actionPanel.volumeShown
            reserveDetailsSpace: true
            onArrowClicked: actionPanel.requestPage("volume")
        }
    }

    Components.Footer {
        Layout.fillWidth: true
        Layout.preferredHeight: actionPanel.footerHeight
        Layout.minimumHeight: actionPanel.footerHeight
        Layout.maximumHeight: actionPanel.footerHeight
        frameInset: actionPanel.frameInset
        uiScale: actionPanel.uiScale
        shellAccent: actionPanel.shellAccent
        popupHost: actionPanel
        editMode: actionPanel.editMode
        hiddenTiles: actionPanel.hiddenAvailableTiles
        showBattery: Plasmoid.configuration.showBattery
        onBatteryClicked: actionPanel.requestPage("battery")
        onEditToggled: actionPanel.editMode = !actionPanel.editMode
        onDoneEditingRequested: actionPanel.editMode = false
        onAddTileRequested: configKey => actionPanel.setTileShown(configKey, true)
    }
}
