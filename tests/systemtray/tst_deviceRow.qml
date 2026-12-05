// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/components" as Components
import "../../plasma/applets/org.kde.windowsmodern.systemtray/contents/ui/js/controlMetrics.js" as ControlMetrics

Item {
    function i18n(message) { return message; }
    width: 360
    height: 260

    ListModel {
        id: mockActions
        property string defaultActionName: "MountAndOpen"
        property string defaultActionText: "Safely remove"
        property string defaultActionIcon: "media-eject"
        property string requested: ""
        function actionTriggered(name) { requested = name; }
        // ActionsControl does not include its default action in rowCount().
        ListElement { Name: "open"; Text: "Open"; Icon: "document-open-folder" }
    }

    Components.DeviceRow {
        id: row
        width: 320
        height: implicitHeight
        description: "USB drive"
        mounted: true
        actions: mockActions
    }

    TestCase {
        name: "DeviceRowNativeAction"
        when: windowShown

        function init() {
            mockActions.requested = "";
            mockActions.defaultActionName = "MountAndOpen";
            mockActions.defaultActionIcon = "media-eject";
            row.present = true;
            row.busy = false;
            row.expanded = false;
        }

        function test_primaryActionAndLabelsShareCenterline() {
            const line = findChild(row, "wmDevicePrimaryRow");
            const labels = findChild(row, "wmDeviceLabels");
            const button = findChild(row, "wmDeviceDefaultAction");
            const more = findChild(row, "wmDeviceMoreActions");
            verify(line && labels && button && more);
            tryVerify(() => line.width > 0 && button.width > 0 && more.width > 0);
            const cy = item => item.mapToItem(line, 0, item.height / 2).y;
            verify(Math.abs(cy(labels) - cy(button)) <= 1);
            verify(Math.abs(cy(labels) - cy(more)) <= 1);
            verify(button.x + button.width <= more.x + 1);
        }

        function test_sharedDetailRowRadius() {
            compare(row.radius, ControlMetrics.controlCornerRadius);
        }

        function test_nativeDefaultAction() {
            verify(row.hasDefault);
            verify(row.canOperate);
            const button = findChild(row, "wmDeviceDefaultAction");
            tryVerify(() => button && button.visible && button.enabled);
            mouseClick(button, button.width / 2, button.height / 2);
            compare(mockActions.requested, "MountAndOpen");
        }

        function test_defaultActionIconUsesSamePolicy() {
            const button = findChild(row, "wmDeviceDefaultAction");
            const glyph = findChild(button, "wmNativeButtonGlyph");
            verify(glyph);
            mockActions.defaultActionName = "Check";
            mockActions.defaultActionIcon = "tools-wizard";
            tryCompare(glyph, "roleName", "edit-find-symbolic");
            tryVerify(() => glyph.visible && glyph.valid && glyph.paintedWidth > 0);
            mockActions.defaultActionName = "third-party.desktop";
            mockActions.defaultActionIcon = "document-open-folder";
            tryCompare(glyph, "roleName", "document-open-folder");
            tryVerify(() => glyph.visible && glyph.valid && glyph.paintedWidth > 0);
        }

        function test_moreActionsUseNativeDispatcher() {
            compare(row.additionalActionCount, 1);
            verify(row.hasOtherActions);
            const more = findChild(row, "wmDeviceMoreActions");
            tryVerify(() => more && more.visible);
            mouseClick(more, more.width / 2, more.height / 2);
            tryCompare(row, "expanded", true);
            tryVerify(() => {
                const openButton = findChild(row, "wmDeviceOtherAction_open");
                return openButton && openButton.visible;
            });
            const open = findChild(row, "wmDeviceOtherAction_open");
            mouseClick(open, open.width / 2, open.height / 2);
            compare(mockActions.requested, "open");
        }

        function test_knownDeviceActionsUseDistinctIcons() {
            compare(row.actionIconRole("Check", "tools-wizard"), "edit-find-symbolic");
            compare(row.actionIconRole("Mount", "media-mount"), "media-mount-symbolic");
            compare(row.actionIconRole("open_in_partitionmanager.desktop", "partitionmanager"),
                "preferences-system-disks-symbolic");
            compare(row.actionIconRole("third-party.desktop", "third-party-icon"), "third-party-icon");
        }

        function test_additionalActionLabelAlignmentWithMissingIcon() {
            mockActions.append({Name: "check", Text: "Check errors", Icon: ""});
            row.expanded = true;
            tryVerify(() => {
                const a = findChild(row, "wmDeviceOtherAction_open");
                const b = findChild(row, "wmDeviceOtherAction_check");
                return a && b && a.visible && b.visible && a.width > 0 && b.width > 0;
            });
            const a = findChild(row, "wmDeviceOtherAction_open");
            const b = findChild(row, "wmDeviceOtherAction_check");
            const al = findChild(a, "wmNativeButtonLabel");
            const bl = findChild(b, "wmNativeButtonLabel");
            verify(al && bl);
            const ag = findChild(a, "wmNativeButtonGlyph");
            const bg = findChild(b, "wmNativeButtonGlyph");
            verify(ag && bg && ag.visible && bg.visible);
            tryVerify(() => ag.valid && bg.valid && ag.paintedWidth > 0 && bg.paintedWidth > 0);
            compare(al.horizontalAlignment, bl.horizontalAlignment);
            tryVerify(() => Math.abs(al.mapToItem(a, 0, 0).x - bl.mapToItem(b, 0, 0).x) <= 1);
            mockActions.remove(1);
        }

        function test_emptyAdditionalActionsKeepsDefault() {
            mockActions.clear();
            tryCompare(row, "additionalActionCount", 0);
            verify(!row.hasOtherActions);
            verify(row.hasDefault);
            mockActions.append({Name: "open", Text: "Open", Icon: "document-open-folder"});
            tryCompare(row, "additionalActionCount", 1);
        }

        function test_busyAndRemovedDevicesCannotBeOperated() {
            row.expanded = true;
            row.busy = true;
            tryCompare(row, "expanded", false);
            verify(!row.canOperate);
            const button = findChild(row, "wmDeviceDefaultAction");
            tryCompare(button, "enabled", false);
            row.triggerAction("MountAndOpen");
            compare(mockActions.requested, "");

            row.busy = false;
            row.present = false;
            verify(!row.canOperate);
            tryCompare(button, "visible", false);
            row.triggerAction("MountAndOpen");
            compare(mockActions.requested, "");
        }
    }
}
