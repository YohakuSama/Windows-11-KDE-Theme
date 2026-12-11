import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../js/colorType.js" as ColorType
import "../js/quickSettingsOrder.js" as Order
import "../js/trayMetrics.js" as TrayMetrics
import "../components" as Components

ColumnLayout {
    id: tile

    property string iconSource
    property string label
    property string accessibleLabel: label
    property string tooltipText: ""
    property bool active: false
    property bool checkable: true
    property bool included: true
    property bool split: false
    property bool toggleAvailable: true
    property string orderKey: ""
    property Item orderView: null
    property real buttonHeight: -1
    readonly property real uiScale: TrayMetrics.quickTileScale(buttonHeight)
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property bool acrylic: !!(orderView && orderView.acrylic)
    readonly property bool mirroredLayout: LayoutMirroring.enabled
    property bool suppressColorAnim: false
    onAcrylicChanged: {
        suppressColorAnim = true;
        Qt.callLater(() => { suppressColorAnim = false; });
    }
    readonly property int captionHeight: TrayMetrics.quickTileCaptionHeight(uiScale, captionMetrics.lineSpacing)
    FontMetrics { id: captionMetrics; font: caption.font }
    readonly property int orderIndex: orderView ? orderView.visibleKeys.indexOf(orderKey) : -1
    readonly property bool reordering: orderView !== null && orderView.dragKey === orderKey

    // A stable three-column grid, with vacant cells in a partial final row.
    x: orderView && orderIndex >= 0
        ? Order.columnX(orderIndex, orderView.cellWidth, orderView.columnGap, LayoutMirroring.enabled) : 0
    y: orderView && orderIndex >= 0 ? Math.floor(orderIndex / 3) * orderView.rowStride : 0
    width: orderView ? orderView.cellWidth : implicitWidth
    height: orderView ? orderView.rowHeight : implicitHeight
    visible: included
    z: reordering ? 10 : 0
    opacity: reordering ? 0.85 : 1
    transform: Translate {
        x: tile.reordering ? tile.orderView.dragOffsetX : 0
        y: tile.reordering ? tile.orderView.dragOffsetY : 0
    }
    TileReorderHandler { hostTile: tile }

    function focusForKeyboard() {
        if (!split || toggleAvailable)
            forceActiveFocus(Qt.TabFocusReason);
        else
            arrowMA.forceActiveFocus(Qt.TabFocusReason);
    }

    onActiveFocusChanged: {
        if (activeFocus && orderView)
            orderView.ensureVisible(orderKey);
    }
    Keys.onPressed: event => {
        if (orderView && orderView.handleTileKey(orderKey, event.key, event.modifiers))
            event.accepted = true;
    }

    signal clicked
    signal arrowClicked
    signal rightClicked
    signal middleClicked

    activeFocusOnTab: !split || toggleAvailable

    Accessible.role: (split || checkable) ? Accessible.CheckBox : Accessible.Button
    Accessible.checkable: split || checkable
    Accessible.name: tile.accessibleLabel
    Accessible.checked: tile.active
    Accessible.onPressAction: if (!tile.split || tile.toggleAvailable) tile.clicked()
    Keys.onReturnPressed: event => { if ((!tile.split || tile.toggleAvailable) && !event.isAutoRepeat) tile.clicked(); }
    Keys.onEnterPressed: event => { if ((!tile.split || tile.toggleAvailable) && !event.isAutoRepeat) tile.clicked(); }
    Keys.onSpacePressed: event => { if ((!tile.split || tile.toggleAvailable) && !event.isAutoRepeat) tile.clicked(); }
    Keys.onMenuPressed: event => { if (!event.isAutoRepeat) tile.rightClicked(); }

    property color shellAccent: orderView && orderView.shellAccent !== undefined
        ? orderView.shellAccent : ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)
    readonly property color accent: ColorType.accentForSurface(shellAccent, ColorType.quickTileSurface(dark))
    readonly property color fg: active
        ? ColorType.contrastingForeground(split ? accent : bg.color) : Kirigami.Theme.textColor

    spacing: TrayMetrics.quickTileSpacing(uiScale)
    Layout.fillWidth: true

    Rectangle {
        id: bg
        Layout.fillWidth: true
        objectName: "wmQuickTileSurface"
        Layout.preferredHeight: tile.buttonHeight > 0 ? tile.buttonHeight : width / 2
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight
        radius: TrayMetrics.quickTileRadius(tile.uiScale)
        border.width: 1
        border.color: tile.activeFocus ? tile.fg : ColorType.quickTileStroke(tile.dark, tile.active)
        color: tile.split
            ? (tile.acrylic ? "transparent" : ColorType.quickTileFill(tile.dark, tile.active, false, false, tile.accent, false))
            : ColorType.quickTileFill(tile.dark, tile.active, toggleMA.containsMouse, toggleMA.containsPress, tile.accent, tile.acrylic)

        Behavior on color {
            enabled: !tile.suppressColorAnim
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        // Split-tile independent Fluent state brushes (hidden on non-split tiles).
        Rectangle {
            id: toggleBrush
            objectName: "wmQuickTileToggleBrush"
            visible: tile.split
            x: toggleMA.x + (tile.mirroredLayout ? 0 : 1); y: 1
            width: Math.max(0, toggleMA.width - 1)
            height: Math.max(0, bg.height - 2)
            radius: Math.max(0, bg.radius - 1)
            topLeftRadius: tile.mirroredLayout ? 0 : radius
            bottomLeftRadius: topLeftRadius
            topRightRadius: tile.mirroredLayout ? radius : 0
            bottomRightRadius: topRightRadius
            color: tile.split ? ColorType.quickTileFill(tile.dark, tile.active,
                toggleMA.containsMouse, toggleMA.containsPress, tile.accent, tile.acrylic) : "transparent"
            Behavior on color {
                enabled: !tile.suppressColorAnim
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }
        Rectangle {
            id: detailsBrush
            objectName: "wmQuickTileDetailsBrush"
            visible: tile.split
            x: arrowMA.x + (tile.mirroredLayout ? 1 : 0); y: 1
            width: Math.max(0, arrowMA.width - 1)
            height: Math.max(0, bg.height - 2)
            radius: Math.max(0, bg.radius - 1)
            topLeftRadius: tile.mirroredLayout ? radius : 0
            bottomLeftRadius: topLeftRadius
            topRightRadius: tile.mirroredLayout ? 0 : radius
            bottomRightRadius: topRightRadius
            border.width: arrowMA.activeFocus ? 1 : 0
            border.color: tile.fg
            color: tile.split ? ColorType.quickTileFill(tile.dark, tile.active,
                arrowMA.containsMouse, arrowMA.containsPress, tile.accent, tile.acrylic) : "transparent"
            Behavior on color {
                enabled: !tile.suppressColorAnim
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }

        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            mainText: tile.tooltipText
            subText: ""
            textFormat: Text.PlainText
        }

        MouseArea {
            id: toggleMA
            enabled: !tile.split || tile.toggleAvailable
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: tile.split ? Math.max(0, parent.width - arrowMA.width) : parent.width
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: function (mouse) {
                if (mouse.button === Qt.RightButton)
                    tile.rightClicked();
                else if (mouse.button === Qt.MiddleButton)
                    tile.middleClicked();
                else
                    tile.clicked();
            }
        }

        MouseArea {
            id: arrowMA
            visible: tile.split
            enabled: tile.split
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: tile.split ? TrayMetrics.splitSecondaryWidth(parent.width, tile.uiScale) : 0
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            activeFocusOnTab: tile.split
            onActiveFocusChanged: if (activeFocus && tile.orderView) tile.orderView.ensureVisible(tile.orderKey)
            Accessible.role: Accessible.Button
            Accessible.name: i18n("%1 details", tile.accessibleLabel)
            Accessible.onPressAction: tile.arrowClicked()
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) tile.arrowClicked(); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) tile.arrowClicked(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) tile.arrowClicked(); }
            onClicked: tile.arrowClicked()
        }

        Components.NativeGlyph {
            x: tile.split ? toggleMA.x + (toggleMA.width - width) / 2 : (parent.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            objectName: "wmQuickTileGlyph"
            width: TrayMetrics.quickTileGlyphSize(tile.uiScale)
            height: width
            roleName: tile.iconSource
            roundToIconSize: false
            opacity: tile.split && !tile.toggleAvailable ? 0.55 : 1
            foreground: tile.split && tile.active ? ColorType.contrastingForeground(toggleBrush.color) : tile.fg
            isMask: true
        }

        Rectangle {
            visible: tile.split
            anchors.verticalCenter: parent.verticalCenter
            objectName: "wmQuickTileDivider"
            x: Math.round(tile.mirroredLayout ? toggleMA.x : arrowMA.x)
            width: 1
            height: parent.height - 4
            color: Qt.rgba(tile.fg.r, tile.fg.g, tile.fg.b,
                toggleMA.containsMouse || arrowMA.containsMouse || arrowMA.activeFocus ? 0.20 : 0.07)
        }

        Components.NativeGlyph {
            visible: tile.split
            objectName: "wmQuickTileDetailsGlyph"
            x: arrowMA.x + (arrowMA.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(10, Math.round(13 * tile.uiScale))
            height: width
            roundToIconSize: false
            roleName: tile.mirroredLayout ? "go-previous-symbolic" : "go-next-symbolic"
            foreground: tile.active ? ColorType.contrastingForeground(detailsBrush.color) : tile.fg
            isMask: true
        }
    }

    PlasmaComponents3.Label {
        id: caption
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        objectName: "wmQuickTileCaption"
        text: tile.label
        color: Kirigami.Theme.textColor
        Layout.preferredHeight: tile.captionHeight
        Layout.minimumHeight: tile.captionHeight
        Layout.maximumHeight: tile.captionHeight
        font.pixelSize: TrayMetrics.quickTileCaptionFontSize(tile.uiScale)
        maximumLineCount: TrayMetrics.quickTileCaptionLines
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignTop
        textFormat: Text.PlainText
    }
}
