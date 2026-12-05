// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/components" as Start
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/startMenuMetrics.js" as Metrics
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/controlMetrics.js" as ControlMetrics
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/theme.js" as Theme

Item {
    id: host
    width: 560
    height: 520
    QQC2.Button { id: anchor; x: 390; y: 80; width: 130; height: 30; onClicked: menu.openAt(anchor) }
    Start.ViewModeMenu { id: menu; parent: host; modes: ["List", "Grid", "Category"]; onModeChosen: mode => currentMode = mode }
    SignalSpy { id: changed; target: menu; signalName: "modeChosen" }
    TestCase {
        name: "StartViewModePopup"
        when: windowShown
        function init() { menu.close(); anchor.y = 80; menu.currentMode = 0; changed.clear(); }
        function test_anchorAndOutsideDismiss() {
            compare(menu.padding, Metrics.menuInset);
            compare(Metrics.menuRowHeight, ControlMetrics.menuItemMinimumHeight);
            verify(menu.rowExtent >= Metrics.menuRowHeight);
            mouseClick(anchor);
            tryCompare(menu, "opened", true);
            compare(menu.x + menu.width, anchor.x + anchor.width);
            compare(menu.y, anchor.y + anchor.height + Metrics.popupAnchorGap);
            mouseClick(host, 30, 30);
            tryCompare(menu, "opened", false);
            compare(changed.count, 0);
        }
        function test_sameAnchorClosesWithoutReopening() {
            mouseClick(anchor);
            tryCompare(menu, "opened", true);
            mouseClick(anchor);
            tryCompare(menu, "opened", false);
            compare(changed.count, 0);
        }
        function test_sameModeAndSelection() {
            menu.openAt(anchor);
            tryCompare(menu, "opened", true);
            const same = menu.contentItem.itemAtIndex(2);
            verify(same !== null);
            mouseClick(same, same.width / 2, same.height / 2);
            tryCompare(menu, "opened", false);
            tryCompare(changed, "count", 1);
            menu.openAt(anchor);
            tryCompare(menu, "opened", true);
            const different = menu.contentItem.itemAtIndex(0);
            verify(different !== null);
            mouseClick(different, different.width / 2, different.height / 2);
            tryCompare(menu, "opened", false);
            tryCompare(menu, "currentMode", 2);
            compare(changed.count, 2);
        }
        function test_hoverAndKeyboardKeepOneHighlightedRow() {
            menu.currentMode = 1;
            menu.openAt(anchor);
            tryCompare(menu, "opened", true);
            const rows = [0, 1, 2].map(i => menu.contentItem.itemAtIndex(i));
            verify(rows.every(row => row !== null));
            const positions = rows.map(row => row.y);
            mouseMove(rows[0], rows[0].width / 2, rows[0].height / 2);
            tryCompare(rows[0], "rowHighlighted", true);
            compare(rows[1].rowHighlighted, false);
            keyClick(Qt.Key_Down);
            tryCompare(menu.contentItem, "currentIndex", 2);
            tryCompare(rows[2], "rowHighlighted", true);
            compare(rows[0].rowHighlighted, false);
            for (let i = 0; i < rows.length; ++i)
                compare(rows[i].y, positions[i]);
            keyClick(Qt.Key_Return);
            tryCompare(menu, "opened", false);
            compare(changed.count, 1);
            compare(menu.currentMode, 0);
        }
        function test_repeatedChoicesDoNotLeaveOldPopupVisible() {
            const order = [2, 1, 0, 2, 1, 0];
            for (let i = 0; i < order.length; ++i) {
                menu.openAt(anchor);
                tryCompare(menu, "opened", true);
                compare(menu.opacity, 1);
                menu.choose(order[i]);
                tryCompare(menu, "visible", false);
                compare(menu.currentMode, order[i]);
                compare(changed.count, i + 1);
                compare(menu.pendingMode, -1);
            }
        }
        function test_bottomEdgeAndEscape() {
            anchor.y = 470;
            menu.openAt(anchor);
            tryCompare(menu, "opened", true);
            compare(menu.y + menu.height, anchor.y - Metrics.popupAnchorGap);
            keyClick(Qt.Key_Escape);
            tryCompare(menu, "opened", false);
            compare(changed.count, 0);
        }
        function test_popupSurfaceAndStartLogoDualAnimations() {
            compare(String(Theme.menuSurface(Qt.color("#202020"))).toUpperCase(), "#2C2C2C");
            compare(String(Theme.menuSurface(Qt.color("#F9F9F9"))).toUpperCase(), "#F9F9F9");
            const logo = createTemporaryObject(logoComponent, host, { width: 28, height: 28 });
            verify(logo !== null);
            compare(logo.animScale, 1.0);
            // Standalone 4-pane clockwise highlight wave (triggerOrbit) leaves animScale at 1.0.
            logo.triggerOrbit();
            compare(logo.animScale, 1.0);
            tryVerify(() => logo.orbitMix > 0 || !logo.animationsEnabled);
            compare(logo.animScale, 1.0);
            tryCompare(logo, "orbitMix", 0.0, 1200);
            // Unified tap cycle (used by Meta/keyboard activation) runs full press + spring rebound.
            logo.triggerTapCycle();
            tryVerify(() => logo.animScale < 0.9 || !logo.animationsEnabled);
            tryCompare(logo, "animScale", 1.0, 1200);
            // Mouse press-and-rebound shrinks to ~0.80 then overshoots and settles to 1.0.
            logo.beginPress();
            tryVerify(() => logo.animScale < 0.9);
            logo.releaseWithSpring();
            tryCompare(logo, "animScale", 1.0, 1200);
        }
    }
    Component {
        id: logoComponent
        Start.StartLogoIcon {}
    }
}
