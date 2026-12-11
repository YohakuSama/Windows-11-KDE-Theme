/*
    SPDX-FileCopyrightText: 2011 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2020 Konrad Materka <materka@gmail.com>
    SPDX-FileCopyrightText: 2026 Nathaniel Krebs <areyoufeelingitnowmrkrebs@gmail.com>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts

import org.kde.draganddrop as DnD
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as BatteryBackend
import org.kde.plasma.private.batterymonitor as BatteryMonitor
import "js/trayMetrics.js" as TrayMetrics
import "js/controlMetrics.js" as ControlMetrics
import "js/colorType.js" as ColorType
import "js/funcs.js" as Funcs
import "js/popupGeometry.js" as PopupGeometry
import "components" as Components
import "components/volume" as Volume

ContainmentItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool reverseLayout: Plasmoid.configuration.reverseIconOrder
    property Item hoveredQuickSetting: null
    property Item pressedQuickSetting: null
    property Item quickSettingsOrigin: null
    readonly property var panelWindow: root.Window.window
    readonly property rect panelGeometry: panelWindow
        ? Qt.rect(panelWindow.x, panelWindow.y, panelWindow.width, panelWindow.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect effectiveScreenGeometry: PopupGeometry.resolveScreenGeometry(
        panelWindow, Plasmoid.containment, Plasmoid.screenGeometry)
    readonly property real panelExtent: Math.max(0, vertical
        ? (panelGeometry.width || root.width) : (panelGeometry.height || root.height))
    onPanelGeometryChanged: {
        if ((dialog && dialog.visible) || (overflowDialog && overflowDialog.visible))
            systemTrayState.expanded = false;
        if (runLoader.item) runLoader.item.close();
    }

    // Native palette changes from all panels converge on the shell's
    // single appearance monitor; QML no longer launches its own helper.
    readonly property color nativeAccent: Kirigami.Theme.highlightColor
    readonly property color nativeFocus: Kirigami.Theme.focusColor
    readonly property color nativeBackground: Kirigami.Theme.backgroundColor
    readonly property bool darkPanel: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
                                      === Kirigami.ColorUtils.Light
    onNativeAccentChanged: Plasmoid.requestAppearanceSync()
    onNativeFocusChanged: Plasmoid.requestAppearanceSync()
    onNativeBackgroundChanged: Plasmoid.requestAppearanceSync()

    function panelAnchorForApplet(applet) {
        const revision = tasksGrid.delegateRevision;
        if (applet) {
            for (let i = 0; i < tasksGrid.count; ++i) {
                const cell = tasksGrid.itemAtIndex(i);
                if (cell && cell.item?.applet === applet) return cell;
            }
        }
        return null;
    }

    function syncTrayPopups() {
        const wantOverflow = systemTrayState.overflowOpen;
        const wantMain = systemTrayState.expanded && !wantOverflow;
        if (!wantMain && dialog.visible)
            dialog.openForState();
        if (!wantOverflow && overflowDialog.visible)
            overflowDialog.openForState();
        // A visible window already owns its slide and blur state; refresh its
        // anchor, disarm the 180ms focus-loss timer, and reclaim focus on
        // in-place route switches without re-entering the show path.
        if (wantMain) {
            if (!dialog.visible)
                dialog.openForState();
            else
                dialog.refreshOpenState();
        }
        if (wantOverflow) {
            if (!overflowDialog.visible)
                overflowDialog.openForState();
            else
                overflowDialog.refreshOpenState();
        }
    }

    Layout.minimumWidth: vertical ? Kirigami.Units.iconSizes.small : mainLayout.implicitWidth
    Layout.minimumHeight: vertical ? mainLayout.implicitHeight : Kirigami.Units.iconSizes.small

    LayoutMirroring.enabled: !vertical && ((Application.layoutDirection === Qt.RightToLeft) !== reverseLayout)
    LayoutMirroring.childrenInherit: true

    readonly property alias systemTrayState: systemTrayState
    readonly property int itemSize: TrayMetrics.iconSize(vertical ? width : height, Plasmoid.configuration.scaleIconsToFit)
    readonly property int trayCellLength: TrayMetrics.cellLength(itemSize, false, Plasmoid.configuration.iconSpacing)
    readonly property int coreItemSize: TrayMetrics.coreIconSize(vertical ? width : height, Plasmoid.configuration.scaleIconsToFit)
    readonly property int coreNativeRenderSize: TrayMetrics.coreRenderSize(coreItemSize)
    readonly property int systemCellLength: TrayMetrics.coreCellLength(itemSize, coreItemSize, Plasmoid.configuration.iconSpacing)
    BatteryBackend.BatteryControlModel { id: panelBattery }
    BatteryMonitor.PowerProfilesControl { id: panelPowerProfiles }
    Volume.OutputSink { id: panelAudio }
    readonly property var panelAudioSink: panelAudio.sink
    TextMetrics {
        id: batteryPercentMetrics
        text: i18n("%1%", Math.max(0, Math.round(root.panelBatteryPercent)))
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: 12
        font.features: { "tnum": 1 }
    }
    readonly property bool panelHasBattery: panelBattery.hasCumulative
    readonly property real panelBatteryPercent: Funcs.boundedBatteryPercent(panelBattery.percent)
    readonly property bool panelBatteryPercentKnown: panelHasBattery && panelBatteryPercent >= 0
    readonly property bool panelBatteryPluggedIn: panelBattery.pluggedIn
    readonly property bool panelBatteryCharging: panelBatteryPluggedIn
        && panelBattery.state === BatteryBackend.BatteryControlModel.Charging
    readonly property bool panelBatteryFull: panelBatteryPluggedIn
        && (panelBattery.state === BatteryBackend.BatteryControlModel.FullyCharged
            || (panelBatteryPercent >= 99.5 && !panelBatteryCharging))
    readonly property bool panelPowerSaver: panelPowerProfiles.activeProfile === "power-saver"
    readonly property bool showPanelBatteryPercentage: !vertical
        && Plasmoid.configuration.showBatteryPercentage && panelBatteryPercentKnown
    // KDE Kirigami SVG rasterization optical calibration: render 17 DIP (21.25x17 DIP
    // rectangular cell at Sysbatt.ttf's 1.25:1 ratio, 31x21px ink at 150%) so tray
    // status pictograms match Windows 11 26H2 while IME & Bell stay slightly larger.
    readonly property int batteryGlyphSize: vertical
        ? Math.max(1, Math.min(coreItemSize, Math.floor(width / 1.25)))
        : TrayMetrics.panelStatusGlyphExtent(coreItemSize, height)
    readonly property int batteryPercentageWidth: Math.ceil(batteryPercentMetrics.advanceWidth)
    readonly property int batteryContentWidth: panelHasBattery
        ? Math.ceil(batteryGlyphSize * 1.25) + (showPanelBatteryPercentage ? 4 + batteryPercentageWidth : 0)
        : coreItemSize

    readonly property alias visibleLayout: tasksGrid
    readonly property alias hiddenLayout: overflowItemsView.layout
    readonly property bool oneRowOrColumn: true

    readonly property alias hiddenModel: hiddenModel

    Component.onCompleted: {
        // We need all the plasmoiditems to be there for correct working of shortcuts.
        // Instantiators create the plasmoiditems: ensure this is done after
        // this containmentitem actually  exists so they can be immediately parented properly
        // set active and not the model, as this will cause an assert deep in Qt
        activeInstantiator.active = true;
        hiddenInstantiator.active = true;
        deviceInstantiator.active = true;
        Plasmoid.registerShellShortcuts(root);
        Plasmoid.startAppearanceMonitoring();
    }

    Connections {
        target: Plasmoid
        ignoreUnknownSignals: true
        function onActivated() {
            root.quickSettingsOrigin = null;
            systemTrayState.toggleHome(false);
        }
        function onDestroyedChanged() {
            if (Plasmoid.destroyed) {
                systemTrayState.expanded = false;
                if (runLoader.item)
                    runLoader.item.close();
            }
        }
        function onRunDialogRequested() {
            systemTrayState.expanded = false;
            if (runLoader.item) {
                if (runLoader.item.opened)
                    runLoader.item.close();
                else
                    runLoader.item.open(Plasmoid.runDialogArea(root));
            } else {
                runLoader.active = true;
            }
        }
        function onClipboardHistoryRequested() {
            const applet = Plasmoid.appletForPluginId("org.kde.plasma.clipboard");
            if (!applet) return;
            if (systemTrayState.expanded && systemTrayState.activeApplet === applet) {
                systemTrayState.expanded = false;
                if (typeof Plasmoid.restoreShellPopupFocus === "function")
                    Plasmoid.restoreShellPopupFocus();
                return;
            }
            systemTrayState.setActiveApplet(applet, undefined, "panel");
        }
    }

    // Allocate the window only when the user first invokes Win+R.
    Loader {
        id: runLoader
        active: false
        sourceComponent: Components.RunDialog {
            commandRunner: Plasmoid
            commandHistory: Plasmoid.configuration.runCommandHistory
            onHistoryUpdated: next => { Plasmoid.configuration.runCommandHistory = next; }
            onClosed: {
                if (typeof Plasmoid.restoreShellPopupFocus === "function")
                    Plasmoid.restoreShellPopupFocus();
            }
        }
        onLoaded: item.open(Plasmoid.runDialogArea(root))
    }

    KItemModels.KSortFilterProxyModel {
        id: activeModel
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) => {
            let value = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
            return value === PlasmaCore.Types.ActiveStatus;
        }
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel // avoid unnecessary binding, it causes loops
    }

    KItemModels.KSortFilterProxyModel {
        id: hiddenModel
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) => {
            let value = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
            return value === PlasmaCore.Types.PassiveStatus
        }
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel // avoid unnecessary binding, it causes loops
    }

    // Device Notifier can be completely hidden while idle. Keep its expansion
    // listener attached to the native applet across all tray status changes,
    // including the hotplug transition that creates its visible icon.
    KItemModels.KSortFilterProxyModel {
        id: deviceModel
        filterRoleName: "itemId"
        filterRowCallback: (sourceRow, sourceParent) =>
            sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole)
                === "org.kde.plasma.devicenotifier"
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel
    }

    Instantiator {
        id: deviceInstantiator
        active: false
        model: deviceModel
        delegate: QtObject {
            id: deviceObserver
            required property QtObject applet

            function adoptExpansion() {
                if (applet && applet.expanded)
                    systemTrayState.setActiveApplet(applet, undefined, "panel");
            }

            onAppletChanged: adoptExpansion()
            Component.onCompleted: adoptExpansion()

            readonly property Connections nativeExpansion: Connections {
                target: deviceObserver.applet
                function onExpandedChanged(expanded: bool) {
                    if (expanded)
                        deviceObserver.adoptExpansion();
                }
            }
        }
    }

    Instantiator {
        id: hiddenInstantiator
        // It's important that those are inactive at creation time
        // to not create plasmoiditems too soon
        active: false
        model: hiddenModel
        delegate: Connections {
            required property QtObject applet
            required property int row
            required property string itemId
            target: itemId === "org.kde.plasma.devicenotifier" ? null : applet
            function onExpandedChanged(expanded: bool) {
                if (expanded) {
                    // Hidden status alone does not mean the user opened the grid.
                    // A shortcut can activate an applet while the grid is closed.
                    systemTrayState.setActiveApplet(applet, row,
                        systemTrayState.overflowOpen ? "overflow" : "panel")
                }
            }
        }
    }

    Instantiator {
        id: activeInstantiator
        active: false
        model:activeModel
        delegate: Connections {
            required property QtObject applet
            required property int row
            required property string itemId
            target: itemId === "org.kde.plasma.devicenotifier" ? null : applet
            function onExpandedChanged(expanded: bool) {
                if (expanded) {
                    systemTrayState.setActiveApplet(applet, row, "panel")
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent

        onWheel: wheel => {
            // Don't propagate unhandled wheel events
            wheel.accepted = true;
        }

        SystemTrayState {
            id: systemTrayState
            popupVisible: dialog.visible || overflowDialog.visible
            onHostExpansionRequested: value => { root.expanded = value; }
        }

        Connections {
            target: root
            function onExpandedChanged() {
                systemTrayState.reconcileHostExpansion(root.expanded);
            }
        }

        DnD.DropArea {
            id: trayDropArea
            anchors.fill: parent

            preventStealing: true

            /** Extracts the name of the system tray applet in the drag data if present
            * otherwise returns null*/
            function systemTrayAppletName(event) {
                if (event.mimeData.formats.indexOf("text/x-plasmoidservicename") < 0) {
                    return null;
                }
                const plasmoidId = event.mimeData.getDataAsByteArray("text/x-plasmoidservicename");

                if (!Plasmoid.isSystemTrayApplet(plasmoidId)) {
                    return null;
                }
                return plasmoidId;
            }

            onDragEnter: event => {
                if (!trayDropArea.systemTrayAppletName(event)) {
                    event.ignore();
                }
            }

            onDrop: event => {
                const plasmoidId = trayDropArea.systemTrayAppletName(event);
                if (!plasmoidId) {
                    event.ignore();
                    return;
                }

                if (Plasmoid.configuration.extraItems.indexOf(plasmoidId) < 0) {
                    const extraItems = Plasmoid.configuration.extraItems;
                    extraItems.push(plasmoidId);
                    Plasmoid.configuration.extraItems = extraItems;
                }
            }
        }


        // Draw one rounded background per contiguous run of real system
        // cells, behind the delegates. No independently rounded hover tiles.
        // Use actual layout geometry, not model indices or guessed margins.
        Item {
            id: quickSettingsHighlight
            objectName: "wmQuickSettingsHighlight"
            anchors.fill: parent
            z: -1
            visible: root.hoveredQuickSetting !== null || systemTrayState.quickSettingsSessionOpen
            readonly property var runs: {
                const revision = tasksGrid.delegateRevision;
                const cells = [];
                for (let i = 0; i < tasksGrid.count; ++i) {
                    const item = tasksGrid.itemAtIndex(i);
                    if (!item) continue;
                    cells.push({
                        systemGroup: item.item ? !!item.item.groupedQuickSettings : item.systemGroup,
                        x: mainLayout.x + tasksGrid.x + item.x,
                        y: mainLayout.y + tasksGrid.y + item.y,
                        width: item.width, height: item.height
                    });
                }
                return TrayMetrics.groupRects(cells, root.vertical);
            }
            Repeater {
                model: quickSettingsHighlight.runs
                delegate: Rectangle {
                    id: qsGroupTile
                    required property var modelData
                    objectName: "wmQuickSettingsGroupBackground"
                    readonly property var hoverRect: TrayMetrics.groupHoverRect(modelData, root.panelExtent, root.vertical)
                    x: hoverRect.x
                    y: hoverRect.y
                    width: hoverRect.width
                    height: hoverRect.height
                    radius: ControlMetrics.controlCornerRadius
                    property bool closingGroupPress: false
                    readonly property bool isGroupActive: systemTrayState.quickSettingsSessionOpen
                    onIsGroupActiveChanged: {
                        root.hoveredQuickSetting = null;
                        if (!isGroupActive)
                            closingGroupPress = false;
                    }
                    readonly property bool isGroupPressed: root.pressedQuickSetting !== null
                    onIsGroupPressedChanged: {
                        if (isGroupPressed && isGroupActive)
                            closingGroupPress = true;
                    }
                    readonly property bool isGroupHovered: !closingGroupPress && root.hoveredQuickSetting !== null
                    readonly property bool visibleState: isGroupActive || isGroupHovered || isGroupPressed
                    readonly property color restFadeFill: ControlMetrics.taskbarTileFill(root.darkPanel, false, true, false, false)
                    property color lastFillColor: restFadeFill
                    property color lastStrokeColor: ControlMetrics.taskbarTileStroke(root.darkPanel, false, true, false, false)
                    readonly property color targetFill: ControlMetrics.taskbarTileFill(
                        root.darkPanel, isGroupActive, isGroupHovered, isGroupPressed, false)
                    readonly property color targetStroke: ControlMetrics.taskbarTileStroke(
                        root.darkPanel, isGroupActive, isGroupHovered, isGroupPressed, false)
                    onTargetFillChanged: if (visibleState) lastFillColor = closingGroupPress ? restFadeFill : targetFill
                    onTargetStrokeChanged: if (visibleState) lastStrokeColor = targetStroke
                    Component.onCompleted: {
                        if (visibleState) {
                            lastFillColor = targetFill;
                            lastStrokeColor = targetStroke;
                        }
                    }
                    opacity: visibleState ? 1 : 0
                    visible: opacity > 0.01
                    color: visibleState ? targetFill : lastFillColor
                    border.width: opacity > 0.01 ? 1 : 0
                    border.color: visibleState ? targetStroke : lastStrokeColor
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on color { enabled: qsGroupTile.visibleState; ColorAnimation { duration: Kirigami.Units.shortDuration } }
                }
            }
        }

        // Invisible-to-input item with the exact geometry of the system
        // button group, not the entire tray (which may include many icons).
        Item {
            id: quickSettingsAnchor
            readonly property var run: {
                const runs = quickSettingsHighlight.runs;
                const origin = root.quickSettingsOrigin;
                const point = origin ? origin.mapToItem(root, origin.width / 2, origin.height / 2) : null;
                return TrayMetrics.anchorRun(runs, point, root.vertical,
                    !root.vertical && root.LayoutMirroring.enabled);
            }
            x: run ? run.x : 0
            y: run ? run.y : 0
            width: run ? run.width : root.width
            height: run ? run.height : root.height
        }

        //Main Layout
        GridLayout {
            id: mainLayout

            rowSpacing: 0
            columnSpacing: 0
            anchors.fill: parent

            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight

            // A tray contains a small finite list of live applets. Repeater
            // preserves every delegate while a one-row layout allows the
            // Windows system group to use narrower cells than third-party SNI.
            GridLayout {
                id: tasksGrid

                Layout.row: root.vertical && !root.reverseLayout ? 1 : 0
                Layout.column: root.vertical ? 0 : 1
                Layout.alignment: Qt.AlignCenter
                rows: root.vertical ? Math.max(1, trayItems.count) : 1
                columns: root.vertical ? 1 : Math.max(1, trayItems.count)
                rowSpacing: 0
                columnSpacing: 0

                readonly property int count: trayItems.count
                property int delegateRevision: 0
                readonly property int rowsOrColumns: 1
                readonly property int itemSize: root.itemSize
                function itemAtIndex(index) {
                    return index >= 0 && index < trayItems.count ? trayItems.itemAt(index) : null;
                }

                Repeater {
                    id: trayItems
                    model: activeModel
                    onItemAdded: (index, item) => tasksGrid.delegateRevision++
                    onItemRemoved: (index, item) => tasksGrid.delegateRevision++

                    delegate: ItemLoader {
                        id: delegate

                        trayRoot: root
                        trayState: systemTrayState
                        preloadHost: preloadedStorage
                        popupContentItem: expandedRepresentation

                        readonly property string loadedItemId: item?.itemId || model.itemId || ""
                        readonly property bool systemGroup: TrayMetrics.isQuickSettings(loadedItemId)
                        readonly property bool batteryCell: loadedItemId === "org.kde.plasma.battery"
                        readonly property int contentLength: batteryCell && !root.vertical
                            ? root.batteryContentWidth : root.coreItemSize
                        // The shared 16 DIP image + 4 DIP padding on each side
                        // already gives the 24 DIP native system-icon cell.
                        readonly property int panelSystemCellMinLength: root.systemCellLength
                        readonly property int baseSystemCellLength: batteryCell && !root.vertical
                            ? Math.max(panelSystemCellMinLength, TrayMetrics.paddedCoreContentLength(contentLength))
                            : panelSystemCellMinLength
                        leadingSystemInset: {
                            const revision = tasksGrid.delegateRevision;
                            const previous = tasksGrid.itemAtIndex(index - 1);
                            return TrayMetrics.systemEdgeInset(systemGroup,
                                !!previous && previous.systemGroup, baseSystemCellLength, contentLength,
                                root.vertical ? 10 : 8);
                        }
                        trailingSystemInset: {
                            const revision = tasksGrid.delegateRevision;
                            const next = tasksGrid.itemAtIndex(index + 1);
                            return TrayMetrics.systemEdgeInset(systemGroup,
                                !!next && next.systemGroup, baseSystemCellLength, contentLength,
                                root.vertical ? 10 : 8);
                        }
                        readonly property int cellLength: systemGroup
                            ? leadingSystemInset + baseSystemCellLength + trailingSystemInset
                            : root.trayCellLength
                        readonly property int positionIndex: TrayMetrics.visualIndex(index, trayItems.count,
                            root.vertical, root.reverseLayout)

                        Layout.row: root.vertical ? positionIndex : 0
                        Layout.column: root.vertical ? 0 : positionIndex
                        Layout.preferredWidth: root.vertical ? root.width : cellLength
                        Layout.preferredHeight: root.vertical ? cellLength : root.height
                        Layout.minimumWidth: Layout.preferredWidth
                        Layout.maximumWidth: Layout.preferredWidth
                        Layout.minimumHeight: Layout.preferredHeight
                        Layout.maximumHeight: Layout.preferredHeight

                        // Preserve native keyboard stacking after model changes.
                        Component.onCompleted: {
                            const previous = tasksGrid.itemAtIndex(index - 1);
                            if (previous) {
                                Plasmoid.stackItemBefore(delegate, previous);
                            } else {
                                const next = tasksGrid.itemAtIndex(index + 1);
                                if (next)
                                    Plasmoid.stackItemAfter(delegate, next);
                            }
                        }
                    }
                }
            }

            ExpanderArrow {
                id: expander

                trayState: systemTrayState
                onResetHiddenSelectionRequested: root.hiddenLayout.currentIndex = -1

                Layout.row: root.vertical && root.reverseLayout ? 1 : 0
                Layout.column: 0

                Layout.fillWidth: vertical
                Layout.fillHeight: !vertical
                Layout.alignment: vertical ? Qt.AlignVCenter : Qt.AlignHCenter
                panelExtent: root.panelExtent
                iconSize: Math.min(16, root.itemSize)
                cellLength: root.trayCellLength
                visible: root.hiddenLayout.itemCount > 0
                onVisibleChanged: {
                    if (!visible && systemTrayState.overflowOpen)
                        systemTrayState.expanded = false;
                }
            }
        }

        Timer {
            id: expandedSync
            interval: 100
            onTriggered: if (!dialog.visible && !overflowDialog.visible) systemTrayState.expanded = false;
        }

        // Dialog's default property is its single QQuickItem mainItem.
        // Nonvisual helpers belong to the owning item, not that property.
        Connections {
            target: systemTrayState
            // Opening/switching waits for the current state transaction to
            // finish; closing is synchronous, before the outgoing page resets.
            function onPopupClosing() { root.syncTrayPopups(); }
            function onMainPopupClosing() {
                if (dialog.visible)
                    dialog.visible = false;
            }
            function onOverflowPopupClosing() {
                if (overflowDialog.visible)
                    overflowDialog.visible = false;
            }
            function onExpandedChanged() {
                if (systemTrayState.expanded) Qt.callLater(root.syncTrayPopups);
            }
            function onOverflowOpenChanged() { Qt.callLater(root.syncTrayPopups); }
            function onRouteActivated() { Qt.callLater(root.syncTrayPopups); }
        }
        Connections {
            target: Plasmoid
            ignoreUnknownSignals: true
            function onPopupBlurPreferencesChanged() {
                if (overflowDialog.visible) {
                    overflowContent.splitAcrylic = false;
                    overflowContent.applyOverflowBlur(true, false);
                }
            }
        }
        Timer {
            id: geometryProbe
            interval: 180
            repeat: true
            property int attempts: 0
            onTriggered: {
                if (!dialog.visible) { stop(); return; }
                attempts++;
                const ok = Math.abs(dialog.width - dialog.wantedWidth) <= 2
                    && Math.abs(dialog.height - dialog.wantedHeight) <= 2
                    && expandedRepresentation.height >= expandedRepresentation.popupHeight - 2;
                if (ok || attempts >= 3) {
                    console.info("WM_POPUP tray", ok ? "OK" : "SIZE_MISMATCH",
                        dialog.width, dialog.height, expandedRepresentation.width,
                        expandedRepresentation.height, "expected", dialog.wantedWidth, dialog.wantedHeight);
                    stop();
                }
            }
        }

        // Anchor to the selected tray item, but measure the perpendicular
        // gap from the actual panel edge, just like Start and the clock.
        Item {
            id: trayPopupAnchor
            readonly property Item appletAnchor: root.panelAnchorForApplet(systemTrayState.activeApplet)
            // A newly connected device may expand before its tray delegate
            // has a window and a positive layout size. Use the existing
            // system group anchor until that delegate is ready.
            readonly property Item target: systemTrayState.overflowMode && expander.visible ? expander
                : systemTrayState.quickSettingsRoute || !systemTrayState.activeApplet
                    || expandedRepresentation.quickDetail ? quickSettingsAnchor
                : appletAnchor && appletAnchor.visible && appletAnchor.Window.window
                    && appletAnchor.width > 0 && appletAnchor.height > 0
                    ? appletAnchor : quickSettingsAnchor
            parent: root
            width: 0
            height: 0

            function sync() {
                if (!target || !target.Window.window || !target.visible
                        || target.width <= 0 || target.height <= 0) return false;
                const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                    : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                    : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                    : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
                const pos = target.mapToGlobal(0, 0);
                const offset = PopupGeometry.normalOffset(edge, root.panelGeometry,
                    {x: pos.x, y: pos.y, width: target.width, height: target.height});
                const local = target.mapToItem(root, 0, 0);
                const nextX = local.x + offset.x;
                const nextY = local.y + offset.y;
                const changed = x !== nextX || y !== nextY
                    || width !== target.width || height !== target.height;
                x = nextX;
                y = nextY;
                width = target.width;
                height = target.height;
                if (changed && dialog.visible)
                    dialog.useAlternateAnchor = !dialog.useAlternateAnchor;
                return true;
            }
            function syncVisible() {
                if (dialog.visible && systemTrayState.expanded && !systemTrayState.overflowOpen)
                    sync();
            }
            onTargetChanged: Qt.callLater(syncVisible)
        }
        Item {
            id: trayPopupAnchorAlt
            parent: root
            anchors.fill: trayPopupAnchor
        }

        Item {
            id: overflowPopupAnchor
            parent: root
            width: 0
            height: 0

            function sync() {
                const target = expander.visible ? expander : null;
                if (!target || !target.Window.window || target.width <= 0 || target.height <= 0)
                    return false;
                const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                    : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                    : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                    : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
                const pos = target.mapToGlobal(0, 0);
                const offset = PopupGeometry.normalOffset(edge, root.panelGeometry,
                    {x: pos.x, y: pos.y, width: target.width, height: target.height});
                const local = target.mapToItem(root, 0, 0);
                x = local.x + offset.x;
                y = local.y + offset.y;
                width = target.width;
                height = target.height;
                return true;
            }
        }

        // Dedicated native popup for the Windows 11 overflow grid ("^") so switching
        // between Quick Settings (Win+A) and Show Hidden Icons never shares or steals
        // a closing Wayland surface.
        PlasmaCore.Dialog {
            id: overflowDialog
            objectName: "overflowPopupWindow"
            type: PlasmaCore.Dialog.AppletPopup
            flags: Qt.Dialog
            visualParent: overflowPopupAnchor
            location: Plasmoid.location
            // The anchor already includes the reference panel gap. Do not
            // also shrink the available screen rectangle by that distance.
            floating: 0
            backgroundHints: PlasmaCore.Dialog.NoBackground
            readonly property bool coordinatedPopup: typeof Plasmoid.prepareShellPopup === "function"
            hideOnWindowDeactivate: !coordinatedPopup && !Plasmoid.configuration.pin
            property bool wmKeepOnDeactivate: Plasmoid.configuration.pin
            visible: false
            width: overflowContent.popupWidth
            height: overflowContent.popupHeight
            minimumWidth: overflowContent.popupWidth
            maximumWidth: overflowContent.popupWidth
            minimumHeight: overflowContent.popupHeight
            maximumHeight: overflowContent.popupHeight
            function closeCoordinatedPopup() {
                overflowDialog.applyPanelSlide();
                if (systemTrayState.overflowOpen)
                    systemTrayState.expanded = false;
                else if (overflowDialog.visible)
                    overflowDialog.visible = false;
            }
            function applyPanelSlide() {
                if (typeof Plasmoid.setPanelPopupSlide !== "function")
                    return;
                const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                    : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                    : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                    : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
                const offset = PopupGeometry.panelSlideOffset(
                    edge, root.effectiveScreenGeometry, root.panelGeometry, root.panelExtent);
                Plasmoid.setPanelPopupSlide(overflowContent, Plasmoid.location, offset);
            }
            function openForState() {
                if (systemTrayState.overflowOpen) {
                    if (!overflowPopupAnchor.sync()) {
                        systemTrayState.expanded = false;
                        return;
                    }
                    expandedSync.stop();
                    if (overflowDialog.coordinatedPopup)
                        Plasmoid.prepareShellPopup("tray", overflowDialog);
                    overflowDialog.applyPanelSlide();
                    overflowContent.applyOverflowBlur(true, true);
                    overflowDialog.visible = true;
                } else {
                    if (overflowDialog.visible)
                        overflowDialog.applyPanelSlide();
                    overflowDialog.visible = false;
                }
            }
            function refreshOpenState() {
                if (!overflowDialog.visible || !systemTrayState.overflowOpen)
                    return;
                if (!overflowPopupAnchor.sync()) {
                    systemTrayState.expanded = false;
                    return;
                }
                expandedSync.stop();
                if (overflowDialog.coordinatedPopup)
                    Plasmoid.prepareShellPopup("tray", overflowDialog);
                overflowContent.applyOverflowBlur(true, false);
                overflowDialog.requestActivate();
                Qt.callLater(() => {
                    if (!overflowDialog.visible || !systemTrayState.overflowOpen) return;
                    overflowItemsView.layout.forceActiveFocus();
                });
            }
            onWidthChanged: if (overflowDialog.visible) {
                overflowPopupAnchor.sync();
                overflowDialog.applyPanelSlide();
            }
            onHeightChanged: if (overflowDialog.visible) {
                overflowPopupAnchor.sync();
                overflowDialog.applyPanelSlide();
            }
            onVisibleChanged: {
                if (!overflowDialog.visible) {
                    if (!overflowContent.allowSplitAcrylic)
                        overflowContent.applyOverflowBlur(false, false);
                    expandedSync.restart();
                } else {
                    expandedSync.stop();
                    overflowDialog.applyPanelSlide();
                    overflowContent.applyOverflowBlur(true, false);
                    overflowDialog.requestActivate();
                    Qt.callLater(() => {
                        if (!overflowDialog.visible || !systemTrayState.overflowOpen) return;
                        overflowItemsView.layout.forceActiveFocus();
                        overflowContent.applyOverflowBlur(true, false);
                    });
                }
            }
            mainItem: Item {
                id: overflowContent
                readonly property rect screenRect: root.effectiveScreenGeometry
                readonly property int availableWidth: PopupGeometry.availableExtent(
                    screenRect.width, root.vertical ? root.panelExtent : 0, 24, 720)
                readonly property int availableHeight: PopupGeometry.availableExtent(
                    screenRect.height, root.vertical ? 0 : root.panelExtent, 24, 720)
                readonly property real uiScale: Math.max(0.35, Math.min(Plasmoid.configuration.scale / 100,
                    availableWidth / TrayMetrics.standardFlyoutWidth,
                    availableHeight / TrayMetrics.quickDetailMinimumHeight))
                readonly property int hiddenItemCount: overflowItemsView.layout.count > 0
                    ? overflowItemsView.layout.count
                    : Math.max(0, root.hiddenModel ? (root.hiddenModel.count ?? 0) : 0)
                readonly property var overflowMetrics: TrayMetrics.overflowGeometry(
                    availableWidth, availableHeight, uiScale, hiddenItemCount)
                readonly property int popupWidth: Math.max(1, Math.min(availableWidth, overflowMetrics.width))
                readonly property int popupHeight: Math.max(1, Math.min(availableHeight, overflowMetrics.height))
                readonly property bool allowSplitAcrylic: (Plasmoid.containmentDisplayHints
                    & PlasmaCore.Types.ContainmentPrefersOpaqueBackground) === 0
                readonly property bool darkPopup: ColorType.isDark(Kirigami.Theme.backgroundColor)
                property bool splitAcrylic: false
                property alias wmPopupAcrylicActive: overflowContent.splitAcrylic

                implicitWidth: popupWidth
                implicitHeight: popupHeight
                width: implicitWidth
                height: implicitHeight
                Layout.minimumWidth: popupWidth
                Layout.preferredWidth: popupWidth
                Layout.maximumWidth: popupWidth
                Layout.minimumHeight: popupHeight
                Layout.preferredHeight: popupHeight
                Layout.maximumHeight: popupHeight

                function applyOverflowBlur(force = false, preOpen = false) {
                    void force;
                    if (!overflowDialog.visible && !preOpen) {
                        if (!overflowContent.allowSplitAcrylic) {
                            overflowContent.splitAcrylic = false;
                            Plasmoid.setSplitPopupBlur(overflowContent, overflowSurface, overflowSurface, overflowSurface.radius, false);
                        }
                        return;
                    }
                    overflowContent.splitAcrylic = Plasmoid.setSplitPopupBlur(overflowContent,
                        overflowSurface, overflowSurface, overflowSurface.radius, overflowContent.allowSplitAcrylic);
                }
                onWidthChanged: if (overflowDialog.visible) overflowContent.applyOverflowBlur(false, false)
                onHeightChanged: if (overflowDialog.visible) overflowContent.applyOverflowBlur(false, false)
                onAllowSplitAcrylicChanged: {
                    if (!overflowContent.allowSplitAcrylic) overflowContent.splitAcrylic = false;
                    overflowContent.applyOverflowBlur(true, false);
                }

                Rectangle {
                    id: overflowSurface
                    objectName: "wmOverflowCard"
                    anchors.fill: parent
                    radius: Math.max(4, Math.round(ControlMetrics.overlayCornerRadius * overflowContent.uiScale))
                    // SystemTrayResources.xbf: use the native overflow brush's
                    // fallback when compositor Acrylic is unavailable.
                    color: overflowContent.splitAcrylic
                        ? ColorType.cardFill(overflowContent.darkPopup, true)
                        : ColorType.popupSurface(overflowContent.darkPopup)
                    border.width: 1
                    border.color: ColorType.cardBorder(overflowContent.darkPopup)
                    z: -1
                }

                HiddenItemsView {
                    id: overflowItemsView
                    anchors.fill: parent
                    anchors.margins: overflowContent.overflowMetrics.inset
                    trayRoot: root
                    trayState: systemTrayState
                    overflowModel: root.hiddenModel
                    preloadHost: preloadedStorage
                    popupContentItem: expandedRepresentation
                    metrics: overflowContent.overflowMetrics
                    visible: overflowItemsView.layout.itemCount > 0
                    onVisibleChanged: {
                        if (overflowItemsView.visible) {
                            overflowItemsView.layout.forceActiveFocus();
                            systemTrayState.oldVisualIndex = systemTrayState.newVisualIndex = -1;
                        }
                    }
                }

                Keys.onEscapePressed: event => {
                    systemTrayState.expanded = false;
                    if (typeof Plasmoid.restoreShellPopupFocus === "function")
                        Plasmoid.restoreShellPopupFocus();
                    event.accepted = true;
                }

                LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
                LayoutMirroring.childrenInherit: true
            }
        }

        // One shell-role popup, with independent card surfaces when a
        // media session is present. Dialog.NoBackground lets the actual
        // desktop remain visible between cards; no second focus window.
        PlasmaCore.Dialog {
            id: dialog
            objectName: "popupWindow"
            type: PlasmaCore.Dialog.AppletPopup
            flags: Qt.Dialog
            property bool useAlternateAnchor: false
            visualParent: useAlternateAnchor ? trayPopupAnchorAlt : trayPopupAnchor
            location: Plasmoid.location
            floating: PopupGeometry.popupGap()
            // The native tray coordinates focus with Start/Search and clock.
            readonly property bool coordinatedPopup: typeof Plasmoid.prepareShellPopup === "function"
            hideOnWindowDeactivate: !coordinatedPopup && !Plasmoid.configuration.pin
            property bool wmKeepOnDeactivate: Plasmoid.configuration.pin
            visible: false
            function closeCoordinatedPopup() {
                dialog.applyPanelSlide();
                if (!systemTrayState.overflowOpen)
                    systemTrayState.expanded = false;
                else if (dialog.visible)
                    dialog.visible = false;
            }

            // Dialog owns screen placement and frame margins. Explicit
            // content sizes are supplied by the representation itself.
            readonly property int wantedWidth: Math.ceil(expandedRepresentation.popupWidth + margins.left + margins.right)
            readonly property int wantedHeight: Math.ceil(expandedRepresentation.popupHeight + margins.top + margins.bottom)
            function applyPanelSlide() {
                if (typeof Plasmoid.setPanelPopupSlide !== "function")
                    return;
                const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                    : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                    : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                    : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
                const offset = PopupGeometry.panelSlideOffset(
                    edge, root.effectiveScreenGeometry, root.panelGeometry, root.panelExtent);
                Plasmoid.setPanelPopupSlide(expandedRepresentation, Plasmoid.location, offset);
            }
            function openForState() {
                if (systemTrayState.expanded && !systemTrayState.overflowOpen) {
                    if (!trayPopupAnchor.sync() || !dialog.visualParent
                            || !dialog.visualParent.Window.window || !dialog.visualParent.visible) {
                        systemTrayState.expanded = false;
                        return;
                    }
                    expandedSync.stop();
                    if (!systemTrayState.activeApplet && expandedRepresentation)
                        expandedRepresentation.resetQuickSettings();
                    if (dialog.coordinatedPopup)
                        Plasmoid.prepareShellPopup("tray", dialog);
                    dialog.applyPanelSlide();
                    expandedRepresentation.applySplitBlur(true, true);
                    dialog.visible = true;
                    geometryProbe.attempts = 0;
                    geometryProbe.restart();
                } else {
                    if (dialog.visible)
                        dialog.applyPanelSlide();
                    dialog.visible = false;
                }
            }
            function refreshOpenState() {
                if (!dialog.visible || !systemTrayState.expanded || systemTrayState.overflowOpen)
                    return;
                if (!trayPopupAnchor.sync() || !dialog.visualParent
                        || !dialog.visualParent.Window.window || !dialog.visualParent.visible) {
                    systemTrayState.expanded = false;
                    return;
                }
                expandedSync.stop();
                if (dialog.coordinatedPopup)
                    Plasmoid.prepareShellPopup("tray", dialog);
                expandedRepresentation.scheduleSplitBlur(true);
                dialog.requestActivate();
                Qt.callLater(() => {
                    if (!dialog.visible || !systemTrayState.expanded || systemTrayState.overflowOpen) return;
                    expandedRepresentation.focusCurrentPage();
                });
            }

            backgroundHints: expandedRepresentation.customCard ? PlasmaCore.Dialog.NoBackground
                : (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersOpaqueBackground)
                    ? PlasmaCore.Dialog.SolidBackground : PlasmaCore.Dialog.StandardBackground

            onWidthChanged: if (dialog.visible) dialog.applyPanelSlide()
            onHeightChanged: if (dialog.visible) dialog.applyPanelSlide()

            onVisibleChanged: {
                if (!dialog.visible) {
                    geometryProbe.stop();
                    if (expandedRepresentation && !expandedRepresentation.allowSplitAcrylic)
                        expandedRepresentation.scheduleSplitBlur();
                    expandedSync.restart();
                } else {
                    expandedSync.stop();
                    dialog.applyPanelSlide();
                    expandedRepresentation.scheduleSplitBlur(true);
                    dialog.requestActivate();
                    Qt.callLater(() => {
                        if (!dialog.visible || !systemTrayState.expanded || systemTrayState.overflowOpen) return;
                        expandedRepresentation.focusCurrentPage();
                        expandedRepresentation.scheduleSplitBlur(true);
                    });
                }
            }
            mainItem: ExpandedRepresentation {
                id: expandedRepresentation
                trayRoot: root
                trayState: systemTrayState
                popupDialog: dialog
                preloadHost: preloadedStorage
                width: implicitWidth
                height: implicitHeight

                Keys.onEscapePressed: event => {
                    systemTrayState.expanded = false;
                    if (typeof Plasmoid.restoreShellPopupFocus === "function")
                        Plasmoid.restoreShellPopupFocus();
                    event.accepted = true;
                }

                // Being there forces the items to fully load, and they will be reparented in the stack one by one, this item is *never* visible
                // it's important this item is parented to the popup, otherwise the full representation will be reparented every time the popup opens or closes
                Item {
                    id: preloadedStorage
                    visible: false
                }

                LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
                LayoutMirroring.childrenInherit: true
            }
        }
    }
}
