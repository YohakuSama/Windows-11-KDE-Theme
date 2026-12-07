// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtTest

Item {
    id: root
    width: 320
    height: 48

    property bool mainDialogVisible: false
    property bool overflowDialogVisible: false
    property int mainOpenCalls: 0
    property int mainRefreshCalls: 0
    property int overflowOpenCalls: 0
    property bool closeSawOutgoingPage: false
    property bool switchHidMainBeforeReset: false
    property bool switchHidOverflowBeforeApplet: false

    function syncTrayPopups() {
        const wantOverflow = trayState.overflowOpen;
        const wantMain = trayState.expanded && !wantOverflow;
        if (!wantMain && root.mainDialogVisible)
            root.mainDialogVisible = false;
        if (!wantOverflow && root.overflowDialogVisible)
            root.overflowDialogVisible = false;
        if (wantMain) {
            if (!root.mainDialogVisible) {
                root.mainDialogVisible = true;
                root.mainOpenCalls++;
            } else {
                root.mainRefreshCalls++;
            }
        }
        if (wantOverflow && !root.overflowDialogVisible) {
            root.overflowDialogVisible = true;
            root.overflowOpenCalls++;
        }
    }

    Item {
        // Mirrors main.qml's unnamed MouseArea wrapper around Connections under Bound mode.
        anchors.fill: parent

        QtObject {
            id: trayState
            property bool expanded: false
            property bool overflowMode: false
            property bool quickSettingsRoute: false
            property Item activeApplet: null
            readonly property bool overflowOpen: expanded && overflowMode && !activeApplet
            readonly property bool overflowSessionOpen: expanded && overflowMode
            readonly property bool quickSettingsOpen: expanded && !overflowMode && !activeApplet
            readonly property bool quickSettingsSessionOpen: quickSettingsOpen || (expanded && quickSettingsRoute)
            signal popupClosing()
            signal mainPopupClosing()
            signal overflowPopupClosing()
            signal routeActivated()
            onExpandedChanged: {
                if (!expanded) {
                    popupClosing();
                    activeApplet = null;
                    overflowMode = false;
                    quickSettingsRoute = false;
                }
            }

            function openNativeHiddenApplet(applet) {
                if (applet && overflowOpen)
                    overflowPopupClosing();
                overflowMode = overflowOpen;
                quickSettingsRoute = false;
                activeApplet = applet;
                expanded = true;
                routeActivated();
            }

            function backFromApplet() {
                if (!expanded || !activeApplet) return;
                if (overflowMode || quickSettingsRoute) {
                    if (overflowMode)
                        mainPopupClosing();
                    activeApplet = null;
                    routeActivated();
                } else {
                    expanded = false;
                }
            }

            function toggleHome(overflow, wasOpen) {
                const close = wasOpen === undefined
                    ? (overflow ? overflowSessionOpen : quickSettingsSessionOpen) : wasOpen;
                if (close) {
                    expanded = false;
                    return;
                }
                if (overflow && expanded && !overflowOpen)
                    mainPopupClosing();
                else if (!overflow && overflowOpen)
                    overflowPopupClosing();
                overflowMode = overflow;
                quickSettingsRoute = !overflow;
                activeApplet = null;
                expanded = true;
                routeActivated();
            }
        }

        Connections {
            target: trayState
            function onPopupClosing() {
                root.closeSawOutgoingPage = trayState.activeApplet !== null;
                root.syncTrayPopups();
            }
            function onMainPopupClosing() {
                root.switchHidMainBeforeReset = root.mainDialogVisible && !trayState.overflowOpen;
                if (root.mainDialogVisible)
                    root.mainDialogVisible = false;
            }
            function onOverflowPopupClosing() {
                root.switchHidOverflowBeforeApplet = root.overflowDialogVisible && trayState.overflowOpen;
                if (root.overflowDialogVisible)
                    root.overflowDialogVisible = false;
            }
            function onExpandedChanged() {
                if (trayState.expanded) Qt.callLater(root.syncTrayPopups);
            }
            function onOverflowOpenChanged() { Qt.callLater(root.syncTrayPopups); }
            function onRouteActivated() { Qt.callLater(root.syncTrayPopups); }
        }
    }

    Item { id: fakeHiddenApplet }

    TestCase {
        name: "TrayPopupSyncBound"
        when: windowShown

        function test_repeatedOpenDoesNotReplayShowAndCloseKeepsRoute() {
            root.closeSawOutgoingPage = false;
            const before = root.mainOpenCalls;
            trayState.activeApplet = fakeHiddenApplet;
            trayState.expanded = true;
            tryCompare(root, "mainDialogVisible", true);
            root.syncTrayPopups();
            root.syncTrayPopups();
            compare(root.mainOpenCalls, before + 1);
            trayState.expanded = false;
            compare(root.mainDialogVisible, false);
            verify(root.closeSawOutgoingPage);
            compare(trayState.activeApplet, null);
        }

        function test_backKeepsOnlyTheActualParentRoute() {
            // Hidden applet activated without an open overflow grid.
            trayState.openNativeHiddenApplet(fakeHiddenApplet);
            tryCompare(root, "mainDialogVisible", true);
            trayState.backFromApplet();
            compare(root.mainDialogVisible, false);
            compare(trayState.expanded, false);
            compare(trayState.quickSettingsOpen, false);

            // Win+A tile: Back stays within Quick Settings.
            trayState.toggleHome(false);
            trayState.activeApplet = fakeHiddenApplet;
            tryCompare(root, "mainDialogVisible", true);
            trayState.backFromApplet();
            compare(trayState.quickSettingsOpen, true);
            compare(root.mainDialogVisible, true);
            trayState.activeApplet = fakeHiddenApplet;
            trayState.toggleHome(false);
            compare(trayState.expanded, false);
            compare(root.mainDialogVisible, false);

            // Overflow icon: Back returns to the overflow grid.
            trayState.toggleHome(true);
            tryCompare(root, "overflowDialogVisible", true);
            trayState.openNativeHiddenApplet(fakeHiddenApplet);
            tryCompare(root, "mainDialogVisible", true);
            trayState.backFromApplet();
            tryCompare(root, "overflowDialogVisible", true);
            compare(root.mainDialogVisible, false);
            trayState.openNativeHiddenApplet(fakeHiddenApplet);
            tryCompare(root, "mainDialogVisible", true);
            compare(trayState.overflowSessionOpen, true);
            trayState.toggleHome(true);
            compare(trayState.expanded, false);
            compare(root.mainDialogVisible, false);
            compare(root.overflowDialogVisible, false);
        }

        function test_quickSettingsAndOverflowToggleWithoutReferenceError() {
            compare(root.mainDialogVisible, false);
            compare(root.overflowDialogVisible, false);

            // Open Quick Settings (Win+A)
            trayState.toggleHome(false);
            compare(trayState.quickSettingsOpen, true);
            compare(trayState.overflowOpen, false);
            tryCompare(root, "mainDialogVisible", true);
            compare(root.overflowDialogVisible, false);

            // Switch directly to Show Hidden Icons ("^"): main dialog hides synchronously before route resets
            root.switchHidMainBeforeReset = false;
            trayState.toggleHome(true);
            verify(root.switchHidMainBeforeReset);
            compare(root.mainDialogVisible, false);
            compare(trayState.quickSettingsOpen, false);
            compare(trayState.overflowOpen, true);
            tryCompare(root, "overflowDialogVisible", true);
            compare(root.mainDialogVisible, false);

            // Selecting an applet inside overflow hides overflow synchronously before switching to main dialog
            root.switchHidOverflowBeforeApplet = false;
            trayState.openNativeHiddenApplet(fakeHiddenApplet);
            verify(root.switchHidOverflowBeforeApplet);
            compare(root.overflowDialogVisible, false);
            compare(trayState.overflowOpen, false);
            tryCompare(root, "mainDialogVisible", true);
            compare(root.overflowDialogVisible, false);

            // Closing resets both popups
            trayState.expanded = false;
            trayState.activeApplet = null;
            trayState.overflowMode = false;
            compare(root.mainDialogVisible, false);
            compare(root.overflowDialogVisible, false);

            // Cross-entry switch while main dialog is already visible refreshes focus/anchor without reopening
            trayState.openNativeHiddenApplet(fakeHiddenApplet);
            tryCompare(root, "mainDialogVisible", true);
            const openBefore = root.mainOpenCalls;
            const refreshBefore = root.mainRefreshCalls;
            trayState.toggleHome(false);
            compare(trayState.quickSettingsOpen, true);
            tryCompare(root, "mainRefreshCalls", refreshBefore + 1);
            compare(root.mainOpenCalls, openBefore);
            trayState.expanded = false;
        }
    }
}
