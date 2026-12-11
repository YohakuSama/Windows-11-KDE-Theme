/*
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2022 ivan tkachenko <me@ratijas.tk>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtCore

import org.kde.kirigami as Kirigami

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.bluezqt as BluezQt
import "components" as Components
import "js/funcs.js" as Funcs
import "js/trayMetrics.js" as TrayMetrics
import "components/nativeAssetCache.js" as NativeAssets

AbstractItem {
    id: plasmoidContainer

    property Item applet: model?.applet ?? null
    property bool groupWasOpen: false
    property bool appletWasOpen: false
    text: applet?.Plasmoid.title ?? ""

    itemId: applet?.Plasmoid.pluginName ?? ""
    readonly property var tooltipSink: plasmoidContainer.trayRoot.panelAudioSink
    readonly property string groupTooltip: {
        switch (itemId) {
        case "org.kde.plasma.volume":
            if (!tooltipSink || tooltipSink.name === "auto_null")
                return i18n("No output device");
            if (tooltipSink.muted) return i18n("Volume: muted");
            return i18n("Volume: %1%", Math.round(tooltipSink.volume / 65536 * 100));
        case "org.kde.plasma.battery": {
            if (!plasmoidContainer.trayRoot.panelBatteryPercentKnown)
                return i18n("Battery level unknown");
            const pct = Math.round(plasmoidContainer.trayRoot.panelBatteryPercent);
            if (plasmoidContainer.trayRoot.panelBatteryFull)
                return i18n("Battery status: Fully charged (%1%)", pct);
            if (plasmoidContainer.trayRoot.panelBatteryCharging)
                return i18n("Battery status: %1% available (plugged in, charging)", pct);
            if (plasmoidContainer.trayRoot.panelBatteryPluggedIn)
                return i18n("Battery status: %1% available (plugged in)", pct);
            if (plasmoidContainer.trayRoot.panelPowerSaver)
                return i18n("Battery status: %1% remaining (energy saver on)", pct);
            return i18n("Battery status: %1% remaining", pct);
        }
        default: {
            // Preserve the native network name/status without stock multiline
            // instructions or applet-provided tooltip views. When disconnected
            // or in airplane mode, plasma-nm puts the generic applet title in
            // toolTipMainText and the actual state in toolTipSubText.
            const rawMain = String(applet?.toolTipMainText || "").split(/\r?\n/)[0].trim();
            const rawSub = String(applet?.toolTipSubText || "")
                .replace(/<br\s*\/?>/gi, "\n")
                .replace(/<[^>]*>/g, "")
                .split(/\r?\n/)
                .map(line => line.trim())
                .find(line => line.length > 0) || "";
            if (rawMain.length > 0 && rawMain !== text)
                return rawMain;
            if (rawSub.length > 0)
                return rawSub;
            return rawMain || text;
        }
        }
    }
    mainText: groupedQuickSettings ? "" : applet ? (applet.toolTipMainText || text) : ""
    subText: groupedQuickSettings ? groupTooltip : applet?.toolTipSubText ?? ""
    mainItem: groupedQuickSettings ? null
        : itemId === "org.kde.plasma.devicenotifier" ? compactDeviceTooltip : applet?.toolTipItem ?? null
    // Keep the native tooltip window/position and applet data. Only the
    // removable-device text layout uses the compact shell typography.
    // Item exposes writable implicit sizes, unlike Column's computed sizes.
    // Measure both labels even before the tooltip window makes them visible.
    property Item compactDeviceTooltip: Item {
        id: deviceTip
        visible: false
        readonly property bool hasTitle: deviceTipTitle.text.length > 0
        readonly property bool hasBody: deviceTipBody.text.length > 0
        readonly property int labelSpacing: 2
        implicitWidth: Math.max(1, Math.min(18 * Kirigami.Units.gridUnit,
            Math.max(deviceTipTitle.implicitWidth, deviceTipBody.implicitWidth)))
        implicitHeight: (hasTitle ? deviceTipTitle.implicitHeight : 0)
            + (hasBody ? deviceTipBody.implicitHeight : 0)
            + (hasTitle && hasBody ? labelSpacing : 0)
        width: implicitWidth
        height: implicitHeight
        Text {
            id: deviceTipTitle
            width: deviceTip.width
            visible: deviceTip.hasTitle
            text: plasmoidContainer.mainText
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }
        Text {
            id: deviceTipBody
            y: deviceTip.hasTitle ? deviceTipTitle.implicitHeight + deviceTip.labelSpacing : 0
            width: deviceTip.width
            visible: deviceTip.hasBody
            text: plasmoidContainer.subText
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            textFormat: plasmoidContainer.textFormat
            wrapMode: Text.Wrap
        }
    }
    textFormat: groupedQuickSettings ? Text.PlainText : (applet?.toolTipTextFormat ?? Text.AutoText)
    active: groupedQuickSettings ? !plasmoidContainer.trayState.quickSettingsSessionOpen && subText.length > 0
        : inVisibleLayout || (!!applet && plasmoidContainer.trayState.activeApplet !== applet
            && (mainText.length > 0 || subText.length > 0))

    // FIXME: Use an input type agnostic way to activate whatever the primary
    // action of a plasmoid is supposed to be, even if it's just expanding the
    // Plasmoid. Not all plasmoids are supposed to expand and not all plasmoids
    // do anything with onActivated.
    onActivated: pos => {
        if (groupedQuickSettings) {
            plasmoidContainer.trayRoot.quickSettingsOrigin = plasmoidContainer;
            plasmoidContainer.trayState.toggleHome(false);
            return;
        }
        if (applet && trayState.expanded && trayState.activeApplet === applet) {
            trayState.closePopup();
        } else if (applet && itemId === "org.kde.plasma.devicenotifier") {
            // Use the same route as hotplug instead of forwarding clicks
            // into a hidden native representation or toggling stale state.
            trayState.setActiveApplet(applet, index,
                inHiddenLayout && trayState.overflowOpen ? "overflow" : "panel");
        } else if (applet) {
            applet.Plasmoid.activated()
        }
    }

    onClicked: mouse => {
        if (!applet) {
            return
        }
        if (groupedQuickSettings && mouse.button === Qt.LeftButton) {
            plasmoidContainer.trayRoot.quickSettingsOrigin = plasmoidContainer;
            plasmoidContainer.trayState.toggleHome(false, groupWasOpen);
            return;
        }
        if (mouse.button === Qt.LeftButton && appletWasOpen) {
            appletWasOpen = false;
            trayState.closePopup();
            return;
        }
        if (mouse.button === Qt.LeftButton && itemId === "org.kde.plasma.devicenotifier") {
            activated(null);
            return;
        }
        //forward click event to the applet
        const appletItem = applet.compactRepresentationItem ?? applet.fullRepresentationItem
        const mouseArea = findMouseArea(appletItem)

        if (mouseArea && mouse.button !== Qt.RightButton) {
            mouseArea.clicked(mouse)
        } else if (mouse.button === Qt.LeftButton) {//fallback
            activated(null)
        }
    }
    onPressed: mouse => {
        if (!applet) return;
        if (groupedQuickSettings && mouse.button === Qt.LeftButton) {
            groupWasOpen = plasmoidContainer.trayState.quickSettingsSessionOpen;
            return;
        }
        // Remember the press state: focus changes may close the native
        // popup before release, and a second click must not reopen it.
        appletWasOpen = mouse.button === Qt.LeftButton
            && trayState.expanded && trayState.activeApplet === applet;
        if (appletWasOpen) return;
        // A device click is routed once, on release, by this delegate.
        if (mouse.button === Qt.LeftButton && itemId === "org.kde.plasma.devicenotifier")
            return;
        // Only Plasmoids can show context menu on the mouse pressed event.
        // SNI has few problems, for example legacy applications that still use XEmbed require mouse to be released.
        if (mouse.button === Qt.RightButton) {
            contextMenu(mouse);
        } else {
            const appletItem = applet.compactRepresentationItem ?? applet.fullRepresentationItem
            const mouseArea = findMouseArea(appletItem)
            if (mouseArea) {
                // The correct way here would be to invoke the "pressed"
                // signal; however, mouseArea.pressed signal is overridden
                // by its bool value, and our only option is to call the
                // handler directly.
                mouseArea.onPressed(mouse)
            }
        }
    }
    onContextMenu: mouse => {
        if (applet) {
            effectivePressed = false;
            Plasmoid.showPlasmoidMenu(applet, 0, inHiddenLayout ? applet.height : 0);
        }
    }
    onWheel: wheel => {
        if (!applet) {
            return
        }
        //forward wheel event to the applet
        const appletItem = applet.compactRepresentationItem ?? applet.fullRepresentationItem
        const mouseArea = findMouseArea(appletItem)
        if (mouseArea) {
            mouseArea.wheel(wheel)
        }
    }

    function __isSuitableMouseArea(child: Item): bool {
        const item = child.parent;
        return child instanceof MouseArea
            && child.enabled
            // check if MouseArea covers the entire item
            && (child.anchors.fill === item
                || (child.x === 0
                    && child.y === 0
                    && child.width === item.width
                    && child.height === item.height));
    }

    //some heuristics to find MouseArea
    function findMouseArea(item: Item): MouseArea {
        if (!item) {
            return null
        }

        if (item instanceof MouseArea) {
            return item as MouseArea
        }

        return item.children.find(__isSuitableMouseArea) ?? null;
    }

    //This is to make preloading effective, minimizes the scene changes
    function preloadFullRepresentationItem(fullRepresentationItem) {
        if (fullRepresentationItem && fullRepresentationItem.parent === null
                && plasmoidContainer.popupContentItem && plasmoidContainer.preloadHost) {
            fullRepresentationItem.width = plasmoidContainer.popupContentItem.width
            fullRepresentationItem.height = plasmoidContainer.popupContentItem.height
            fullRepresentationItem.parent = plasmoidContainer.preloadHost;
        }
    }

    // Direct optical status glyphs use the tray's logical canvas. Native
    // applets still own presence, state, activation, tooltips and menus.
    // Device notifier must not be shrunk by the embedded applet again.
    Loader {
        id: statusGlyphLoader
        parent: plasmoidContainer.iconContainer
        anchors.centerIn: parent
        readonly property int maxSlotExtent: Math.min(plasmoidContainer.width, plasmoidContainer.height)
        readonly property int glyphExtent: plasmoidContainer.inHiddenLayout
            ? TrayMetrics.overflowStatusGlyphExtent(parent.height, maxSlotExtent)
            : TrayMetrics.panelStatusGlyphExtent(parent.height, maxSlotExtent)
        width: plasmoidContainer.itemId === "org.kde.plasma.battery"
            ? (plasmoidContainer.inVisibleLayout ? parent.width : Math.ceil(glyphExtent * 1.25))
            : glyphExtent
        height: glyphExtent
        active: plasmoidContainer.itemId === "org.kde.plasma.networkmanagement"
            || plasmoidContainer.itemId === "org.kde.plasma.volume"
            || (plasmoidContainer.itemId === "org.kde.plasma.battery" && plasmoidContainer.trayRoot.panelHasBattery)
            || plasmoidContainer.itemId === "org.kde.plasma.clipboard"
            || plasmoidContainer.itemId === "org.kde.plasma.devicenotifier"
            || plasmoidContainer.itemId === "org.kde.plasma.brightness"
            || plasmoidContainer.itemId === "org.kde.plasma.notifications"
            || plasmoidContainer.itemId === "org.kde.plasma.cameraindicator"
            || plasmoidContainer.itemId === "org.kde.plasma.printmanager"
            || plasmoidContainer.itemId === "org.kde.kscreen"
            || plasmoidContainer.itemId === "org.kde.plasma.keyboardindicator"
            || (plasmoidContainer.itemId === "org.kde.plasma.keyboardlayout"
                && !plasmoidContainer.inVisibleLayout)
            || plasmoidContainer.itemId === "org.kde.plasma.manage-inputmethod"
            || plasmoidContainer.itemId === "org.kde.plasma.mediacontroller"
            || plasmoidContainer.itemId === "org.kde.plasma.dwellclicker"
            || plasmoidContainer.itemId === "org.kde.plasma.weather"
            || plasmoidContainer.itemId === "org.kde.plasma.diskquota"
            || plasmoidContainer.itemId === "org.kde.kdeconnect"
            || plasmoidContainer.itemId === "org.kde.plasma.vault"
            || plasmoidContainer.itemId === "org.kde.plasma.addons.katesessions"
            || plasmoidContainer.itemId === "org.kde.merkuro.contact.applet"
            || plasmoidContainer.itemId === "org.kde.plasma.bluetooth"
        sourceComponent: {
            switch (plasmoidContainer.itemId) {
            case "org.kde.plasma.networkmanagement": return networkGlyph;
            case "org.kde.plasma.volume": return volumeGlyph;
            case "org.kde.plasma.battery": return batteryGlyph;
            case "org.kde.plasma.bluetooth": return bluetoothGlyph;
            case "org.kde.plasma.devicenotifier": return removableGlyph;
            case "org.kde.plasma.clipboard": return clipboardGlyph;
            case "org.kde.plasma.brightness": return brightnessGlyph;
            case "org.kde.plasma.notifications": return notificationsGlyph;
            case "org.kde.plasma.cameraindicator": return cameraGlyph;
            case "org.kde.plasma.printmanager": return printerGlyph;
            case "org.kde.kscreen": return displayGlyph;
            case "org.kde.plasma.keyboardindicator": return keyboardGlyph;
            case "org.kde.plasma.keyboardlayout": return keyboardGlyph;
            case "org.kde.plasma.manage-inputmethod": return inputMethodGlyph;
            case "org.kde.plasma.mediacontroller": return mediaControllerGlyph;
            case "org.kde.plasma.dwellclicker": return dwellClickerGlyph;
            case "org.kde.plasma.weather": return weatherGlyph;
            case "org.kde.plasma.diskquota": return diskQuotaGlyph;
            case "org.kde.kdeconnect": return kdeConnectGlyph;
            case "org.kde.plasma.vault": return vaultGlyph;
            case "org.kde.plasma.addons.katesessions": return kateSessionsGlyph;
            case "org.kde.merkuro.contact.applet": return contactsGlyph;
            default: return null;
            }
        }
    }

    function plasmoidIconOr(fallbackName) {
        const live = String(plasmoidContainer.applet?.Plasmoid?.icon || "");
        if (live.length > 0 && live.indexOf("/") === -1)
            return live.endsWith("-symbolic") ? live : live + "-symbolic";
        return fallbackName;
    }

    function panelGlyphFile(name, baseDir = "windows-modern/native-assets/icons/") {
        // Honor the same semantic aliases used by NativeGlyph before
        // allowing an unmapped native applet state to keep its own icon.
        return NativeAssets.resolveRole(
            name,
            rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile),
            ["status", "actions", "devices", "apps", "categories"],
            baseDir);
    }

    function panelGlyph(name) {
        const plain = name.replace(/-symbolic$/, "");
        const altPlain = plain.replace(/^network-wireless-connected-/, "network-wireless-");
        const candidates = [name, plain];
        if (altPlain !== plain) {
            candidates.push(altPlain + "-symbolic", altPlain);
        }
        for (const cand of candidates) {
            const nativeFile = panelGlyphFile(cand, "windows-modern/native-assets/icons/");
            if (nativeFile.length > 0)
                return nativeFile;
        }
        for (const cand of candidates) {
            for (const themeDir of ["icons/windows-modern/", "icons/windows-modern-light/"]) {
                const themeFile = panelGlyphFile(cand, themeDir);
                if (themeFile.length > 0)
                    return themeFile;
            }
        }
        return name;
    }

    readonly property real panelDpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)
    readonly property real panelBaselineOffsetY: plasmoidContainer.inVisibleLayout
        && !plasmoidContainer.trayRoot.vertical ? (1 / panelDpr) : 0

    Component {
        id: networkGlyph
        Item {
            PlasmaNM.ConnectionIcon { id: liveConnection }
            PanelStatusGlyph {
                anchors.fill: parent
                baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
                allowOpticalScale: plasmoidContainer.inHiddenLayout
                readonly property string iconName: {
                    const icon = liveConnection.connectionIcon || "network-unavailable-symbolic";
                    return icon.endsWith("-symbolic") ? icon : icon + "-symbolic";
                }
                source: plasmoidContainer.panelGlyph(iconName)
                referenceSource: {
                    const refName = TrayMetrics.networkReferenceName(iconName);
                    if (String(source).indexOf("windows-modern/native-assets/") === -1
                            && refName === "network-wireless-symbolic") {
                        return plasmoidContainer.panelGlyph("network-wireless-100");
                    }
                    return plasmoidContainer.panelGlyph(refName);
                }
            }
        }
    }

    Component {
        id: bluetoothGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("network-bluetooth-symbolic")
        }
    }

    Component {
        id: clipboardGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("edit-paste-symbolic")
        }
    }

    Component {
        id: removableGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("device-notifier-symbolic")
        }
    }

    Component {
        id: volumeGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            readonly property var sink: plasmoidContainer.trayRoot.panelAudioSink
            readonly property bool available: !!sink && sink.name !== "auto_null"
            readonly property bool muted: available ? !!sink.muted : true
            readonly property string desiredRole: Funcs.volIconName(available ? sink.volume : 0, muted, available)
            source: plasmoidContainer.panelGlyph(desiredRole) || plasmoidContainer.panelGlyph("audio-volume-muted-symbolic")
            referenceSource: !available ? source : (plasmoidContainer.panelGlyph("audio-volume-high-symbolic") || source)
        }
    }

    Component {
        id: batteryGlyph
        Components.Battery {
            glyphSize: plasmoidContainer.inVisibleLayout
                ? plasmoidContainer.trayRoot.batteryGlyphSize : statusGlyphLoader.height
            showPercentage: plasmoidContainer.inVisibleLayout && plasmoidContainer.trayRoot.showPanelBatteryPercentage
            percentageWidth: plasmoidContainer.trayRoot.batteryPercentageWidth
            labelPixelSize: 12
        }
    }

    Component {
        id: brightnessGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("brightness-high-symbolic")
        }
    }

    Component {
        id: notificationsGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("notifications-symbolic")
        }
    }

    Component {
        id: cameraGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("camera-web-symbolic"))
        }
    }

    Component {
        id: printerGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("document-print-symbolic")
        }
    }

    Component {
        id: displayGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("preferences-desktop-display-symbolic")
        }
    }

    Component {
        id: keyboardGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("input-keyboard-symbolic"))
        }
    }

    Component {
        id: inputMethodGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("input-keyboard-virtual-symbolic"))
        }
    }

    Component {
        id: mediaControllerGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("applications-multimedia-symbolic"))
        }
    }

    Component {
        id: dwellClickerGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("input-mouse-click-left-symbolic"))
        }
    }

    Component {
        id: weatherGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("weather-clear-symbolic"))
        }
    }

    Component {
        id: diskQuotaGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("disk-quota-symbolic"))
        }
    }

    Component {
        id: kdeConnectGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("kdeconnect-symbolic"))
        }
    }

    Component {
        id: vaultGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph(plasmoidContainer.plasmoidIconOr("plasmavault-symbolic"))
        }
    }

    Component {
        id: kateSessionsGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("kate-symbolic")
        }
    }

    Component {
        id: contactsGlyph
        PanelStatusGlyph {
            baselineOffsetY: plasmoidContainer.panelBaselineOffsetY
            allowOpticalScale: plasmoidContainer.inHiddenLayout
            source: plasmoidContainer.panelGlyph("im-user-symbolic")
        }
    }

    Item {
        id: nativeAppletHost
        visible: statusGlyphLoader.status !== Loader.Ready
        parent: plasmoidContainer.iconContainer
        anchors.centerIn: parent
        readonly property bool isTextLayoutItem: plasmoidContainer.inVisibleLayout
            && plasmoidContainer.itemId === "org.kde.plasma.keyboardlayout"
        width: plasmoidContainer.groupedQuickSettings
            ? plasmoidContainer.coreNativeRenderSize
            : (isTextLayoutItem ? parent.width : statusGlyphLoader.glyphExtent)
        height: plasmoidContainer.groupedQuickSettings
            ? width
            : (isTextLayoutItem ? parent.height : statusGlyphLoader.glyphExtent)
        scale: plasmoidContainer.groupedQuickSettings && width > 0
            ? Math.min(parent.width, parent.height) / width : 1
        transformOrigin: Item.Center
    }

    onAppletChanged: {
        if (applet) {
            applet.parent = nativeAppletHost
            applet.anchors.fill = applet.parent
            applet.visible = true

            preloadFullRepresentationItem(applet.fullRepresentationItem)
        }
        Qt.callLater(fitLanguageLabel)
    }

    Connections {
        enabled: plasmoidContainer.applet !== null
        target: plasmoidContainer.findMouseArea(
            plasmoidContainer.applet?.compactRepresentationItem ??
            plasmoidContainer.applet?.fullRepresentationItem ??
            plasmoidContainer.applet
        )

        function onContainsPressChanged() {
            plasmoidContainer.effectivePressed = (target as MouseArea).containsPress;
        }

        // TODO For touch/stylus only, since the feature is not desired for mouse users
        function onPressAndHold(mouse) {
            if (mouse.button === Qt.LeftButton) {
                plasmoidContainer.contextMenu(mouse)
            }
        }
    }

    Connections {
        target: plasmoidContainer.applet?.Plasmoid ?? null

        //activation using global keyboard shortcut
        function onActivated() {
            plasmoidContainer.effectivePressed = true;
            Qt.callLater(() => {
                plasmoidContainer.effectivePressed = false;
            });
        }
    }

    Connections {
        target: plasmoidContainer.applet

        function onFullRepresentationItemChanged(fullRepresentationItem) {
            plasmoidContainer.preloadFullRepresentationItem(fullRepresentationItem)
        }

        function onExpandedChanged(expanded) {
            if (expanded) {
                plasmoidContainer.effectivePressed = false;
            }
        }
    }

    // Windows draws the input language ("ENG") at the clock's text size. The
    // stock keyboard-layout widget fits its label to the whole icon cell,
    // which on a tall panel makes it larger than the clock. Give that label
    // the normal UI font size instead. If a future Plasma changes the
    // widget's label, nothing is found and the stock size stays.
    function findFitLabel(item: Item): Item {
        if (!item) {
            return null;
        }
        if (item.fontSizeMode === Text.Fit && item.text !== undefined) {
            return item;
        }
        for (let i = 0; i < item.children.length; ++i) {
            const found = findFitLabel(item.children[i]);
            if (found) {
                return found;
            }
        }
        return null;
    }
    function fitLanguageLabel(): void {
        if (itemId !== "org.kde.plasma.keyboardlayout") {
            return;
        }
        // The widget shows its full representation in the panel directly.
        const label = findFitLabel(applet?.compactRepresentationItem ?? applet?.fullRepresentationItem ?? null);
        if (label) {
            label.fontSizeMode = Text.FixedSize;
            label.font.pointSize = Qt.binding(() => Kirigami.Theme.defaultFont.pointSize);
        }
    }
    Component.onCompleted: Qt.callLater(fitLanguageLabel)
    Connections {
        target: plasmoidContainer.applet
        function onCompactRepresentationItemChanged() {
            Qt.callLater(plasmoidContainer.fitLanguageLabel);
        }
        function onFullRepresentationItemChanged() {
            Qt.callLater(plasmoidContainer.fitLanguageLabel);
        }
    }

    PlasmaComponents3.BusyIndicator {
        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            leftMargin: plasmoidContainer.inHiddenLayout ? Math.round(Kirigami.Units.smallSpacing / 2) : 0
            right: plasmoidContainer.inHiddenLayout ? undefined : parent.right
        }
        z: 999
        running: plasmoidContainer.applet?.Plasmoid.busy ?? false
    }

    Binding {
        property: "hideOnWindowDeactivate"
        value: !Plasmoid.configuration.pin
        target: plasmoidContainer.applet
        when: plasmoidContainer.applet !== null
        restoreMode: Binding.RestoreBinding
    }
    Binding {
        property: "activeFocusOnTab"
        value: false
        target: plasmoidContainer.applet?.compactRepresentationItem ?? null
        when: plasmoidContainer?.applet && plasmoidContainer.inHiddenLayout
        restoreMode: Binding.RestoreBinding
    }
    Binding {
        property: "activeFocusOnTab"
        value: false
        target: plasmoidContainer.applet?.fullRepresentationItem ?? null
        when: plasmoidContainer?.applet && plasmoidContainer.inHiddenLayout && !plasmoidContainer.applet.compactRepresentationItem
        restoreMode: Binding.RestoreBinding
    }
}
