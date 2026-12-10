/*
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@koyotic.space>
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.private.bluetooth as PlasmaBt
import org.kde.plasma.plasmoid

import "components" as Components

FocusScope {
    id: mainStack
    focus: true
    required property Item trayRoot
    required property SystemTrayState trayState
    property color shellAccent: Kirigami.Theme.focusColor.a > 0 ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor

    // Defer heavy warm NetworkPage and BluetoothPage prewarming until 1500ms
    // after startup so they do not contend with plasmashell boot; demand-load
    // immediately if opened earlier.
    property bool prewarmReady: false
    Timer {
        id: prewarmTimer
        interval: 1500
        repeat: false
        running: true
        onTriggered: mainStack.prewarmReady = true
    }

    PlasmaNM.NetworkModel { id: sharedNetworkModel }
    PlasmaNM.AppletProxyModel {
        id: sharedAppletProxyModel
        sourceModel: (mainStack.prewarmReady || mainStack.warmNetworkActive) ? sharedNetworkModel : null
    }
    PlasmaNM.Handler { id: sharedNetworkHandler }
    PlasmaNM.AvailableDevices { id: sharedAvailableDevices }
    PlasmaNM.EnabledConnections { id: sharedEnabledConnections }
    PlasmaBt.DevicesProxyModel {
        id: sharedBluetoothDevices
        hideBlockedDevices: true
        sourceModel: (mainStack.prewarmReady || mainStack.warmBluetoothActive)
            ? PlasmaBt.SharedDevicesStateProxyModel : null
    }
    property double lastOpportunisticScanMs: 0
    function triggerOpportunisticWifiScan() {
        if (!sharedAvailableDevices.wirelessDeviceAvailable
            || !sharedEnabledConnections.wirelessHwEnabled
            || !sharedEnabledConnections.wirelessEnabled) {
            return;
        }
        const now = Date.now();
        if (now - lastOpportunisticScanMs >= 6000) {
            lastOpportunisticScanMs = now;
            sharedNetworkHandler.requestScan();
        }
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 12
    Layout.minimumHeight: Kirigami.Units.gridUnit * 12

    readonly property Item activeApplet: trayState.activeApplet
    property Item retainedApplet: null
    property string retainedRouteName: ""
    readonly property Item displayedApplet: trayState.expanded ? activeApplet : retainedApplet
    readonly property string activeRouteName: trayState.expanded
        ? flyoutRouter.flyoutNameForApplet(activeApplet)
        : retainedRouteName
    readonly property bool warmNetworkActive: displayedApplet !== null && activeRouteName === "network"
    readonly property bool warmBluetoothActive: displayedApplet !== null && activeRouteName === "bluetooth"
    onWarmNetworkActiveChanged: if (warmNetworkActive) prewarmReady = true
    onWarmBluetoothActiveChanged: if (warmBluetoothActive) prewarmReady = true

    // Whether the active applet is one we render a themed flyout for.
    readonly property bool themedActive: activeRouteName !== ""
    readonly property Item warmNetworkPage: warmNetworkLoader.item as Item
    readonly property Item warmBluetoothPage: warmBluetoothLoader.item as Item
    readonly property Item currentItem: warmNetworkActive ? warmNetworkPage
        : warmBluetoothActive ? warmBluetoothPage
        : innerStack.currentItem
    readonly property bool empty: currentItem === null

    function syncRetainedRoute() {
        if (trayState.expanded) {
            retainedApplet = activeApplet;
            retainedRouteName = flyoutRouter.flyoutNameForApplet(activeApplet);
        } else if (activeApplet !== null) {
            retainedApplet = activeApplet;
            retainedRouteName = flyoutRouter.flyoutNameForApplet(activeApplet);
        }
    }
    Connections {
        target: mainStack.trayState
        function onExpandedChanged() {
            if (mainStack.trayState.expanded)
                mainStack.syncRetainedRoute();
        }
    }

    /* Heading — only relevant for unknown (non-themed) applets */
    property bool appletHasHeading: false
    property bool mergeHeadings: appletHasHeading && activeApplet && activeApplet.fullRepresentationItem && activeApplet.fullRepresentationItem.header && activeApplet.fullRepresentationItem.header.visible
    property int headingHeight: mergeHeadings ? activeApplet.fullRepresentationItem.header.height : 0
    /* Footer — only relevant for unknown applets (themed pages render their own) */
    property bool appletHasFooter: false
    property bool mergeFooters: appletHasFooter && activeApplet && activeApplet.fullRepresentationItem && activeApplet.fullRepresentationItem.footer && activeApplet.fullRepresentationItem.footer.visible
    property int footerHeight: mergeFooters ? activeApplet.fullRepresentationItem.footer.height : 0

    FlyoutRouter {
        id: flyoutRouter
    }

    Loader {
        id: warmNetworkLoader
        anchors.fill: parent
        active: mainStack.prewarmReady || mainStack.warmNetworkActive
        visible: mainStack.warmNetworkActive
        focus: mainStack.warmNetworkActive
        sourceComponent: Components.NetworkPage {
            shellAccent: mainStack.shellAccent
            sharedModel: sharedNetworkModel
            sharedProxyModel: sharedAppletProxyModel
            sharedHandler: sharedNetworkHandler
            sharedAvailableDevices: sharedAvailableDevices
            sharedEnabledConnections: sharedEnabledConnections
            requestEntryScan: mainStack.triggerOpportunisticWifiScan
            KeyNavigation.up: mainStack.KeyNavigation.up
            KeyNavigation.backtab: mainStack.KeyNavigation.backtab
            onBack: mainStack.trayState.backFromApplet()
        }
    }

    Loader {
        id: warmBluetoothLoader
        anchors.fill: parent
        active: mainStack.prewarmReady || mainStack.warmBluetoothActive
        visible: mainStack.warmBluetoothActive
        focus: mainStack.warmBluetoothActive
        sourceComponent: Components.BluetoothPage {
            shellAccent: mainStack.shellAccent
            sharedDevicesModel: sharedBluetoothDevices
            KeyNavigation.up: mainStack.KeyNavigation.up
            KeyNavigation.backtab: mainStack.KeyNavigation.backtab
            onBack: mainStack.trayState.backFromApplet()
        }
    }

    QQC2.StackView {
        id: innerStack
        anchors.fill: parent
        visible: !mainStack.warmNetworkActive && !mainStack.warmBluetoothActive
        focus: visible
    }

    onActiveAppletChanged: {
        syncRetainedRoute();
        if (!trayState.expanded && activeApplet === null)
            return;
        if (activeApplet === null || themedActive)
            mainStack.showActiveApplet();
        else
            Qt.callLater(mainStack.showActiveApplet);
    }

    // Native Bluetooth and device pages can create their full item after
    // activeAppletChanged. Retry on that actual signal, not a polling timer.
    Connections {
        target: mainStack.activeApplet
        function onFullRepresentationItemChanged() {
            if (!mainStack.themedActive)
                Qt.callLater(mainStack.showActiveApplet);
        }
    }

    function showActiveApplet() {
        mainStack.appletHasHeading = false
        mainStack.appletHasFooter = false

        const name = flyoutRouter.flyoutNameForApplet(activeApplet);
        if (name === "network") {
            if (!innerStack.empty)
                innerStack.clear(QQC2.StackView.Immediate);
            if (mainStack.trayRoot.expanded && warmNetworkPage)
                warmNetworkPage.forceActiveFocus();
            return;
        }
        if (name === "bluetooth") {
            if (!innerStack.empty)
                innerStack.clear(QQC2.StackView.Immediate);
            if (mainStack.trayRoot.expanded && warmBluetoothPage)
                warmBluetoothPage.forceActiveFocus();
            return;
        }

        const comp = themedPages[name];
        if (comp) {
            const properties = {
                    "width": Qt.binding(() => innerStack.width),
                    "height": Qt.binding(() => innerStack.height),
                    "x": 0,
                    "focus": Qt.binding(() => !innerStack.busy),
                    "opacity": 1,
                    "KeyNavigation.up": mainStack.KeyNavigation.up,
                    "KeyNavigation.backtab": mainStack.KeyNavigation.backtab
            };
            if (innerStack.empty)
                innerStack.push(comp, properties, QQC2.StackView.Immediate);
            else
                innerStack.replace(comp, properties, QQC2.StackView.Immediate);
            return
        }

        if (activeApplet != null && activeApplet.fullRepresentationItem && !activeApplet.preferredRepresentation) {
            activeApplet.fullRepresentationItem.anchors.left = undefined
            activeApplet.fullRepresentationItem.anchors.top = undefined
            activeApplet.fullRepresentationItem.anchors.right = undefined
            activeApplet.fullRepresentationItem.anchors.bottom = undefined
            activeApplet.fullRepresentationItem.anchors.centerIn = undefined
            activeApplet.fullRepresentationItem.anchors.fill = undefined

            if (activeApplet.fullRepresentationItem instanceof PlasmaComponents3.Page ||
                activeApplet.fullRepresentationItem instanceof PlasmaExtras.Representation) {
                if (activeApplet.fullRepresentationItem.header && activeApplet.fullRepresentationItem.header instanceof PlasmaExtras.PlasmoidHeading) {
                    mainStack.appletHasHeading = true
                    if (activeApplet.fullRepresentationItem.header.background)
                        activeApplet.fullRepresentationItem.header.background.visible = false
                }
                if (activeApplet.fullRepresentationItem.footer && activeApplet.fullRepresentationItem.footer instanceof PlasmaExtras.PlasmoidHeading) {
                    mainStack.appletHasFooter = true
                    if (activeApplet.fullRepresentationItem.footer.background)
                        activeApplet.fullRepresentationItem.footer.background.visible = false
                }
            }

            // Do not push the same native view twice if its creation and
            // the applet activation queued the same update.
            const page = activeApplet.fullRepresentationItem;
            if (innerStack.currentItem === page)
                return;
            const properties = {
                "width": Qt.binding(() => innerStack.width),
                "height": Qt.binding(() => innerStack.height),
                "x": 0,
                "focus": Qt.binding(() => !innerStack.busy),
                "opacity": 1,
                "KeyNavigation.up": mainStack.KeyNavigation.up,
                "KeyNavigation.backtab": mainStack.KeyNavigation.backtab
            };
            if (innerStack.empty)
                innerStack.push(page, properties, QQC2.StackView.Immediate);
            else
                innerStack.replace(page, properties, QQC2.StackView.Immediate);
        } else {
            innerStack.clear(QQC2.StackView.Immediate)
        }
    }

    onCurrentItemChanged: {
        if (currentItem !== null && mainStack.trayRoot.expanded) {
            currentItem.forceActiveFocus()
        }
    }

    Connections {
        target: Plasmoid
        function onAppletRemoved(applet) {
            if (applet === mainStack.retainedApplet) {
                mainStack.retainedApplet = null;
                mainStack.retainedRouteName = "";
            }
            if (applet === mainStack.trayState.activeApplet) {
                mainStack.trayState.backFromApplet()
                innerStack.clear(QQC2.StackView.Immediate)
            }
        }
    }

    readonly property var themedPages: ({
        "volume":          volumePageComp,
        "battery":         batteryPageComp,
        "brightness":      brightnessPageComp,
        "clipboard":       clipboardPageComp,
        "mediacontroller": mediaControllerPageComp,
        "devices":          devicesPageComp
    })

    Component {
        id: volumePageComp
        Components.VolumePage {
            shellAccent: mainStack.shellAccent
            onBack: mainStack.trayState.backFromApplet()
        }
    }
    Component {
        id: batteryPageComp
        Components.BatteryPage {
            shellAccent: mainStack.shellAccent
            onBack: mainStack.trayState.backFromApplet()
        }
    }
    Component {
        id: brightnessPageComp
        Components.BrightnessPage {
            shellAccent: mainStack.shellAccent
            onBack: mainStack.trayState.backFromApplet()
        }
    }
    Component {
        id: clipboardPageComp
        Components.ClipboardPage {
            onBack: mainStack.trayState.backFromApplet()
            onItemSelected: {
                mainStack.trayState.expanded = false;
                if (typeof Plasmoid.restoreShellPopupFocus === "function")
                    Plasmoid.restoreShellPopupFocus();
            }
            onCloseRequested: {
                mainStack.trayState.expanded = false;
                if (typeof Plasmoid.restoreShellPopupFocus === "function")
                    Plasmoid.restoreShellPopupFocus();
            }
        }
    }
    Component {
        id: devicesPageComp
        Components.DevicesPage {
            nativeApplet: mainStack.activeApplet
            onBack: mainStack.trayState.backFromApplet()
        }
    }

    Component {
        id: mediaControllerPageComp
        Components.MediaControllerPage {
            onBack: mainStack.trayState.backFromApplet()
        }
    }
}
