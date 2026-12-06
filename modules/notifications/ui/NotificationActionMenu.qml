/*
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kcmutils as KCMUtils
import "code/controlMetrics.js" as ControlMetrics

Item {
    id: menuRoot
    objectName: "wmNotificationActionMenuHost"
    visible: false
    width: 0
    height: 0

    // Notification Center runs inside clockDialog (AppletPopup), so an in-scene
    // QQC2.Popup on QQC2.Overlay.overlay guarantees instant outside-click and
    // Escape dismissal without creating a conflicting Wayland layer surface.
    // Desktop toasts are compact non-focusable windows and set inlineOverlay=false.
    property bool inlineOverlay: true
    property var settings: null
    property string senderName: ""
    property string desktopEntry: ""
    property string notifyRcName: ""
    property bool isGroupMenu: false
    property bool canDisableSender: false
    property bool canToggleExpand: false
    property bool isExpanded: false
    property bool canTogglePriority: false
    property bool isHighPriority: false
    property var actionTarget: null
    property int requiredMenuHeight: 0
    property Item currentAnchorItem: null
    property real currentAnchorX: 0
    property real currentAnchorY: 0
    onMenuOpenChanged: if (!menuOpen) {
        actionTarget = null;
        requiredMenuHeight = 0;
        currentAnchorItem = null;
    }
    readonly property bool menuOpen: inlineOverlay
        ? inlinePopup.visible
        : (dialogLoader.item !== null && dialogLoader.item.dialogVisible)

    signal toggleExpandRequested(var target)
    signal senderDisabled(var target)
    signal togglePriorityRequested(var target)
    signal settingsOpened()

    Win11Palette { id: wmColors }
    readonly property alias themePalette: wmColors

    FontMetrics {
        id: labelMetrics
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: 13
    }

    Item {
        id: menuAnchor
        width: 1
        height: 1
    }

    function computeMenuSize() {
        const labels = [i18n("Go to notification settings")];
        if (!isGroupMenu && canToggleExpand) {
            labels.push(isExpanded ? i18n("Collapse notification") : i18n("Expand notification"));
        }
        if (canDisableSender) {
            labels.push(i18n("Turn off all notifications for %1", senderName));
        }
        if (isGroupMenu && canTogglePriority) {
            labels.push(isHighPriority
                ? i18n("Remove priority for %1", senderName)
                : i18n("Make %1 high priority", senderName));
        }
        let widest = 0;
        for (const text of labels) {
            widest = Math.max(widest, Math.ceil(labelMetrics.advanceWidth(text)));
        }
        const rowCount = labels.length;
        const w = Math.min(356, Math.max(244, widest + 11 + 15 + 10 + 11 + 14));
        const h = rowCount * ControlMetrics.menuItemMinimumHeight + Math.max(0, rowCount - 1) * 2 + 10;
        return { width: w, height: h };
    }

    function repositionInlinePopup() {
        const overlay = inlinePopup.parent;
        const anchorItem = currentAnchorItem;
        const edgeGap = 6;
        if (!overlay || !anchorItem || overlay.width <= 2 * edgeGap)
            return false;
        const size = computeMenuSize();
        if (overlay.height < 2 * edgeGap + 10 + ControlMetrics.menuItemMinimumHeight)
            return false;
        const popupW = Math.max(1, Math.min(overlay.width - edgeGap * 2, size.width));
        const popupH = Math.max(1, Math.min(overlay.height - edgeGap * 2, size.height));
        const mapped = anchorItem.mapToItem(overlay, currentAnchorX, currentAnchorY);
        inlinePopup.width = popupW;
        inlinePopup.height = popupH;
        inlinePopup.x = Math.round(Math.max(edgeGap, Math.min(mapped.x, overlay.width - popupW - edgeGap)));
        const belowY = mapped.y + 4;
        const aboveY = mapped.y - popupH - 4;
        inlinePopup.y = Math.round(Math.max(edgeGap,
            Math.min(belowY + popupH <= overlay.height - edgeGap ? belowY : aboveY,
                     overlay.height - popupH - edgeGap)));
        return true;
    }

    function openFor(anchorItem, localX, localY, options) {
        if (!anchorItem) return;
        actionTarget = options.target || null;
        senderName = String(options.senderName || "");
        desktopEntry = String(options.desktopEntry || "");
        notifyRcName = String(options.notifyRcName || "");
        isGroupMenu = !!options.isGroupMenu;
        canDisableSender = !!options.canDisableSender && (desktopEntry.length > 0 || notifyRcName.length > 0);
        canToggleExpand = !isGroupMenu && !!options.canToggleExpand;
        isExpanded = !!options.isExpanded;
        canTogglePriority = isGroupMenu && !!options.canTogglePriority;
        isHighPriority = !!options.isHighPriority;

        if (inlineOverlay) {
            const overlay = anchorItem.QQC2.Overlay.overlay || menuRoot.QQC2.Overlay.overlay;
            const edgeGap = 6;
            if (!overlay || overlay.width <= 2 * edgeGap) {
                close();
                actionTarget = null;
                requiredMenuHeight = 0;
                return;
            }
            const size = computeMenuSize();
            currentAnchorItem = anchorItem;
            currentAnchorX = localX;
            currentAnchorY = localY;
            inlinePopup.parent = overlay;
            // Expand compact host overlays (such as a single short desktop toast)
            // before mapping anchor coordinates so the menu never floats above the card.
            requiredMenuHeight = size.height + 2 * edgeGap;
            if (!repositionInlinePopup()) {
                close();
                actionTarget = null;
                requiredMenuHeight = 0;
                currentAnchorItem = null;
                return;
            }
            inlinePopup.open();
            Qt.callLater(() => { if (inlinePopup.visible) menuRoot.repositionInlinePopup(); });
            return;
        }

        if (dialogLoader.item) {
            const mapped = anchorItem.mapToItem(menuRoot.parent || anchorItem, localX, localY);
            menuAnchor.parent = menuRoot.parent || anchorItem;
            menuAnchor.x = Math.round(mapped.x);
            menuAnchor.y = Math.round(mapped.y);
            dialogLoader.item.openDialog();
        }
    }

    function close() {
        if (inlinePopup.visible)
            inlinePopup.close();
        if (dialogLoader.item)
            dialogLoader.item.closeDialog();
    }

    function triggerDisableSender() {
        const target = actionTarget;
        if (settings) {
            if (desktopEntry.length > 0 && typeof settings.setApplicationBehavior === "function") {
                if (typeof settings.registerKnownApplication === "function")
                    settings.registerKnownApplication(desktopEntry);
                settings.setApplicationBehavior(desktopEntry, 0);
            }
            if (notifyRcName.length > 0 && typeof settings.setServiceBehavior === "function") {
                settings.setServiceBehavior(notifyRcName, 0);
            }
            if (typeof settings.save === "function")
                settings.save();
        }
        close();
        menuRoot.senderDisabled(target);
    }

    function triggerOpenSettings() {
        // Launch System Settings while this popup window still holds valid Wayland focus
        // so Qt/KWindowSystem mints a valid XDG_ACTIVATION_TOKEN, then dismiss the popup
        // cleanly without restoring focus to the previous shell popup.
        KCMUtils.KCMLauncher.openSystemSettings("kcm_notifications");
        close();
        menuRoot.settingsOpened();
    }

    function triggerToggleExpand() {
        const target = actionTarget;
        close();
        menuRoot.toggleExpandRequested(target);
    }

    function triggerTogglePriority() {
        const target = actionTarget;
        close();
        menuRoot.togglePriorityRequested(target);
    }

    component MenuRow: Rectangle {
        id: rowItem
        property string iconGlyph: ""
        property string labelText: ""
        signal triggered()

        Layout.fillWidth: true
        Layout.minimumHeight: ControlMetrics.menuItemMinimumHeight
        Layout.preferredHeight: ControlMetrics.menuItemMinimumHeight
        implicitWidth: rowLayout.implicitWidth + 22
        implicitHeight: ControlMetrics.menuItemMinimumHeight
        radius: ControlMetrics.controlCornerRadius
        color: rowTap.pressed ? menuRoot.themePalette.pressed
            : (rowHover.hovered || activeFocus ? menuRoot.themePalette.hover : "transparent")
        activeFocusOnTab: visible
        Accessible.role: Accessible.MenuItem
        Accessible.name: labelText
        Accessible.onPressAction: rowItem.triggered()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) rowItem.triggered(); event.accepted = true; }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) rowItem.triggered(); event.accepted = true; }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) rowItem.triggered(); event.accepted = true; }

        HoverHandler { id: rowHover }
        TapHandler {
            id: rowTap
            acceptedButtons: Qt.LeftButton
            onTapped: rowItem.triggered()
        }

        RowLayout {
            id: rowLayout
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            spacing: 10

            NotificationFluentIcon {
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
                glyph: rowItem.iconGlyph
                color: menuRoot.themePalette.text
            }

            PlasmaComponents.Label {
                id: actionLabel
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: rowItem.labelText
                textFormat: Text.PlainText
                font.family: labelMetrics.font.family
                font.pixelSize: labelMetrics.font.pixelSize
                color: menuRoot.themePalette.text
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                PlasmaComponents.ToolTip {
                    text: "<span>" + rowItem.labelText.replace(/&/g, "&amp;")
                        .replace(/</g, "&lt;").replace(/>/g, "&gt;") + "</span>"
                    visible: rowHover.hovered && actionLabel.truncated
                }
            }
        }
    }

    component MenuSurface: FocusScope {
        id: surfaceScope
        implicitWidth: Math.min(356, Math.max(244, Math.ceil(menuColumn.implicitWidth + 10)))
        implicitHeight: Math.ceil(menuColumn.implicitHeight + 10)
        focus: true

        function focusFirstRow() {
            menuViewport.contentY = 0;
            const rows = [toggleRow, disableRow, settingsRow, priorityRow];
            for (const r of rows) {
                if (r.visible) {
                    r.forceActiveFocus();
                    return;
                }
            }
            menuColumn.forceActiveFocus();
        }

        function stepFocus(delta) {
            const rows = [toggleRow, disableRow, settingsRow, priorityRow].filter(r => r.visible);
            if (rows.length === 0) return;
            let idx = rows.findIndex(r => r.activeFocus);
            if (idx < 0) {
                idx = delta > 0 ? 0 : rows.length - 1;
            } else {
                idx = (idx + delta + rows.length) % rows.length;
            }
            const row = rows[idx];
            row.forceActiveFocus();
            if (row.y < menuViewport.contentY)
                menuViewport.contentY = row.y;
            else if (row.y + row.height > menuViewport.contentY + menuViewport.height)
                menuViewport.contentY = Math.max(0, row.y + row.height - menuViewport.height);
        }

        Keys.onUpPressed: event => {
            stepFocus(-1);
            event.accepted = true;
        }
        Keys.onDownPressed: event => {
            stepFocus(1);
            event.accepted = true;
        }
        Keys.onEscapePressed: event => {
            menuRoot.close();
            event.accepted = true;
        }

        // In-scene menus own their shadow. Native menu windows use the
        // compositor/theme instead, so the two paths never stack.
        Kirigami.ShadowedRectangle {
            id: frameRect
            anchors.fill: parent
            radius: ControlMetrics.overlayCornerRadius
            color: menuRoot.themePalette.isDark
                ? Qt.rgba(0.173, 0.173, 0.173, 0.98)
                : Qt.rgba(0.976, 0.976, 0.976, 0.98)
            border.width: 1
            border.color: menuRoot.themePalette.surfaceBorder
            shadow.size: menuRoot.inlineOverlay ? ControlMetrics.popupShadowSpread : 0
            shadow.yOffset: menuRoot.inlineOverlay ? ControlMetrics.popupShadowOffsetY : 0
            shadow.color: Qt.rgba(0, 0, 0, menuRoot.inlineOverlay ? ControlMetrics.popupShadowOpacity : 0)

            Flickable {
                id: menuViewport
                anchors.fill: parent
                anchors.margins: 5
                clip: true
                contentWidth: width
                contentHeight: menuColumn.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: menuColumn
                    width: menuViewport.width
                    height: implicitHeight
                    spacing: 2

                    MenuRow {
                        id: toggleRow
                        objectName: "wmMenuToggleExpand"
                        visible: !menuRoot.isGroupMenu && menuRoot.canToggleExpand
                        iconGlyph: menuRoot.isExpanded ? "chevron-up" : "chevron-down"
                        labelText: menuRoot.isExpanded ? i18n("Collapse notification") : i18n("Expand notification")
                        onTriggered: menuRoot.triggerToggleExpand()
                    }

                    MenuRow {
                        id: disableRow
                        objectName: "wmMenuDisableSender"
                        visible: menuRoot.canDisableSender
                        iconGlyph: "prohibit"
                        labelText: i18n("Turn off all notifications for %1", menuRoot.senderName)
                        onTriggered: menuRoot.triggerDisableSender()
                    }

                    MenuRow {
                        id: settingsRow
                        objectName: "wmMenuNotificationSettings"
                        iconGlyph: "settings"
                        labelText: i18n("Go to notification settings")
                        onTriggered: menuRoot.triggerOpenSettings()
                    }

                    MenuRow {
                        id: priorityRow
                        objectName: "wmMenuTogglePriority"
                        visible: menuRoot.isGroupMenu && menuRoot.canTogglePriority
                        iconGlyph: "priority"
                        labelText: menuRoot.isHighPriority
                            ? i18n("Remove priority for %1", menuRoot.senderName)
                            : i18n("Make %1 high priority", menuRoot.senderName)
                        onTriggered: menuRoot.triggerTogglePriority()
                    }
                }
            }
        }
    }

    Connections {
        target: inlinePopup.parent
        enabled: inlinePopup.visible
        ignoreUnknownSignals: true
        function onWidthChanged() { menuRoot.repositionInlinePopup(); }
        function onHeightChanged() { menuRoot.repositionInlinePopup(); }
    }

    QQC2.Popup {
        id: inlinePopup
        objectName: "wmNotificationActionPopup"
        popupType: QQC2.Popup.Item
        modal: true
        dim: false
        focus: true
        padding: 0
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnReleaseOutside
        enter: Transition {}
        exit: Transition {}
        background: Item {}
        contentItem: MenuSurface {
            id: inlineSurface
        }
        onOpened: inlineSurface.focusFirstRow()
    }

    Loader {
        id: dialogLoader
        active: !menuRoot.inlineOverlay
        sourceComponent: Component {
            Item {
                readonly property bool dialogVisible: popupDialog.visible
                function openDialog() {
                    popupDialog.visible = true;
                    popupDialog.requestActivate();
                    dialogSurface.focusFirstRow();
                }
                function closeDialog() {
                    popupDialog.visible = false;
                }
                PlasmaCore.Dialog {
                    id: popupDialog
                    objectName: "wmNotificationActionMenu"
                    visualParent: menuAnchor
                    location: PlasmaCore.Types.Floating
                    type: PlasmaCore.Dialog.PopupMenu
                    flags: Qt.Popup | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint
                    backgroundHints: PlasmaCore.Types.NoBackground
                    hideOnWindowDeactivate: true
                    onActiveChanged: {
                        if (!active && visible)
                            popupDialog.visible = false;
                    }
                    mainItem: MenuSurface {
                        id: dialogSurface
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        Layout.maximumWidth: implicitWidth
                        Layout.minimumHeight: implicitHeight
                        Layout.preferredHeight: implicitHeight
                        Layout.maximumHeight: implicitHeight
                    }
                }
            }
        }
    }
}
