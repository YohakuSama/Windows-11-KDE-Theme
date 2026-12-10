import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kcmutils
import "../lib" as Lib
import "../js/controlMetrics.js" as ControlMetrics
import "../js/trayMetrics.js" as TrayMetrics
import "../js/colorType.js" as ColorType

Lib.DetailPage {
    id: page

    title: wifiAvailable ? i18n("Wi-Fi") : i18n("Network")
    showSwitch: wifiAvailable
    switchEnabled: wifiAdministrativelyEnabled
    switchChecked: page.wifiOn
    suppressEmptyPlaceholder: page.wifiOn && emptyHoldoffTimer.running
    emptyText: !page.wifiAvailable ? i18n("No network connection")
        : page.wifiOn ? i18n("No available networks") : i18n("Wi-Fi is off")

    footer: Lib.MoreSettingsLink {
        text: page.wifiAvailable ? i18n("More Wi-Fi settings") : i18n("Network settings")
        onClicked: KCMLauncher.openSystemSettings("kcm_networkmanagement")
    }

    property var sharedModel: null
    property var sharedProxyModel: null
    property var sharedHandler: null
    property var sharedAvailableDevices: null
    property var sharedEnabledConnections: null
    property var requestEntryScan: null

    Loader {
        id: fallbackHandler
        active: !page.sharedHandler
        sourceComponent: PlasmaNM.Handler {}
    }
    Loader {
        id: fallbackAvailableDevices
        active: !page.sharedAvailableDevices
        sourceComponent: PlasmaNM.AvailableDevices {}
    }
    Loader {
        id: fallbackEnabledConnections
        active: !page.sharedEnabledConnections
        sourceComponent: PlasmaNM.EnabledConnections {}
    }
    Loader {
        id: fallbackNetworkModel
        active: !page.sharedProxyModel && !page.sharedModel
        sourceComponent: PlasmaNM.NetworkModel {}
    }
    Loader {
        id: fallbackAppletProxyModel
        active: !page.sharedProxyModel
        sourceComponent: PlasmaNM.AppletProxyModel {
            sourceModel: page.sharedModel ? page.sharedModel : fallbackNetworkModel.item
        }
    }

    readonly property var handler: page.sharedHandler ? page.sharedHandler : fallbackHandler.item
    readonly property var availableDevices: page.sharedAvailableDevices ? page.sharedAvailableDevices : fallbackAvailableDevices.item
    readonly property var enabledConnections: page.sharedEnabledConnections ? page.sharedEnabledConnections : fallbackEnabledConnections.item
    readonly property var networkListModel: page.sharedProxyModel ? page.sharedProxyModel : fallbackAppletProxyModel.item

    readonly property bool wifiAvailable: !!availableDevices && availableDevices.wirelessDeviceAvailable
    readonly property bool wifiAdministrativelyEnabled: wifiAvailable
        && !!enabledConnections && enabledConnections.wirelessHwEnabled && !PlasmaNM.Configuration.airplaneModeEnabled
    readonly property bool wifiOn: wifiAvailable && !!enabledConnections && enabledConnections.wirelessHwEnabled
        && enabledConnections.wirelessEnabled

    onSwitchToggled: {
        if (wifiAdministrativelyEnabled && handler) {
            handler.enableWireless(!wifiOn);
        }
    }

    Lib.NetworkSelection { id: selection }
    Timer {
        id: emptyHoldoffTimer
        interval: 260
        repeat: false
        running: page.wifiOn && page.listView.count === 0
    }
    onWifiOnChanged: {
        if (!wifiOn)
            selection.reset();
        else
            emptyHoldoffTimer.restart();
        if (wifiOn && visible) {
            if (page.handler) page.handler.requestScan();
            fastScanRetry1.restart();
            fastScanRetry2.restart();
        } else {
            fastScanRetry1.stop();
            fastScanRetry2.stop();
        }
    }
    onVisibleChanged: {
        if (!visible) {
            selection.restoreDefault();
            listView.positionViewAtBeginning();
            fastScanRetry1.stop();
            fastScanRetry2.stop();
        } else if (wifiOn) {
            if (listView.count === 0) {
                emptyHoldoffTimer.restart();
                fastScanRetry1.restart();
            }
            if (typeof page.requestEntryScan === "function")
                page.requestEntryScan();
            else if (page.handler)
                page.handler.requestScan();
        }
    }

    // When Wi-Fi is freshly enabled or the list is still warming up, retry
    // shortly after radio bring-up instead of waiting the full 10.2s interval.
    Timer {
        id: fastScanRetry1
        interval: 750
        repeat: false
        onTriggered: if (page.wifiOn && page.visible && page.handler) page.handler.requestScan()
    }
    Timer {
        id: fastScanRetry2
        interval: 2200
        repeat: false
        onTriggered: if (page.wifiOn && page.visible && page.handler) page.handler.requestScan()
    }

    Timer {
        interval: 10200
        repeat: true
        triggeredOnStart: !page.sharedHandler
        running: page.wifiOn && page.visible && page.Window.window !== null && page.Window.window.visible
        onTriggered: if (page.handler) page.handler.requestScan()
    }

    listView.model: page.networkListModel
    listView.cacheBuffer: 320
    listView.spacing: 2

    listView.delegate: Item {
        id: delegate
        // ListView owns delegate positioning. Inset the inner card.
        width: listView.width
        height: container.height + 2

        readonly property bool predictableWirelessPassword: !Uuid && Type === PlasmaNM.Enums.Wireless &&
            (SecurityType === PlasmaNM.Enums.StaticWep ||
             SecurityType === PlasmaNM.Enums.WpaPsk ||
             SecurityType === PlasmaNM.Enums.Wpa2Psk ||
             SecurityType === PlasmaNM.Enums.SAE)

        readonly property string networkKey: String(DevicePath || "") + "|" + String(ItemUniqueName || "")
        property int connectionState: ConnectionState
        property int previousConnectionState: ConnectionState
        property bool userDisconnecting: false
        property bool connectionFailed: false
        property bool delegateSettled: false
        readonly property bool expanded: selection.expandedKey === networkKey
        Component.onCompleted: {
            if (connectionState === PlasmaNM.Enums.Activated)
                selection.offerConnected(networkKey);
            delegateSettled = true;
        }
        Component.onDestruction: selection.forget(networkKey)
        onExpandedChanged: if (!expanded) {
            clearPassword();
            connectionFailed = false;
        }
        property string phase: "idle"
        property string password: ""
        property bool showPassword: false

        readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
        readonly property color subtleBg: ColorType.rowFill(dark, true, false, false)
        readonly property color hoverBg: ColorType.rowFill(dark, false, true, false)

        function statusText() {
            if (connectionState === PlasmaNM.Enums.Activated) {
                if (Type !== PlasmaNM.Enums.Wireless) return i18n("Connected");
                return SecurityType === PlasmaNM.Enums.NoneSecurity ? i18n("Connected, open") : i18n("Connected, secured");
            }
            if (connectionState === PlasmaNM.Enums.Activating) {
                return i18n("Verifying and connecting");
            }
            if (phase === "password") {
                return i18n("Enter the network security key");
            }
            if (connectionFailed) {
                return i18n("Can't connect to this network");
            }
            return "";
        }

        function clearPassword() {
            phase = "idle";
            password = "";
            showPassword = false;
        }

        function toggleExpand() {
            selection.toggle(networkKey);
        }

        function doConnect() {
            userDisconnecting = false;
            connectionFailed = false;
            if (predictableWirelessPassword) {
                phase = "password";
                Qt.callLater(() => {
                    if (delegate.expanded && delegate.phase === "password")
                        pwField.forceActiveFocus();
                });
            } else if (!predictableWirelessPassword && !Uuid) {
                handler.addAndActivateConnection(DevicePath, SpecificPath);
            } else {
                handler.activateConnection(ConnectionPath, DevicePath, SpecificPath);
            }
        }

        function doNext() {
            if (!expanded || phase !== "password" || !pwField.acceptableInput)
                return;
            userDisconnecting = false;
            connectionFailed = false;
            handler.addAndActivateConnection(DevicePath, SpecificPath, password);
            clearPassword();
        }

        function doDisconnect() {
            userDisconnecting = true;
            connectionFailed = false;
            handler.deactivateConnection(ConnectionPath, DevicePath);
            if (expanded) selection.toggle(networkKey);
        }

        onConnectionStateChanged: {
            if (connectionState === PlasmaNM.Enums.Activated) {
                userDisconnecting = false;
                connectionFailed = false;
                clearPassword();
                selection.offerConnected(networkKey);
            } else if (connectionState === PlasmaNM.Enums.Activating) {
                connectionFailed = false;
            } else if (previousConnectionState === PlasmaNM.Enums.Activating
                    && connectionState === PlasmaNM.Enums.Deactivated
                    && !userDisconnecting) {
                if (selection.connectedKey === networkKey)
                    selection.connectedKey = "";
                connectionFailed = true;
            } else if (connectionState === PlasmaNM.Enums.Deactivated) {
                if (selection.connectedKey === networkKey)
                    selection.connectedKey = "";
                userDisconnecting = false;
            }
            previousConnectionState = connectionState;
        }

        Rectangle {
            id: container
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: TrayMetrics.detailRowOuterInset
            anchors.rightMargin: TrayMetrics.detailRowOuterInset
            height: contentLayout.implicitHeight
            radius: ControlMetrics.controlCornerRadius
            color: delegate.expanded ? delegate.subtleBg
                 : (headerMA.containsMouse ? delegate.hoverBg : "transparent")
            Behavior on color {
                enabled: page.visible && delegate.delegateSettled
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }

            ColumnLayout {
                id: contentLayout
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: delegate.statusText().length > 0 ? 48 : 38

                    MouseArea {
                        id: headerMA
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: model.ItemUniqueName
                        Accessible.onPressAction: delegate.toggleExpand()
                        Keys.onReturnPressed: delegate.toggleExpand()
                        Keys.onEnterPressed: delegate.toggleExpand()
                        Keys.onSpacePressed: delegate.toggleExpand()
                        onClicked: delegate.toggleExpand()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: TrayMetrics.detailContentInset
                        anchors.rightMargin: TrayMetrics.detailContentInset
                        spacing: TrayMetrics.detailRowSpacing

                        // Keep the same row geometry even when a backend
                        // connection state has no reviewed Windows mapping.
                        Item {
                            Layout.preferredWidth: TrayMetrics.detailRowIconExtent
                            Layout.preferredHeight: TrayMetrics.detailRowIconExtent
                            Layout.alignment: Qt.AlignVCenter
                            NativeGlyph {
                                id: connectionGlyph
                                anchors.fill: parent
                                roleName: model.ConnectionIcon || ""
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: model.ItemUniqueName
                                textFormat: Text.PlainText
                                color: Kirigami.Theme.textColor
                                font.bold: connectionState === PlasmaNM.Enums.Activated
                                elide: Text.ElideRight
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: delegate.statusText().length > 0
                                text: delegate.statusText()
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Kirigami.Theme.textColor
                                opacity: 0.8
                                font: Kirigami.Theme.smallFont
                            }
                        }

                        // The footer is the single entry to the generic Network settings KCM.
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: delegate.expanded ? expandedCol.implicitHeight : 0
                    clip: true
                    enabled: delegate.expanded
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutQuad } }

                    ColumnLayout {
                        id: expandedCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: TrayMetrics.detailContentInset
                        anchors.rightMargin: TrayMetrics.detailContentInset
                        spacing: 0

                        Item { Layout.fillWidth: true; Layout.preferredHeight: 8 }

                        // Idle: Connect button
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            visible: delegate.expanded && delegate.phase === "idle"
                                    && connectionState !== PlasmaNM.Enums.Activated
                                    && connectionState !== PlasmaNM.Enums.Activating

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: TrayMetrics.detailActionButtonHeight

                                Lib.FlyoutButton {
                                    primary: true
                                    shellAccent: page.shellAccent
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(96, implicitWidth)
                                    height: TrayMetrics.detailActionButtonHeight
                                    text: i18n("Connect")
                                    onClicked: delegate.doConnect()
                                }
                            }
                        }

                        // Password phase
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: delegate.expanded && delegate.phase === "password"

                            PlasmaComponents3.Label {
                                text: i18n("Enter the network security key")
                                color: Kirigami.Theme.textColor
                                opacity: 0.7
                                font: Kirigami.Theme.smallFont
                            }

                            PlasmaComponents3.TextField {
                                id: pwField
                                Layout.fillWidth: true
                                Layout.minimumHeight: ControlMetrics.menuItemMinimumHeight
                                echoMode: delegate.showPassword ? TextInput.Normal : TextInput.Password
                                leftPadding: pwField.LayoutMirroring.enabled ? passwordButton.width + 4 : 10
                                rightPadding: pwField.LayoutMirroring.enabled ? 10 : passwordButton.width + 4
                                text: delegate.password
                                onTextEdited: delegate.password = text
                                font: Kirigami.Theme.defaultFont
                                placeholderText: i18n("Password")
                                validator: RegularExpressionValidator {
                                    regularExpression: SecurityType === PlasmaNM.Enums.StaticWep
                                        ? /^(?:.{5}|[0-9a-fA-F]{10}|.{13}|[0-9a-fA-F]{26}){1}$/
                                        : SecurityType === PlasmaNM.Enums.SAE
                                            ? /^.{8,63}$/
                                            : /^(?:.{8,63}|[0-9a-fA-F]{64})$/
                                }
                                onAccepted: if (acceptableInput) delegate.doNext()

                                NativeToolButton {
                                    id: passwordButton
                                    nativeRole: delegate.showPassword ? "view-visible" : "view-hidden"
                                    anchors.left: pwField.LayoutMirroring.enabled ? parent.left : undefined
                                    anchors.right: pwField.LayoutMirroring.enabled ? undefined : parent.right
                                    anchors.leftMargin: 2
                                    anchors.rightMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: nativeIcon.length > 0 ? TrayMetrics.detailActionButtonHeight : implicitWidth
                                    height: TrayMetrics.detailActionButtonHeight
                                    text: delegate.showPassword ? i18n("Hide password") : i18n("Show password")
                                    icon.width: 16
                                    icon.height: 16
                                    onClicked: delegate.showPassword = !delegate.showPassword
                                    PlasmaComponents3.ToolTip { text: parent.text }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Item { Layout.fillWidth: true }

                                Lib.FlyoutButton {
                                    Layout.preferredWidth: Math.max(80, implicitWidth)
                                    Layout.preferredHeight: TrayMetrics.detailActionButtonHeight
                                    text: i18n("Cancel")
                                    onClicked: delegate.clearPassword()
                                }

                                Lib.FlyoutButton {
                                    primary: true
                                    shellAccent: page.shellAccent
                                    Layout.preferredWidth: Math.max(80, implicitWidth)
                                    Layout.preferredHeight: TrayMetrics.detailActionButtonHeight
                                    text: i18n("Next")
                                    enabled: pwField.acceptableInput
                                    onClicked: delegate.doNext()
                                }
                            }
                        }

                        // Connecting phase
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: delegate.expanded && connectionState === PlasmaNM.Enums.Activating

                            PlasmaComponents3.Label {
                                text: i18n("Verifying and connecting")
                                color: Kirigami.Theme.textColor
                                opacity: 0.7
                                font: Kirigami.Theme.smallFont
                            }

                            PlasmaComponents3.ProgressBar {
                                Layout.fillWidth: true
                                indeterminate: true
                            }
                        }

                        // Connected phase
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            visible: delegate.expanded && connectionState === PlasmaNM.Enums.Activated

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: TrayMetrics.detailActionButtonHeight

                                Lib.FlyoutButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(100, implicitWidth)
                                    height: TrayMetrics.detailActionButtonHeight
                                    text: i18n("Disconnect")
                                    onClicked: delegate.doDisconnect()
                                }
                            }
                        }

                        Item { Layout.fillWidth: true; Layout.preferredHeight: 8 }
                    }
                }
            }
        }
    }
}
