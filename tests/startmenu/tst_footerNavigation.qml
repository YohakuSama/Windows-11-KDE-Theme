// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.startmenu/contents/ui/code/footerNavigation.js" as FooterNavigation

TestCase {
    name: "StartFooterNavigation"

    function test_footerPopupPosition_data() {
        return [
            {tag: "account 100%", w: 626, h: 734, left: true, rtl: false},
            {tag: "power 125%", w: 626, h: 734, left: false, rtl: false},
            {tag: "account 160%", w: 626, h: 622, left: true, rtl: false},
            {tag: "power 200%", w: 430, h: 262, left: false, rtl: false},
            {tag: "RTL account", w: 626, h: 622, left: true, rtl: true},
            {tag: "RTL power", w: 430, h: 262, left: false, rtl: true}
        ];
    }

    function test_footerPopupPosition(data) {
        const gap = 8;
        const edge = 8;
        const alignLeft = data.left !== data.rtl;
        const anchor = {x: alignLeft ? 32 : data.w - 72, y: data.h - 48,
                        width: 40, height: 32};
        const p = FooterNavigation.popupPosition(anchor, data.w, data.h,
            168, 120, gap, edge, alignLeft);
        compare(p.height, 120);
        compare(p.y + p.height, anchor.y - gap);
        compare(alignLeft ? p.x : p.x + 168, alignLeft ? anchor.x : anchor.x + anchor.width);
        verify(p.x >= edge && p.x + 168 <= data.w - edge);
        verify(p.y >= edge && p.y + 120 <= data.h - edge);
    }

    function test_footerPopupClampsWhenSpaceIsLimited() {
        const p = FooterNavigation.popupPosition({x: 8, y: 10, width: 40, height: 24},
            200, 240, 168, 120, 8, 8, false);
        compare(p.x, 8);
        compare(p.y, 42);
        const cramped = FooterNavigation.popupPosition({x: 8, y: 30, width: 40, height: 24},
            200, 150, 168, 120, 8, 8, true);
        compare(cramped.y, 62);
        compare(cramped.height, 80);
        const above = FooterNavigation.popupPosition({x: 8, y: 102, width: 40, height: 32},
            200, 150, 168, 120, 8, 8, true);
        compare(above.y, 8);
        compare(above.height, 86);
        compare(above.y + above.height, 102 - 8);
    }

    function test_nextEnabledIndex_data() {
        return [
            { tag: "first", available: [false, true, false, true], current: -1, direction: 1, expected: 1 },
            { tag: "skip disabled", available: [false, true, false, true], current: 1, direction: 1, expected: 3 },
            { tag: "wrap forward", available: [false, true, false, true], current: 3, direction: 1, expected: 1 },
            { tag: "wrap backward", available: [false, true, false, true], current: 1, direction: -1, expected: 3 },
            { tag: "last", available: [false, true, false, true], current: -1, direction: -1, expected: 3 },
            { tag: "all disabled", available: [false, false], current: -1, direction: 1, expected: -1 },
            { tag: "power without hibernate", available: [false, false, false, false, true, false, true, true], current: 4, direction: 1, expected: 6 },
            { tag: "power with hibernate", available: [false, false, false, false, true, true, true, true], current: 4, direction: 1, expected: 5 },
            { tag: "power wraps backwards", available: [false, false, false, false, true, true, true, true], current: 4, direction: -1, expected: 7 },
            { tag: "no rows", available: [], current: 0, direction: 1, expected: -1 },
            { tag: "one enabled", available: [false, true, false], current: 1, direction: -1, expected: 1 },
            { tag: "stale index", available: [true, false, true], current: 12, direction: 1, expected: 0 },
            { tag: "current disabled", available: [true, true, false], current: 2, direction: -1, expected: 1 }
        ]
    }

    function test_nextEnabledIndex(data) {
        compare(FooterNavigation.nextEnabledIndex(data.available, data.current, data.direction), data.expected)
    }
}
