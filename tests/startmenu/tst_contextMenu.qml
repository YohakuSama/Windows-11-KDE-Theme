// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/components" as Start
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/startMenuMetrics.js" as Metrics
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/controlMetrics.js" as ControlMetrics
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/tools.js" as Tools

Item {
    id: host
    width: 420
    height: 300
    Start.ContextMenu { id: menu; anchors.fill: parent }
    ListModel {
        id: sourceModel
        ListElement { title: "First" }
        ListElement { title: "Second" }
    }
    SignalSpy { id: invoked; target: menu; signalName: "actionTriggered" }
    TestCase {
        name: "StartContextMenu"
        when: windowShown
        function init() { menu.close(); tryCompare(menu, "opened", false); invoked.clear(); }
        function test_keyboardSkipsSeparatorsAndDisabled() {
            menu.open([{text: "Open", actionId: "open"},
                {type: "separator"}, {text: "Disabled", actionId: "disabled", enabled: false},
                {text: "Remove", actionId: "remove", actionArgument: 0}], 10, 10, {index: 7});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            compare(popup.contentItem.currentIndex, -1);
            keyClick(Qt.Key_Down);
            compare(popup.contentItem.currentIndex, 0);
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            tryCompare(menu, "opened", false);
            tryCompare(invoked, "count", 1);
            compare(invoked.signalArguments[0][0], "remove");
            compare(invoked.signalArguments[0][1], 0);
            compare(invoked.signalArguments[0][2].index, 7);
        }
        function test_neutralOpeningAndUpNavigation() {
            menu.open([{text: "Open", actionId: "open", icon: "document-open-symbolic"},
                {type: "separator"}, {text: "Remove", actionId: "remove"}], 10, 10, {});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            compare(popup.contentItem.currentIndex, -1);
            tryVerify(() => popup.contentItem.itemAtIndex(0) !== null);
            const row = popup.contentItem.itemAtIndex(0);
            compare(row.height, menu.rowHeight);
            compare(Metrics.menuRowHeight, ControlMetrics.menuItemMinimumHeight);
            compare(Metrics.menuRowRadius, ControlMetrics.controlCornerRadius);
            compare(Metrics.menuRadius, ControlMetrics.overlayCornerRadius);
            compare(Metrics.contentSideMargin, 25);
            compare(Metrics.gridCellWidth, 96);
            compare(Metrics.gridCellHeight, 84);
            compare(Metrics.gridAppIconSize, 32);
            compare(Metrics.listAppIconSize, 24);
            compare(Metrics.categoryCardExtent, 156);
            compare(Metrics.accountMenuMaximumWidth, 278);
            compare(Metrics.contentScrollGutter, 18);
            verify(menu.rowHeight >= Metrics.menuRowHeight);
            compare(row.background.radius, Metrics.menuRowRadius);
            const glyph = findChild(row, "wmStartActionGlyph");
            verify(glyph);
            tryCompare(glyph, "width", Metrics.menuGlyphSize);
            keyClick(Qt.Key_Up);
            compare(popup.contentItem.currentIndex, 2);
            keyClick(Qt.Key_Escape);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
        }
        function test_modelChangesDismissCapturedRow() {
            menu.open([{text: "Open", actionId: "open"}], 10, 10, {model: sourceModel, index: 0});
            tryCompare(menu, "opened", true);
            sourceModel.move(0, 1, 1);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
        }
        function test_submenuReturnRestoresSelection() {
            menu.open([{text: "Open", actionId: "open"},
                {text: "Activity", subActions: [{text: "Current", actionId: "pin"}]}],
                120, 100, {});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            const list = popup.contentItem;
            const originalRect = Qt.rect(popup.x, popup.y, popup.width, popup.height);
            menu.activate(1);
            tryCompare(menu, "opened", true);
            tryVerify(() => list.itemAtIndex(0)?.modelData?.menuBack === true);
            const back = list.itemAtIndex(0);
            mouseClick(back, back.width / 2, back.height / 2);
            compare(list.currentIndex, 1);
            compare(Qt.rect(popup.x, popup.y, popup.width, popup.height), originalRect);
            verify(list.activeFocus);
            compare(invoked.count, 0);
            const rtl = Qt.application.layoutDirection === Qt.RightToLeft;
            keyClick(rtl ? Qt.Key_Left : Qt.Key_Right);
            tryVerify(() => list.itemAtIndex(0)?.modelData?.menuBack === true);
            keyClick(rtl ? Qt.Key_Right : Qt.Key_Left);
            compare(list.currentIndex, 1);
            menu.activate(1);
            keyClick(Qt.Key_Escape);
            tryCompare(menu, "opened", true);
            compare(list.currentIndex, 1);
            keyClick(Qt.Key_Escape);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
        }

        function test_largeMenuBoundedAndDismissible() {
            const actions = [];
            for (let i = 0; i < 30; ++i) actions.push({text: "Action " + i, actionId: "action" + i});
            menu.open(actions, 410, 290, {});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            verify(popup.x >= Metrics.popupEdgeInset && popup.x + popup.width <= host.width - Metrics.popupEdgeInset);
            verify(popup.y >= Metrics.popupEdgeInset && popup.y + popup.height <= host.height - Metrics.popupEdgeInset);
            keyClick(Qt.Key_Escape);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
        }
        function test_outsideAndMouseSelection() {
            menu.open([{text: "Open", actionId: "open"}], 100, 60, {});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            mouseClick(host, 10, 10);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
            menu.open([{text: "Open", actionId: "open"}], 100, 60, {});
            tryCompare(popup, "opened", true);
            mouseClick(host, 10, 10, Qt.RightButton);
            tryCompare(menu, "opened", false);
            compare(invoked.count, 0);
            menu.open([{text: "Open", actionId: "open"}], 100, 60, {});
            tryCompare(popup, "opened", true);
            const row = popup.contentItem.itemAtIndex(0);
            verify(row !== null);
            mouseClick(row, row.width / 2, row.height / 2);
            tryCompare(invoked, "count", 1);
            tryCompare(menu, "opened", false);
        }
        function test_kickerActionIconRoleMapping() {
            compare(Tools.actionIconRole({actionId: "_kicker_favorite_remove", icon: "bookmark-remove"}), "window-unpin-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_favorite_add", icon: "bookmark-new"}), "window-pin-symbolic");
            compare(Tools.actionIconRole({actionId: "addToTaskManager"}), "window-pin-symbolic");
            compare(Tools.actionIconRole({actionId: "editApplication"}), "document-edit-symbolic");
            compare(Tools.actionIconRole({actionId: "manageApplication"}), "edit-delete-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_forgetRecentDocuments"}), "wm-clear-recent-symbolic");
            compare(Tools.actionIconRole({actionId: "forget"}), "wm-forget-item-symbolic");
            compare(Tools.actionIconRole({actionId: "forgetAll"}), "edit-clear-history-symbolic");
            compare(Tools.actionIconRole({actionId: "addToDesktop"}), "wm-add-desktop-symbolic");
            compare(Tools.actionIconRole({actionId: "addToPanel"}), "window-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_fileItem_openWith"}), "system-run-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", text: "新建窗口"}), "window-new-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", text: "新建隐私窗口"}), "wm-inprivate-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", text: "新建隐身窗口"}), "wm-inprivate-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", text: "打开配置文件管理器"}), "user-identity-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", icon: "krunner"}), "plasma-search-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", icon: "ktip", text: "关于此系统"}), "dialog-information-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", icon: "preferences-system-power-management", text: "电源管理"}), "preferences-system-power-management-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_jumpListAction", icon: "input-keyboard", text: "屏幕键盘"}), "input-keyboard-virtual-symbolic");
            compare(Tools.actionIconRole({actionId: "_kicker_recentDocument", icon: "image-x-generic"}), "");

            menu.open([
                {text: "KRunner Settings", actionId: "_kicker_jumpListAction", icon: "krunner"},
                {text: "Bloom.jpg", actionId: "_kicker_recentDocument", icon: "image-x-generic"},
                {text: "Unpin", actionId: "_kicker_favorite_remove"}
            ], 12, 12, {});
            const popup = findChild(menu, "wmStartContextPopup");
            tryCompare(popup, "opened", true);
            const jumpRow = popup.contentItem.itemAtIndex(0);
            const docRow = popup.contentItem.itemAtIndex(1);
            const unpinRow = popup.contentItem.itemAtIndex(2);
            compare(findChild(jumpRow, "wmStartActionGlyph").roleName, "plasma-search-symbolic");
            compare(findChild(docRow, "wmStartRecentDocumentIcon").visible, true);
            compare(findChild(unpinRow, "wmStartActionGlyph").roleName, "window-unpin-symbolic");
            menu.close();
        }
    }
}
