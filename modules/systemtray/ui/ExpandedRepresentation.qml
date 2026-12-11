/*
    SPDX-FileCopyrightText: 2016 Marco Martin <mart@koyotic.space>
    SPDX-FileCopyrightText: 2020 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: LGPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris

import "components" as Components
import "js/colorType.js" as ColorType
import "js/trayMetrics.js" as TrayMetrics
import "js/popupGeometry.js" as PopupGeometry

Item {
    id: popup

    required property Item trayRoot
    required property SystemTrayState trayState
    required property PlasmaCore.Dialog popupDialog
    property Item preloadHost: null

    // Use the genuine 26H2 shell accent (AccentLight2 in dark mode, AccentDark1 in light mode).
    readonly property color shellAccent: ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)

    // Never derive the window's initial size from an effectively hidden
    // QQuickLayout. The native popup is sized before the window is mapped.
    readonly property rect screenRect: trayRoot.effectiveScreenGeometry
    readonly property int availableWidth: PopupGeometry.availableExtent(screenRect.width,
        trayRoot.vertical ? trayRoot.panelExtent : 0, 24, 720)
    readonly property int availableHeight: PopupGeometry.availableExtent(screenRect.height,
        trayRoot.vertical ? 0 : trayRoot.panelExtent, 24, 720)
    // The configured scale is a ceiling. Small work areas shrink the grid
    // before mapping, without using physical DPI or depending on panel length.
    readonly property real uiScale: Math.max(0.35, Math.min(Plasmoid.configuration.scale / 100,
        availableWidth / (quickHome || quickDetail ? TrayMetrics.quickPanelWidth : TrayMetrics.standardFlyoutWidth),
        availableHeight / TrayMetrics.quickDetailMinimumHeight))
    property bool closingQuickSettingsRoute: false
    property Item previousAnimatedApplet: null
    property bool popupOpenSettled: false
    readonly property bool drillAnimating: homeDrillAnim.running || detailDrillAnim.running
    readonly property Item effectiveApplet: container.displayedApplet
    readonly property bool effectiveQuickRoute: trayState.expanded ? trayState.quickSettingsRoute : closingQuickSettingsRoute

    function resetDrillTransforms() {
        homeDrillAnim.stop();
        detailDrillAnim.stop();
        homeDrillTranslate.x = 0;
        actionPanel.opacity = 1;
        detailDrillTranslate.x = 0;
        container.opacity = 1;
    }

    function playHomeDrillEntrance(offsetX) {
        detailDrillAnim.stop();
        detailDrillTranslate.x = 0;
        container.opacity = 1;
        if (Kirigami.Units.shortDuration <= 0) {
            resetDrillTransforms();
            return;
        }
        homeDrillAnim.stop();
        homeDrillTranslate.x = offsetX;
        actionPanel.opacity = 0;
        homeDrillAnim.start();
    }

    function playDetailDrillEntrance(offsetX) {
        homeDrillAnim.stop();
        homeDrillTranslate.x = 0;
        actionPanel.opacity = 1;
        if (Kirigami.Units.shortDuration <= 0) {
            resetDrillTransforms();
            return;
        }
        detailDrillAnim.stop();
        detailDrillTranslate.x = offsetX;
        container.opacity = 0;
        detailDrillAnim.start();
    }

    onEffectiveAppletChanged: {
        const prev = previousAnimatedApplet;
        previousAnimatedApplet = effectiveApplet;
        if (!popupOpenSettled || !popupDialog.visible || !trayState.expanded || trayState.overflowOpen) {
            resetDrillTransforms();
            return;
        }
        const mirrored = LayoutMirroring.enabled || Qt.application.layoutDirection === Qt.RightToLeft;
        const distance = Math.max(12, Math.round(28 * uiScale));
        if (effectiveApplet !== null) {
            playDetailDrillEntrance(mirrored ? -distance : distance);
        } else if (prev !== null) {
            playHomeDrillEntrance(mirrored ? distance : -distance);
        }
    }

    ParallelAnimation {
        id: homeDrillAnim
        NumberAnimation {
            target: homeDrillTranslate
            property: "x"
            to: 0
            duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
        }
        NumberAnimation {
            target: actionPanel
            property: "opacity"
            to: 1
            duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
        }
    }

    ParallelAnimation {
        id: detailDrillAnim
        NumberAnimation {
            target: detailDrillTranslate
            property: "x"
            to: 0
            duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
        }
        NumberAnimation {
            target: container
            property: "opacity"
            to: 1
            duration: Kirigami.Units.shortDuration > 0 ? 167 : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0, 0, 0, 1, 1, 1]
        }
    }
    Connections {
        target: popup.trayState
        function onExpandedChanged() {
            if (popup.trayState.expanded)
                popup.closingQuickSettingsRoute = popup.trayState.quickSettingsRoute;
        }
        function onQuickSettingsRouteChanged() {
            if (popup.trayState.expanded)
                popup.closingQuickSettingsRoute = popup.trayState.quickSettingsRoute;
        }
    }

    readonly property bool quickHome: !effectiveApplet && !trayState.overflowMode
    // One rounded settings card for home and all themed detail pages.
    // Never switch between KSVG frame insets and our card when navigating.
    readonly property bool customCard: !effectiveApplet || themedActive
    readonly property bool wmNativePopupBackground: !customCard
    readonly property bool quickDetail: themedActive && (effectiveQuickRoute
        || (!trayState.overflowMode && ["network", "bluetooth", "volume", "battery", "brightness"]
            .includes(container.activeRouteName)))
    readonly property int frameWidth: customCard ? 0 : Math.round(popupDialog.margins.left + popupDialog.margins.right)
    readonly property int frameHeight: customCard ? 0 : Math.round(popupDialog.margins.top + popupDialog.margins.bottom)
    readonly property int popupWidth: TrayMetrics.flyoutWidth(availableWidth, uiScale,
        false, frameWidth, quickHome || quickDetail)
    Mpris.Mpris2Model { id: mediaModel }
    readonly property int mediaGap: Math.round(TrayMetrics.mediaCardGap * uiScale)
    readonly property int mediaHeight: Math.round(TrayMetrics.mediaCardHeight * uiScale)
    readonly property bool separatedMedia: !effectiveApplet && !trayState.overflowMode
        && mediaCard.hasSession && TrayMetrics.mediaFits(availableHeight,
            actionPanel.minimumHomeHeight, mediaGap, mediaHeight)
    readonly property int settingsBudget: Math.max(1, availableHeight - (separatedMedia ? mediaGap + mediaHeight : 0))
    readonly property int quickCardHeight: TrayMetrics.quickSettingsHeight(settingsBudget,
        actionPanel.nominalHomeHeight, (quickDetail || (quickHome && !separatedMedia))
            ? Math.round(TrayMetrics.quickDetailMinimumHeight * uiScale) : 0)
    readonly property int popupHeight: Math.max(1, Math.min(availableHeight - frameHeight,
        quickHome || quickDetail ? quickCardHeight + (separatedMedia ? mediaGap + mediaHeight : 0)
        : Math.max(360, Kirigami.Units.gridUnit * 24)))

    implicitWidth: popupWidth
    implicitHeight: popupHeight
    Layout.minimumWidth: popupWidth
    Layout.preferredWidth: popupWidth
    Layout.maximumWidth: popupWidth
    Layout.minimumHeight: popupHeight
    Layout.preferredHeight: popupHeight
    Layout.maximumHeight: popupHeight

    // The native Dialog suppresses its rectangular blur when NoBackground
    // is selected. Enable only the two rounded card regions after layout.
    property bool splitAcrylic: false
    property alias wmPopupAcrylicActive: popup.splitAcrylic
    readonly property bool allowSplitAcrylic: (Plasmoid.containmentDisplayHints
        & PlasmaCore.Types.ContainmentPrefersOpaqueBackground) === 0

    function applySplitBlur(force = false, preOpen = false) {
        if (!popup.popupDialog || (!popup.popupDialog.visible && !preOpen))
            return;
        if (!popup.customCard || !popup.allowSplitAcrylic) {
            popup.splitAcrylic = Plasmoid.setSplitPopupBlur(popup,
                settingsSurface, settingsSurface, mediaCard.radius, false);
            return;
        }
        const firstCard = popup.separatedMedia ? mediaCard : settingsSurface;
        popup.splitAcrylic = Plasmoid.setSplitPopupBlur(popup,
            firstCard, settingsSurface, mediaCard.radius, true);
    }

    function refreshSplitBlur() { popup.applySplitBlur(true, false); }

    function scheduleSplitBlur(force = false) {
        // Coalesce the route, native frame and card geometry updates.
        Qt.callLater(popup.refreshSplitBlur);
    }
    onSeparatedMediaChanged: popup.scheduleSplitBlur()
    onCustomCardChanged: popup.scheduleSplitBlur()
    onQuickDetailChanged: popup.scheduleSplitBlur()
    onQuickHomeChanged: popup.scheduleSplitBlur()
    onAllowSplitAcrylicChanged: popup.scheduleSplitBlur()
    Connections {
        target: popup.trayState
        function onActiveAppletChanged() { popup.scheduleSplitBlur(); }
    }
    Connections {
        target: Plasmoid
        function onPopupBlurPreferencesChanged() { popup.scheduleSplitBlur(); }
    }
    onWidthChanged: popup.scheduleSplitBlur()
    onHeightChanged: popup.scheduleSplitBlur()

    property alias plasmoidContainer: container

    function resetQuickSettings() { actionPanel.resetScroll(); }

    Connections {
        target: popup.popupDialog
        function onVisibleChanged() {
            if (popup.popupDialog.visible) {
                popup.previousAnimatedApplet = popup.effectiveApplet;
                popup.resetDrillTransforms();
                Qt.callLater(() => {
                    if (popup.popupDialog.visible)
                        popup.popupOpenSettled = true;
                });
                if (popup.quickHome)
                    container.triggerOpportunisticWifiScan();
            } else {
                popup.popupOpenSettled = false;
                popup.previousAnimatedApplet = null;
                popup.resetDrillTransforms();
            }
        }
    }

    function focusCurrentPage() {
        if (trayState.activeApplet) {
            container.forceActiveFocus();
        } else {
            actionPanel.forceActiveFocus();
        }
    }

    readonly property bool themedActive: container.themedActive
    readonly property bool unknownActive: effectiveApplet && !popup.themedActive

    readonly property var flyoutToPlugin: ({
        "network":    "org.kde.plasma.networkmanagement",
        "bluetooth":  "org.kde.plasma.bluetooth",
        "volume":     "org.kde.plasma.volume",
        "battery":    "org.kde.plasma.battery",
        "brightness": "org.kde.plasma.brightness"
    })

    function activateFlyout(name) {
        const pluginId = flyoutToPlugin[name]
        if (!pluginId) return
        const applet = Plasmoid.appletForPluginId(pluginId)
        if (applet) {
            trayState.setActiveApplet(applet, undefined, "quick")
            return
        }
        const settings = {
            network: "kcm_networkmanagement", bluetooth: "kcm_bluetooth",
            volume: "kcm_pulseaudio", battery: "kcm_powerdevilprofilesconfig",
            brightness: "kcm_powerdevilprofilesconfig"
        }
        KCMUtils.KCMLauncher.openSystemSettings(settings[name])
    }

    // Header — only for unknown (non-themed) applets. Themed pages have their
    // own PageHeader; the action panel is self-contained.
    PlasmaExtras.PlasmoidHeading {
        id: plasmoidHeading
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        visible: popup.unknownActive
        height: trayHeading.height + bottomPadding + container.headingHeight
        Behavior on height {
            NumberAnimation { duration: Kirigami.Units.shortDuration / 2; easing.type: Easing.InOutQuad }
        }
    }

    Rectangle {
        id: settingsSurface
        objectName: "wmSharedQuickSettingsCard"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: popup.quickHome ? popup.quickCardHeight : popup.popupHeight
        visible: popup.customCard
        radius: mediaCard.radius
        color: mediaCard.surfaceColor
        border.width: 1
        border.color: mediaCard.outlineColor
        // Observe the actual painted surface, not the intermediate layout.
        // A radius change can alter the blur mask without resizing the window.
        onXChanged: popup.scheduleSplitBlur()
        onYChanged: popup.scheduleSplitBlur()
        onWidthChanged: popup.scheduleSplitBlur()
        onHeightChanged: popup.scheduleSplitBlur()
        onRadiusChanged: popup.scheduleSplitBlur()
        z: -1
    }

    ColumnLayout {
        id: expandedRepresentation
        anchors.fill: parent
        spacing: plasmoidHeading.visible ? plasmoidHeading.bottomPadding : 0

        // Header content (unknown applets only)
        RowLayout {
            id: trayHeading
            Layout.fillWidth: true
            visible: plasmoidHeading.visible

            Components.NativeToolButton {
                id: backButton
                visible: popup.trayState.activeApplet && popup.trayState.activeApplet.expanded
                nativeRole: mirrored ? "go-next-symbolic" : "go-previous-symbolic"
                text: i18nc("@action:button", "Go Back")
                KeyNavigation.down: container
                onClicked: if (typeof popup.trayState.activeApplet?.backAction !== "undefined" && popup.trayState.activeApplet.backAction.enabled) {
                    popup.trayState.activeApplet?.backAction.trigger()
                } else {
                    popup.trayState.backFromApplet()
                }
            }

            Kirigami.Heading {
                Layout.fillWidth: true
                leftPadding: 0
                level: 1
                text: popup.trayState.activeApplet ? popup.trayState.activeApplet.plasmoid.title : i18n("Status and Notifications")
                maximumLineCount: 1
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }

            Repeater {
                id: primaryActionButtons
                model: actionsButton.applet ? actionsButton.applet.Plasmoid.contextualActions.filter(a => !a.isSeparator && a.priority === PlasmaCore.Action.HighPriority) : []
                delegate: PlasmaComponents.ToolButton {
                    id: actionButton
                    required property int index
                    required property PlasmaCore.Action modelData
                    property PlasmaCore.Action qAction: modelData
                    visible: qAction && qAction.visible
                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        active: false
                        roundToIconSize: false
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        source: actionButton.qAction ? actionButton.qAction.icon.name : ""
                    }
                    enabled: qAction && qAction.enabled
                    checkable: qAction && qAction.checkable
                    checked: qAction && qAction.checked
                    display: PlasmaComponents.AbstractButton.IconOnly
                    text: qAction ? qAction.text : ""
                    KeyNavigation.down: backButton.KeyNavigation.down
                    KeyNavigation.left: (index > 0) ? primaryActionButtons.itemAt(index - 1) : backButton
                    KeyNavigation.right: (index < primaryActionButtons.count - 1) ? primaryActionButtons.itemAt(index + 1) : actionsButton.visible ? actionsButton : actionsButton.KeyNavigation.right
                    PlasmaComponents.ToolTip { text: actionButton.text }
                    onClicked: if (qAction) qAction.trigger()
                }
            }

            Components.NativeToolButton {
                id: actionsButton
                visible: visibleActions > 0
                enabled: visibleActions > 1 || (singleAction && singleAction.enabled)
                checked: visibleActions > 1 ? configMenu.status !== PlasmaExtras.Menu.Closed : singleAction && singleAction.checked
                property QtObject applet: popup.trayState.activeApplet || popup.trayRoot
                property int visibleActions: actions.length
                property PlasmaCore.Action singleAction: visibleActions === 1 && menuItemFactory.object ? menuItemFactory.object.action : null
                readonly property var actions: applet ? applet.plasmoid.contextualActions.filter(action => {
                    return action.visible && action.priority === PlasmaCore.Action.NormalPriority && action !== applet.plasmoid.internalAction("configure")
                }).reduce((dst, action, i, src) => {
                    if (!action.isSeparator) { const p = src[i - 1]; if (p?.isSeparator && dst.length > 0) dst.push(p); dst.push(action) }
                    return dst
                }, []) : []
                nativeRole: "application-menu"
                checkable: visibleActions > 1 || (singleAction && singleAction.checkable)
                contentItem.opacity: visibleActions > 1 ? 1 : 0
                display: visibleActions > 1 && nativeIcon.length === 0 ? PlasmaComponents.AbstractButton.TextOnly
                    : PlasmaComponents.AbstractButton.IconOnly
                text: singleAction ? singleAction.text : i18n("More actions")
                Accessible.role: singleAction ? Accessible.Button : Accessible.ButtonMenu
                KeyNavigation.down: backButton.KeyNavigation.down
                KeyNavigation.right: configureButton.visible ? configureButton : configureButton.KeyNavigation.right
                Kirigami.Icon {
                    parent: actionsButton
                    anchors.centerIn: parent
                    active: false
                    roundToIconSize: false
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: actionsButton.singleAction !== null ? actionsButton.singleAction.icon.name : ""
                    visible: actionsButton.singleAction
                }
                onToggled: if (visibleActions > 1) { checked ? configMenu.openRelative() : configMenu.close() }
                onClicked: if (singleAction) singleAction.trigger()
                PlasmaComponents.ToolTip { text: actionsButton.text }
                PlasmaExtras.Menu { id: configMenu; visualParent: actionsButton; placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup }
                Instantiator {
                    id: menuItemFactory
                    model: actionsButton.actions
                    delegate: PlasmaExtras.MenuItem { id: menuItem; required property PlasmaCore.Action modelData; action: modelData }
                    onObjectAdded: (index, object) => configMenu.addMenuItem(object)
                    onObjectRemoved: (index, object) => configMenu.removeMenuItem(object)
                }
            }
            Components.NativeToolButton {
                id: configureButton
                nativeRole: "configure"
                visible: actionsButton.applet && actionsButton.applet.plasmoid.internalAction("configure")
                text: {
                    const a = actionsButton.applet
                    const action = a ? a.plasmoid.internalAction("configure") : null
                    return action ? action.text : ""
                }
                KeyNavigation.down: backButton.KeyNavigation.down
                KeyNavigation.left: actionsButton.visible ? actionsButton : actionsButton.KeyNavigation.left
                KeyNavigation.right: pinButton
                PlasmaComponents.ToolTip { text: parent.visible ? parent.text : "" }
                onClicked: actionsButton.applet.plasmoid.internalAction("configure").trigger()
            }
            Components.NativeToolButton {
                id: pinButton
                checkable: true
                checked: Plasmoid.configuration.pin
                onToggled: Plasmoid.configuration.pin = checked
                nativeRole: "window-pin"
                text: i18n("Keep Open")
                KeyNavigation.down: backButton.KeyNavigation.down
                KeyNavigation.left: configureButton.visible ? configureButton : configureButton.KeyNavigation.left
                KeyNavigation.tab: container.currentItem?.nextItemInFocusChain() ?? null
                PlasmaComponents.ToolTip { text: parent.text }
            }
        }

        // Quick Settings home (MediaCard + ActionPanel). Overflow uses its own native dialog.
        ColumnLayout {
            id: actionPanelMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !popup.effectiveApplet
            spacing: 0

            Components.MediaCard {
                id: mediaCard
                Layout.fillWidth: true
                Layout.preferredHeight: popup.mediaHeight
                Layout.minimumHeight: popup.mediaHeight
                Layout.maximumHeight: popup.mediaHeight
                Layout.bottomMargin: popup.mediaGap
                uiScale: popup.uiScale
                playerModel: mediaModel
                player: mediaModel.currentPlayer
                acrylic: popup.splitAcrylic
                visible: popup.separatedMedia
                onXChanged: popup.scheduleSplitBlur()
                onYChanged: popup.scheduleSplitBlur()
                onWidthChanged: popup.scheduleSplitBlur()
                onHeightChanged: popup.scheduleSplitBlur()
            }

            Item {
                id: settingsCard
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: popup.quickCardHeight
                Layout.minimumHeight: popup.quickCardHeight
                Layout.maximumHeight: popup.quickCardHeight
                visible: !popup.effectiveApplet
                clip: popup.drillAnimating
                ActionPanel {
                    id: actionPanel
                    anchors.fill: parent
                    transform: Translate { id: homeDrillTranslate; x: 0 }
                    uiScale: popup.uiScale
                    availableHeight: popup.settingsBudget
                    frameInset: 0
                    shellAccent: popup.shellAccent
                    acrylic: popup.splitAcrylic
                    onVisibleChanged: {
                        if (visible && popup.popupDialog.visible && !popup.trayState.activeApplet)
                            forceActiveFocus();
                    }
                    onRequestPage: name => popup.activateFlyout(name)
                }
            }
        }

        // Container for the active applet (themed or unknown)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.effectiveApplet !== null
            clip: popup.drillAnimating
            Layout.topMargin: popup.themedActive || container.mergeHeadings ? 0 : popup.popupDialog.margins.top
            Layout.minimumWidth: popup.themedActive ? 0 : Kirigami.Units.gridUnit * 12
            Layout.minimumHeight: popup.themedActive ? 0 : Kirigami.Units.gridUnit * 12

            PlasmoidPopupsContainer {
                id: container
                anchors.fill: parent
                transform: Translate { id: detailDrillTranslate; x: 0 }
                trayRoot: popup.trayRoot
                trayState: popup.trayState
                shellAccent: popup.shellAccent
                visible: popup.effectiveApplet !== null
                KeyNavigation.up: pinButton
                KeyNavigation.backtab: pinButton
                onVisibleChanged: if (visible) forceActiveFocus()
            }
        }
    }

    // Merged PlasmoidHeading footer — only for unknown applets that have one.
    PlasmaExtras.PlasmoidHeading {
        id: plasmoidFooter
        position: PlasmaComponents.ToolBar.Footer
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        visible: popup.unknownActive && container.appletHasFooter
        height: container.footerHeight
        z: -9999
    }
}
