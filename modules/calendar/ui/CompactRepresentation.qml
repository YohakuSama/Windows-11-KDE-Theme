/*
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtCore

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.private.digitalclock as DigitalClockPrivate
import org.kde.kirigami as Kirigami

import "code/dateformat.js" as DateFormat
import "code/popupGeometry.js" as PopupGeometry
import "code/notificationPresentation.js" as NotificationPresentation
import "code/colorType.js" as ColorType
import "code/controlMetrics.js" as ControlMetrics
import "nativeAssetCache.js" as NativeAssets

MouseArea {
    id: main
    objectName: "windowsmodern-digitalclock-compactrepresentation"

    activeFocusOnTab: true
    hoverEnabled: true

    Layout.fillWidth: false
    Layout.fillHeight: true

    required property var plasmoidItem

    readonly property var panelWindow: main.Window.window
    readonly property real panelHeight: main.height > 0
        ? main.height
        : (panelWindow && panelWindow.height > 0 ? panelWindow.height : 48)
    readonly property rect panelGeometry: panelWindow
        ? Qt.rect(panelWindow.x, panelWindow.y, panelWindow.width, panelWindow.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect effectiveScreenGeometry: PopupGeometry.resolveScreenGeometry(
        panelWindow, plasmoidItem.panelContainment, Plasmoid.screenGeometry)
    property rect previousPanelGeometry: Qt.rect(0, 0, 0, 0)
    onPanelGeometryChanged: {
        const previous = previousPanelGeometry;
        previousPanelGeometry = panelGeometry;
        if (!clockDialog || !clockDialog.visible) return;
        if (previous.width <= 0 || previous.height <= 0) {
            clockPopupAnchor.sync();
            clockDialog.applyNotificationSlide();
            return;
        }
        const horizontal = Plasmoid.location === PlasmaCore.Types.BottomEdge
            || Plasmoid.location === PlasmaCore.Types.TopEdge;
        // A fit-content panel can change length when the bell becomes visible.
        // Keep the open calendar and its selected month on that same edge.
        if (previous.width > 0 && previous.height > 0
                && (horizontal
                    ? previous.y === panelGeometry.y && previous.height === panelGeometry.height
                    : previous.x === panelGeometry.x && previous.width === panelGeometry.width)) {
            clockPopupAnchor.sync();
            clockDialog.applyNotificationSlide();
        } else {
            clockDialog.visible = false;
        }
    }
    onEffectiveScreenGeometryChanged: if (clockDialog && clockDialog.visible) clockDialog.visible = false
    onWidthChanged: if (clockDialog && clockDialog.visible) clockPopupAnchor.sync()
    // The hidden notification glyph must not reserve layout width.
    readonly property bool showBell: NotificationPresentation.showBell(
        Plasmoid.configuration.showNotificationButton,
        Plasmoid.formFactor !== PlasmaCore.Types.Vertical,
        plasmoidItem.notificationsAvailable, plasmoidItem.totalNotifications,
        plasmoidItem.notificationsInhibited)
    function locateAsset(rel) {
        return StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile);
    }
    readonly property string filledDndAsset: NativeAssets.locateCached(
        "windows-modern/native-assets/icons/status/wm-notification-snooze-filled-symbolic.svg", locateAsset)
    readonly property string panelNotificationIcon: NotificationPresentation.panelBellIcon(
        plasmoidItem.totalNotifications,
        plasmoidItem.notificationsInhibited,
        filledDndAsset.length > 0)

    ToastManager {
        id: liveToastPresenter
        clockApplet: main.plasmoidItem
        anchorItem: main
        panelGeometry: main.panelGeometry
    }
    readonly property var popupCoordinator: plasmoidItem.popupCoordinator ?? null
    // Close on reconfiguration; reopening uses the current focus group or
    // native deactivation. The pin preference still governs focus loss.
    onPopupCoordinatorChanged: if (clockDialog && clockDialog.visible) clockDialog.visible = false
    Connections {
        target: main.plasmoidItem
        ignoreUnknownSignals: true
        function onSplitBlurProviderChanged() {
            if (clockDialog.visible)
                clockDialog.applyNotificationSlide();
        }
    }
    property bool wasExpanded: false
    property bool flyoutPrewarmed: false
    property bool flyoutWantOpen: false
    property bool flyoutSyncLoad: false
    readonly property ExpandedRepresentation clockPopupContent: clockPopupLoader.item as ExpandedRepresentation

    Timer {
        id: clockFlyoutPrewarmTimer
        interval: 2000
        running: !main.flyoutPrewarmed
        repeat: false
        onTriggered: main.flyoutPrewarmed = true
    }

    function toggleFlyout(previous = plasmoidItem.flyoutOpen) {
        clockDialog.toggle(previous);
    }

    // The dialog is constructed alongside its real panel item, just like
    // Start. A null/reparented representation must never map a popup at (0,0).
    Item {
        id: clockPopupAnchor
        // Use the outside edge of the clock as the horizontal anchor. Its
        // width changes when the notification bell appears/disappears.
        readonly property bool horizontal: Plasmoid.location === PlasmaCore.Types.BottomEdge
            || Plasmoid.location === PlasmaCore.Types.TopEdge
        property real normalX: 0
        property real normalY: 0
        width: horizontal ? 1 : main.width
        height: main.height
        x: horizontal ? (Qt.application.layoutDirection === Qt.RightToLeft ? 0 : Math.max(0, main.width - width)) : normalX
        y: normalY
        function sync() {
            const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
            : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
            : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
            : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
            const pos = main.mapToGlobal(0, 0);
            const offset = PopupGeometry.normalOffset(edge, main.panelGeometry,
                {x: pos.x, y: pos.y, width: main.width, height: main.height});
            normalX = offset.x;
            normalY = offset.y;
        }
    }

    // Verify mapped geometry, not merely a successfully loaded QML tree.
    Timer {
        id: clockGeometryProbe
        interval: 200
        property int retryCount: 0
        onTriggered: {
            if (!clockDialog.visible) return;
            const a = main.mapToGlobal(0, 0);
            const panel = main.panelGeometry;
            const screen = main.effectiveScreenGeometry;
            if (screen.width <= 0 || screen.height <= 0) return;
            const x = clockDialog.x, y = clockDialog.y;
            const w = clockDialog.width, h = clockDialog.height;
            const location = Plasmoid.location;
            let gap = 0;
            let axisOverlap = false;
            if (location === PlasmaCore.Types.BottomEdge || location === PlasmaCore.Types.TopEdge) {
                gap = location === PlasmaCore.Types.BottomEdge ? panel.y - (y + h) : y - (panel.y + panel.height);
                axisOverlap = x <= a.x + main.width && x + w >= a.x;
            } else if (location === PlasmaCore.Types.LeftEdge || location === PlasmaCore.Types.RightEdge) {
                gap = location === PlasmaCore.Types.LeftEdge ? x - (panel.x + panel.width) : panel.x - (x + w);
                axisOverlap = y <= a.y + main.height && y + h >= a.y;
            }
            const inBounds = x >= screen.x - 2 && y >= screen.y - 2
                && x + w <= screen.x + screen.width + 2 && y + h <= screen.y + screen.height + 2;
            const ok = inBounds && axisOverlap && Math.abs(gap - PopupGeometry.popupGap()) <= 3;
            if (ok) {
                retryCount = 0;
            } else if (inBounds && axisOverlap && Math.abs(gap - PopupGeometry.popupGap()) > 3 && retryCount < 2) {
                retryCount += 1;
                clockPopupAnchor.sync();
                clockDialog.visualParent = null;
                clockDialog.visualParent = clockPopupAnchor;
                restart();
                return;
            }
            console.info("WM_POPUP clock", ok ? "OK" : "POSITION_MISMATCH",
                x, y, w, h, "anchor", a.x, a.y, main.width, main.height, "gap", gap);
        }
    }

    PlasmaCore.Dialog {
        id: clockDialog
        objectName: "wmClockSplitPopup"
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.Dialog
        visualParent: clockPopupAnchor
        location: Plasmoid.location
        floating: 0
        backgroundHints: PlasmaCore.Dialog.NoBackground
        visible: false
        hideOnWindowDeactivate: !main.popupCoordinator && !Plasmoid.configuration.pin
        property bool wmKeepOnDeactivate: Plasmoid.configuration.pin
        property real lastMappedHeight: 0
        function closeCoordinatedPopup() {
            applyNotificationSlide();
            visible = false;
        }
        function dismissFromUser() {
            applyNotificationSlide();
            visible = false;
            if (main.popupCoordinator)
                main.popupCoordinator.restoreShellPopupFocus();
        }
        function dismissForExternalWindow() {
            applyNotificationSlide();
            visible = false;
            if (main.popupCoordinator && typeof main.popupCoordinator.dismissAllPopups === "function")
                main.popupCoordinator.dismissAllPopups();
        }
        function applyNotificationSlide() {
            const provider = main.plasmoidItem.splitBlurProvider;
            if (!provider || typeof provider.setNotificationPopupSlide !== "function")
                return;
            const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
            const mirrored = Qt.application.layoutDirection === Qt.RightToLeft;
            const offset = PopupGeometry.notificationSlideOffset(
                edge, main.effectiveScreenGeometry, main.panelGeometry, mirrored);
            provider.setNotificationPopupSlide(main.clockPopupContent || clockPopupHost, offset, mirrored);
        }
        onVisibleChanged: {
            if (visible) {
                main.flyoutPrewarmed = true;
                lastMappedHeight = height;
                applyNotificationSlide();
                if (main.clockPopupContent) main.clockPopupContent.scheduleSplitBlur(true);
                clockGeometryProbe.restart();
            } else {
                main.flyoutWantOpen = false;
                lastMappedHeight = 0;
                clockGeometryProbe.stop();
                clockGeometryProbe.retryCount = 0;
                if (main.clockPopupContent && !main.plasmoidItem.allowSplitAcrylic)
                    main.clockPopupContent.scheduleSplitBlur(false);
            }
        }
        onWidthChanged: if (visible) {
            if (main.clockPopupContent) main.clockPopupContent.scheduleSplitBlurGeometry();
            clockGeometryProbe.restart();
        }
        onHeightChanged: if (visible) {
            const prevH = lastMappedHeight;
            lastMappedHeight = height;
            clockPopupAnchor.sync();
            if (prevH > 0 && height < prevH - 1) {
                clockDialog.visualParent = null;
                clockDialog.visualParent = clockPopupAnchor;
            }
            if (main.clockPopupContent) main.clockPopupContent.scheduleSplitBlurGeometry();
            clockGeometryProbe.restart();
        }
        onXChanged: if (visible) clockGeometryProbe.restart()
        onYChanged: if (visible) clockGeometryProbe.restart()

        function toggle(previous) {
            if (previous) { dismissFromUser(); return; }
            if (!clockPopupAnchor.Window.window || !clockPopupAnchor.visible
                || clockPopupAnchor.width <= 0 || clockPopupAnchor.height <= 0) {
                console.warn("WM_POPUP clock: panel anchor not mapped");
                return;
            }
            main.flyoutSyncLoad = true;
            main.flyoutWantOpen = true;
            main.flyoutPrewarmed = true;
            clockPopupAnchor.sync();
            if (main.popupCoordinator)
                main.popupCoordinator.prepareShellPopup("clock", clockDialog);
            applyNotificationSlide();
            if (main.clockPopupContent)
                main.clockPopupContent.applySplitBlur(true);
            visible = true;
            requestActivate();
        }

        mainItem: FocusScope {
            id: clockPopupHost
            implicitWidth: main.clockPopupContent ? main.clockPopupContent.implicitWidth : 336
            implicitHeight: main.clockPopupContent ? main.clockPopupContent.implicitHeight : 480
            width: implicitWidth
            height: implicitHeight
            Layout.minimumWidth: implicitWidth
            Layout.preferredWidth: implicitWidth
            Layout.maximumWidth: implicitWidth
            Layout.minimumHeight: implicitHeight
            Layout.preferredHeight: implicitHeight
            Layout.maximumHeight: implicitHeight
            focus: true
            Keys.onEscapePressed: clockDialog.dismissFromUser()

            Loader {
                id: clockPopupLoader
                anchors.fill: parent
                active: main.flyoutPrewarmed || main.flyoutWantOpen || clockDialog.visible
                    || Boolean(main.plasmoidItem.expanded) || main.plasmoidItem.flyoutOpen
                asynchronous: !(main.flyoutSyncLoad || main.flyoutWantOpen || clockDialog.visible
                    || Boolean(main.plasmoidItem.expanded) || main.plasmoidItem.flyoutOpen)
                onLoaded: {
                    if (clockDialog.visible || main.flyoutWantOpen) {
                        clockDialog.applyNotificationSlide();
                        if (main.clockPopupContent)
                            main.clockPopupContent.applySplitBlur(true);
                    }
                }
                sourceComponent: ExpandedRepresentation {
                    clockApplet: main.plasmoidItem
                    splitBlurProvider: main.plasmoidItem.splitBlurProvider
                    allowSplitAcrylic: main.plasmoidItem.allowSplitAcrylic
                    popupGeometryPending: clockGeometryProbe.running
                    popupWindowY: clockDialog.y
                    popupWindowHeight: clockDialog.height
                    focus: true
                }
            }
        }
    }

    Component.onCompleted: {
        previousPanelGeometry = panelGeometry;
        plasmoidItem.panelPopup = clockDialog;
    }
    Component.onDestruction: {
        if (plasmoidItem && plasmoidItem.panelPopup === clockDialog)
            plasmoidItem.panelPopup = null;
    }

    // The panel sizes applets from their Layout hints; without them the
    // clock got a square cell and a full-year date overflowed it.
    readonly property int leadingInset: 5
    readonly property int trailingInset: showBell ? 2 : Kirigami.Units.smallSpacing
    readonly property int bellCellWidth: 24
    // SegoeIcons bell/snooze glyphs fill 0.875-0.938em of their 2048 viewBox;
    // panelProminentGlyphExtent (18 DIP -> 23x25px ink at 150%) preserves Windows 11
    // 26H2's intentional visual hierarchy where the bell and IME indicators read
    // slightly larger than Wi-Fi/Volume/Battery status pictograms.
    readonly property int bellIconSize: ControlMetrics.panelProminentGlyphExtent(16, panelHeight)
    implicitWidth: panelContent.implicitWidth + leadingInset + trailingInset
    implicitHeight: panelWindow && panelWindow.height > 0 ? Math.min(panelWindow.height, 48) : 40
    Layout.minimumWidth: implicitWidth
    Layout.preferredWidth: implicitWidth

    // Font configured by the user or theme defaults.
    readonly property font baseFont: {
        if (Plasmoid.configuration.autoFontAndSize || Plasmoid.configuration.fontFamily.length === 0) {
            return Kirigami.Theme.defaultFont;
        } else {
            return Qt.font({
                family: Plasmoid.configuration.fontFamily,
                pointSize: Plasmoid.configuration.fontSize,
                weight: Plasmoid.configuration.fontWeight,
                styleName: Plasmoid.configuration.fontStyleName,
                italic: Plasmoid.configuration.italicText
            });
        }
    }

    readonly property string timezoneString: {
        const showTimezone = Plasmoid.configuration.showLocalTimezone
            || (Plasmoid.configuration.lastSelectedTimezone !== "Local"
                && !clock.isSystemTimeZone);

        if (!showTimezone) {
            return "";
        }

        switch (Plasmoid.configuration.displayTimezoneFormat) {
        case 0: // Code
            return clock.timeZoneCode;
        case 1: // City
            return DigitalClockPrivate.TimeZonesI18n.i18nCity(clock.timeZone);
        case 2: // Offset from UTC time
            return clock.timeZoneOffset;
        }
        return "";
    }

    readonly property bool showDate: Plasmoid.configuration.showDate
    readonly property bool showTimezone: timezoneString.length > 0

    readonly property int lineCount: 1 + (showDate ? 1 : 0) + (showTimezone ? 1 : 0)

    // Like the Windows taskbar clock, every line uses the normal UI font
    // size (the time is not bigger than the date). The text only shrinks
    // when the panel is too thin to stack the lines at that size.
    readonly property int linePixelSize: {
        // QML uses logical pixels; physical screen DPI would apply fractional
        // scaling twice. Measure the actual configured Qt font instead.
        const wanted = Plasmoid.configuration.autoFontAndSize
            ? 12 : (baseFont.pixelSize > 0
                ? baseFont.pixelSize : Math.round(baseMetrics.height / lineHeightFactor));
        const minMargin = 2;
        const fits = Math.floor((panelHeight - 2 * minMargin) / lineCount / lineHeightFactor);
        return Math.max(6, Math.min(wanted, fits));
    }
    // Line height / pixel size of the font, measured once at a large size.
    readonly property real lineHeightFactor: Math.max(1.1, probeMetrics.height / 100)

    FontMetrics {
        id: probeMetrics
        font {
            family: main.baseFont.family
            pixelSize: 100
        }
    }

    FontMetrics {
        id: baseMetrics
        font: main.baseFont
    }

    function dateFormatter(d: date): string {
        const format = Plasmoid.configuration.dateFormat;
        if (format === "custom") {
            return Qt.locale().toString(d, Plasmoid.configuration.customDateFormat);
        } else if (format === "isoDate") {
            return Qt.formatDate(d, Qt.ISODate);
        } else if (format === "longDate") {
            return Qt.formatDate(d, Qt.locale(), Locale.LongFormat);
        } else if (format === "regionalDate") {
            return Qt.locale().toString(d, DateFormat.shortDateFullYear(Qt.locale().dateFormat(Locale.ShortFormat)));
        } else {
            return Qt.formatDate(d, DateFormat.windowsShortDate());
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: timeLabel.text + (dateLabel.visible ? ", " + dateLabel.text : "")
    Accessible.description: i18n("Open notification center and calendar")
    Accessible.onPressAction: toggleFlyout()
    Keys.onReturnPressed: toggleFlyout()
    Keys.onEnterPressed: toggleFlyout()
    Keys.onSpacePressed: toggleFlyout()

    acceptedButtons: Qt.LeftButton
    onPressed: wasExpanded = plasmoidItem.flyoutOpen
    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton)
            toggleFlyout(wasExpanded);
    }

    PlasmaClock.Clock {
        id: clock
        timeZone: Plasmoid.configuration.lastSelectedTimezone
        trackSeconds: Plasmoid.configuration.showSeconds === 2 // Always
    }

    Rectangle {
        readonly property bool darkPanel: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
            === Kirigami.ColorUtils.Light
        // Win+N is a flyout, not a latched selection on the clock tile; on Wayland
        // opening the popup can leave containsMouse latched on the panel item.
        readonly property bool clockHovered: !main.plasmoidItem.flyoutOpen
            && (main.containsMouse || notificationButton.hovered || main.activeFocus)
        readonly property bool clockPressed: main.containsPress || notificationButton.pressed
        anchors.fill: parent
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        anchors.topMargin: Math.max(2, Math.round((parent.height - Math.min(parent.height, 40)) / 2))
        anchors.bottomMargin: anchors.topMargin
        radius: ControlMetrics.controlCornerRadius
        visible: clockHovered || clockPressed
        color: ControlMetrics.taskbarTileFill(darkPanel, false, clockHovered, clockPressed, false)
        border.width: visible ? 1 : 0
        border.color: ControlMetrics.taskbarTileStroke(darkPanel, false, clockHovered, clockPressed, false)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    RowLayout {
        id: panelContent
        anchors.fill: parent
        anchors.leftMargin: main.leadingInset
        anchors.rightMargin: main.trailingInset
        spacing: 4

        ColumnLayout {
            id: contentLayout
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            PlasmaComponents.Label {
                id: timeLabel

                Layout.fillWidth: true

                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText

                text: DateFormat.formatClockTime(main.plasmoidItem.clockTimeLocale, clock.dateTime,
                    Plasmoid.configuration.showSeconds === 2 ? main.plasmoidItem.timeFormatWithSeconds : main.plasmoidItem.timeFormat)

                font {
                    family: main.baseFont.family
                    weight: main.baseFont.weight
                    italic: main.baseFont.italic
                    styleName: main.baseFont.styleName
                    pixelSize: main.linePixelSize
                    features: { "tnum": 1 }
                }
            }

            PlasmaComponents.Label {
                id: dateLabel

                visible: main.showDate
                Layout.fillWidth: true

                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText

                text: main.dateFormatter(clock.dateTime)

                font {
                    family: main.baseFont.family
                    weight: main.baseFont.weight
                    italic: main.baseFont.italic
                    styleName: main.baseFont.styleName
                    pixelSize: main.linePixelSize
                    features: { "tnum": 1 }
                }
            }

            PlasmaComponents.Label {
                id: timeZoneLabel

                visible: main.showTimezone
                Layout.fillWidth: true

                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText

                text: main.timezoneString

                font {
                    family: main.baseFont.family
                    weight: main.baseFont.weight
                    italic: main.baseFont.italic
                    styleName: main.baseFont.styleName
                    pixelSize: main.linePixelSize
                    features: { "tnum": 1 }
                }
            }
        }

        PlasmaComponents.ToolButton {
            id: notificationButton
            objectName: "wmTaskbarNotificationButton"
            visible: main.showBell
            enabled: main.showBell
            Accessible.ignored: !main.showBell
            Layout.alignment: Qt.AlignVCenter
            // Allocate this cell only when the glyph is visible.
            Layout.minimumWidth: main.bellCellWidth
            Layout.preferredWidth: main.bellCellWidth
            Layout.maximumWidth: main.bellCellWidth
            Layout.minimumHeight: Math.min(main.panelHeight, 24)
            Layout.preferredHeight: Math.min(main.panelHeight, 32)
            Layout.maximumHeight: Layout.preferredHeight
            text: i18n("Notification center")
            display: PlasmaComponents.AbstractButton.IconOnly
            icon.name: main.panelNotificationIcon
            // A compact notification glyph, with an independent click target.
            icon.width: main.bellIconSize
            icon.height: main.bellIconSize
            padding: 0
            background: Item {}
            contentItem: Item {
                Kirigami.Icon {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 0 : 0.5
                    width: Math.min(main.bellIconSize, parent.width, parent.height)
                    height: width
                    roundToIconSize: false
                    isMask: true
                    color: Kirigami.Theme.textColor
                    opacity: notificationButton.pressed
                        ? ControlMetrics.taskbarIconPressedOpacity(
                            Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Light)
                        : 1.0
                    fallback: ""
                    visible: String(source).length > 0
                    source: {
                        const name = main.panelNotificationIcon;
                        return NativeAssets.resolveDirectRole(name, main.locateAsset, ["status"])
                            || NativeAssets.resolveDirectRole(name, main.locateAsset, ["status"], "icons/windows-modern/")
                            || NativeAssets.resolveDirectRole(name, main.locateAsset, ["status"], "icons/windows-modern-light/")
                            || name;
                    }
                }
            }
            Accessible.name: text
            Accessible.description: main.plasmoidItem.notificationStatusText
            property bool wasExpanded: false
            onPressed: wasExpanded = main.plasmoidItem.flyoutOpen
            onClicked: main.toggleFlyout(wasExpanded)
            PlasmaCore.ToolTipArea {
                anchors.fill: parent
                active: !main.plasmoidItem.flyoutOpen
                mainText: main.plasmoidItem.notificationStatusText
                textFormat: Text.PlainText
            }
        }
    }
}
