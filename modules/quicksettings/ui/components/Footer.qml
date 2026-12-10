/*
    Quick Settings footer, as in Windows 11 26H2: battery level on the left
    (laptops only; opens the battery page), and a Pencil edit button + Settings
    gear on the right. In editMode, switches to [+ Add] ... [Done].
*/
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils
import "../lib" as Lib
import "." as Components
import "../js/colorType.js" as ColorType
import "../js/controlMetrics.js" as ControlMetrics
import "../js/trayMetrics.js" as TrayMetrics

Rectangle {
    id: footer

    property real uiScale: 1
    property bool showBattery: true
    property real frameInset: 0
    property bool editMode: false
    property var hiddenTiles: []
    property Item popupHost: null
    property color shellAccent: ColorType.shellAccentSource(
        Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)

    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property real outerRadius: frameInset > 0 ? frameInset : Math.round(ControlMetrics.cardSurfaceRadius * uiScale)
    readonly property real sideInset: Math.max(8, Math.round(TrayMetrics.quickContentInset * uiScale) - frameInset)

    signal batteryClicked
    signal editToggled
    signal doneEditingRequested
    signal addTileRequested(string configKey)

    onEditModeChanged: if (!editMode) addTilePopup.close()
    onVisibleChanged: if (!visible) addTilePopup.close()

    LayoutMirroring.childrenInherit: true
    color: "transparent"
    implicitHeight: Math.round(TrayMetrics.quickFooterHeight * uiScale)

    // One subtle tint over the native/custom base. Extend it into the
    // native frame inset without painting over the one-pixel outline.
    Rectangle {
        id: footerSurface
        objectName: "wmQuickSettingsFooterSurface"
        x: 1 - footer.frameInset
        y: 0
        width: Math.max(0, footer.width + 2 * footer.frameInset - 2)
        height: Math.max(0, footer.height + footer.frameInset - 1)
        radius: Math.max(0, footer.outerRadius - 1)
        topLeftRadius: 0
        topRightRadius: 0
        color: ColorType.footerTint(footer.dark)
        Rectangle {
            anchors.top: parent.top
            width: parent.width
            height: 1
            color: ColorType.divider(footer.dark)
        }
    }

    Components.Battery {
        id: battery
        anchors.left: parent.left
        anchors.leftMargin: footer.sideInset
        anchors.verticalCenter: parent.verticalCenter
        visible: !footer.editMode && footer.showBattery && battery.hasBattery
        glyphSize: Math.round(16 * footer.uiScale)
        labelPixelSize: Math.round(12 * footer.uiScale)
        opacity: 1

        Accessible.role: Accessible.Button
        Accessible.name: battery.percentKnown ? i18n("Battery %1%", Math.round(battery.displayPercent)) : i18n("Battery level unknown")
        Accessible.onPressAction: footer.batteryClicked()
        activeFocusOnTab: visible
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) footer.batteryClicked(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) footer.batteryClicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) footer.batteryClicked(); }

        MouseArea {
            id: batteryMouse
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: footer.batteryClicked()
        }
    }

    Lib.FooterButton {
        id: editBtn
        objectName: "wmQuickSettingsEditButton"
        visible: !footer.editMode
        anchors.right: settingsBtn.left
        anchors.rightMargin: Math.round(2 * footer.uiScale)
        anchors.verticalCenter: parent.verticalCenter
        buttonSize: Math.round(16 * footer.uiScale)
        iconName: "document-edit-symbolic"
        tooltipText: i18n("Edit quick settings")
        Accessible.role: Accessible.Button
        Accessible.name: tooltipText
        onClicked: footer.editToggled()
    }

    Lib.FooterButton {
        id: settingsBtn
        visible: !footer.editMode
        anchors.right: parent.right
        anchors.rightMargin: Math.max(0, footer.sideInset - (settingsBtn.hitSize - settingsBtn.buttonSize) / 2)
        anchors.verticalCenter: parent.verticalCenter
        buttonSize: Math.round(16 * footer.uiScale)
        iconSource: "configure"
        tooltipText: i18n("All settings")
        Accessible.role: Accessible.Button
        Accessible.name: i18n("All settings")
        onClicked: KCMLauncher.openSystemSettings("")
        onRightClicked: gearMenu.popup()
    }

    // Edit mode footer controls: [+ Add] ... [Done]
    Lib.FlyoutButton {
        id: addTileBtn
        objectName: "wmQuickSettingsAddButton"
        visible: footer.editMode
        enabled: footer.hiddenTiles.length > 0
        anchors.left: parent.left
        anchors.leftMargin: footer.sideInset
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(26, Math.round(TrayMetrics.detailActionButtonHeight * footer.uiScale))
        nativeIconName: "list-add-symbolic"
        display: PlasmaComponents3.AbstractButton.TextBesideIcon
        text: i18n("Add")
        onClicked: addTilePopup.visible ? addTilePopup.close() : addTilePopup.open()
    }

    Lib.FlyoutButton {
        id: doneEditBtn
        objectName: "wmQuickSettingsDoneButton"
        visible: footer.editMode
        primary: true
        shellAccent: footer.shellAccent
        anchors.right: parent.right
        anchors.rightMargin: footer.sideInset
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(26, Math.round(TrayMetrics.detailActionButtonHeight * footer.uiScale))
        nativeIconName: "checkmark-symbolic"
        display: PlasmaComponents3.AbstractButton.TextBesideIcon
        text: i18n("Done")
        onClicked: {
            addTilePopup.close();
            footer.doneEditingRequested();
        }
    }

    QQC2.Popup {
        id: addTilePopup
        objectName: "wmQuickSettingsAddPopup"
        parent: footer.popupHost ? footer.popupHost : footer
        popupType: QQC2.Popup.Item
        modal: true
        dim: false
        focus: true
        padding: 6
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

        readonly property Item hostSurface: parent
        readonly property int rowExtent: Math.max(30, Math.round(34 * footer.uiScale))
        readonly property int desiredWidth: Math.min(
            Math.max(168, Math.round(208 * footer.uiScale)),
            Math.max(120, Math.floor(hostSurface.width - 2 * footer.sideInset)))
        readonly property int desiredHeight: Math.min(
            Math.max(rowExtent + 12, footer.hiddenTiles.length * rowExtent + 12),
            Math.max(72, Math.floor(hostSurface.height - footer.height - 16)))

        width: desiredWidth
        height: desiredHeight
        x: footer.LayoutMirroring.enabled
            ? Math.max(8, Math.round(hostSurface.width - width - footer.sideInset))
            : Math.round(footer.sideInset)
        y: footer.popupHost
            ? Math.max(8, Math.round(hostSurface.height - footer.height - height - 6))
            : -height - 6

        background: Rectangle {
            radius: ControlMetrics.overlayCornerRadius
            color: ColorType.popupSurface(footer.dark)
            border.width: 1
            border.color: ColorType.cardBorder(footer.dark)
        }

        contentItem: ListView {
            id: hiddenTileList
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: footer.hiddenTiles
            keyNavigationEnabled: true

            HoverHandler { id: addListHover }
            QQC2.ScrollBar.vertical: Lib.FluentScrollBar {
                dark: footer.dark
                viewportHovered: addListHover.hovered
                scrolling: hiddenTileList.moving || hiddenTileList.flicking
            }

            delegate: QQC2.ItemDelegate {
                id: addRow
                required property var modelData
                width: hiddenTileList.width
                height: addTilePopup.rowExtent
                text: modelData.title
                onClicked: {
                    const key = modelData.configKey;
                    const wasLast = footer.hiddenTiles.length <= 1;
                    footer.addTileRequested(key);
                    if (wasLast)
                        addTilePopup.close();
                }
                Keys.onReturnPressed: event => {
                    if (!event.isAutoRepeat) addRow.clicked();
                }
                Keys.onEnterPressed: event => {
                    if (!event.isAutoRepeat) addRow.clicked();
                }
                background: Rectangle {
                    radius: ControlMetrics.controlCornerRadius
                    color: ColorType.rowFill(footer.dark, false,
                        addRow.hovered || addRow.activeFocus, addRow.down)
                }
                contentItem: RowLayout {
                    spacing: Math.round(10 * footer.uiScale)
                    Components.NativeGlyph {
                        Layout.leftMargin: 8
                        Layout.preferredWidth: Math.round(16 * footer.uiScale)
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.alignment: Qt.AlignVCenter
                        roleName: addRow.modelData.icon
                        foreground: Kirigami.Theme.textColor
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.rightMargin: 8
                        Layout.alignment: Qt.AlignVCenter
                        text: addRow.modelData.title
                        textFormat: Text.PlainText
                        font.pixelSize: Math.max(11, Math.round(12 * footer.uiScale))
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    PlasmaComponents3.Menu {
        id: gearMenu

        NativeMenuItem {
            text: i18n("Display settings")
            nativeRole: "preferences-desktop-display-symbolic"
            onClicked: KCMLauncher.openSystemSettings("kcm_kscreen")
        }
        NativeMenuItem {
            text: i18n("Sound settings")
            nativeRole: "audio-volume-high"
            onClicked: KCMLauncher.openSystemSettings("kcm_pulseaudio")
        }
        NativeMenuItem {
            text: i18n("Network settings")
            nativeRole: "network-wireless"
            onClicked: KCMLauncher.openSystemSettings("kcm_networkmanagement")
        }
        NativeMenuItem {
            text: i18n("Power settings")
            nativeRole: "battery"
            onClicked: KCMLauncher.openSystemSettings("kcm_powerdevilprofilesconfig")
        }
        NativeMenuItem {
            text: i18n("Notification settings")
            nativeRole: "notifications"
            onClicked: KCMLauncher.openSystemSettings("kcm_notifications")
        }
    }
}
