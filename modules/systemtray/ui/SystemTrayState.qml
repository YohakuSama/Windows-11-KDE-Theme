/*
    SPDX-FileCopyrightText: 2020 Konrad Materka <materka@gmail.com>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

//This object contains state of the SystemTray, mainly related to the 'expanded' state
QtObject {
    id: systemTrayState
    //true if System Tray is 'expanded'. It may be when:
    // - there is an active applet or
    // - 'Status and Notification' with hidden items is shown
    property bool expanded: false
    property bool popupVisible: false
    signal hostExpansionRequested(bool value)
    // Hide the native surface before changing its route/geometry on close
    // or when switching between the two independent native tray dialogs.
    signal popupClosing()
    signal mainPopupClosing()
    signal overflowPopupClosing()
    // Refresh anchor and reclaim focus when switching routes inside an already-open popup.
    signal routeActivated()

    function reconcileHostExpansion(value) {
        if (acceptExpandedChange) {
            expanded = value;
        } else {
            hostExpansionRequested(expanded);
        }
    }
    // Overflow and Quick Settings are distinct homes hosted by independent
    // native popups so switching between them never steals a closing surface.
    property bool overflowMode: false
    property bool quickSettingsRoute: false
    readonly property bool overflowOpen: expanded && overflowMode && !activeApplet
    readonly property bool overflowSessionOpen: expanded && overflowMode
    readonly property bool quickSettingsOpen: expanded && !overflowMode && !activeApplet
    readonly property bool quickSettingsSessionOpen: quickSettingsOpen || (expanded && quickSettingsRoute)

    function closePopup() {
        expanded = false;
        if (typeof Plasmoid.restoreShellPopupFocus === "function")
            Plasmoid.restoreShellPopupFocus();
    }

    // Return only to the home that actually launched the detail. A panel
    // applet (or its shortcut) has no parent page: Back dismisses it.
    function backFromApplet() {
        if (!expanded || !activeApplet) return;
        if (overflowMode || quickSettingsRoute) {
            if (overflowMode)
                mainPopupClosing();
            setActiveApplet(null);
            routeActivated();
        } else {
            closePopup();
        }
    }

    function toggleHome(overflow, wasOpen) {
        const close = wasOpen === undefined
            ? (overflow ? overflowSessionOpen : quickSettingsSessionOpen) : wasOpen;
        if (close) {
            closePopup();
            return;
        }
        if (overflow && expanded && !overflowOpen)
            mainPopupClosing();
        else if (!overflow && overflowOpen)
            overflowPopupClosing();
        overflowMode = overflow;
        quickSettingsRoute = !overflow;
        setActiveApplet(null);
        expanded = true;
        routeActivated();
    }
    //set when there is an applet selected
    property Item activeApplet
    property bool changingApplet: false

    //allow expanded change only when activated at least once
    //this is to suppress expanded state change during Plasma startup
    property bool acceptExpandedChange: false

    // These properties allow us to keep track of where the expanded applet
    // was and is on the panel, allowing PlasmoidPopupContainer.qml to animate
    // depending on their locations.
    property int oldVisualIndex: -1
    property int newVisualIndex: -1

    function setActiveApplet(applet, visualIndex, origin) {

        // Applets which prefer to always show their full
        // representation will always be expanded, there's
        // no need to activate them.
        if (changingApplet || applet === activeApplet) return;
        if (applet && applet.preferredRepresentation == applet.fullRepresentation) return;
        if (applet && applet.preferredRepresentation) return;

        if (visualIndex === undefined) {
            oldVisualIndex = -1
            newVisualIndex = -1
        } else {
            oldVisualIndex = (activeApplet && activeApplet.status === PlasmaCore.Types.PassiveStatus) ? 9999 : newVisualIndex
            newVisualIndex = visualIndex
        }

        if (applet && overflowOpen)
            overflowPopupClosing();

        changingApplet = true;
        if (origin !== undefined) {
            overflowMode = origin === "overflow";
            quickSettingsRoute = origin === "quick";
        }
        const oldApplet = activeApplet;
        try {
            // The outgoing native view closes before the new page is shown.
            // Its expandedChanged handler must not close the new home.
            if (oldApplet)
                oldApplet.expanded = false;
            if (applet)
                applet.expanded = true;
            activeApplet = applet;
            if (applet) {
                expanded = true;
                routeActivated();
            }
        } finally {
            changingApplet = false;
        }
    }

    onExpandedChanged: {
        if (expanded) {
            Plasmoid.status = PlasmaCore.Types.RequiresAttentionStatus
        } else {
            popupClosing();
            Plasmoid.status = PlasmaCore.Types.PassiveStatus;
            if (activeApplet) {
                // if not expanded we don't have an active applet anymore
                setActiveApplet(null)
            }
            overflowMode = false
            quickSettingsRoute = false
        }
        acceptExpandedChange = false
        hostExpansionRequested(expanded)
    }

    //listen on SystemTray AppletInterface signals
    readonly property Connections plasmoidConnections: Connections {
        target: Plasmoid
        //emitted when activation is requested, for example by using a global keyboard shortcut
        function onActivated() {
            systemTrayState.acceptExpandedChange = true
        }
    }

    readonly property Connections activeAppletConnections: Connections {
        target: systemTrayState.activeApplet

        function onExpandedChanged() {
            if (!systemTrayState.changingApplet && systemTrayState.activeApplet
                    && !systemTrayState.activeApplet.expanded) {
                systemTrayState.expanded = false
            }
        }
    }
}
