import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../js/colorType.js" as ColorType
import "../components" as Components
import "../js/controlMetrics.js" as ControlMetrics
import "../js/trayMetrics.js" as TrayMetrics

Item {
    id: row

    property string iconSource
    property string text
    property bool selected: false
    // A present device may have nothing to switch to. Keep its text/icon
    // enabled while removing the row's interaction and focus target.
    property bool interactive: true
    property int inset: TrayMetrics.detailRowOuterInset
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color accent: ColorType.accentForSurface(
        ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor),
        Qt.color(ColorType.cardFill(dark, false)), 4.5)
    property Component trailing: null

    signal clicked

    Layout.fillWidth: true
    Layout.preferredHeight: 40
    activeFocusOnTab: row.interactive
    Accessible.role: row.interactive ? Accessible.Button : Accessible.StaticText
    Accessible.name: row.text
    Accessible.onPressAction: if (row.interactive) row.clicked()
    Keys.enabled: row.interactive
    Keys.onReturnPressed: event => { if (row.interactive && !event.isAutoRepeat) row.clicked(); }
    Keys.onEnterPressed: event => { if (row.interactive && !event.isAutoRepeat) row.clicked(); }
    Keys.onSpacePressed: event => { if (row.interactive && !event.isAutoRepeat) row.clicked(); }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: row.inset
        anchors.rightMargin: row.inset
        radius: ControlMetrics.controlCornerRadius
        color: ColorType.rowFill(row.dark, row.selected, rowMouse.containsMouse, rowMouse.containsPress)
        border.width: row.activeFocus ? 1 : 0
        border.color: row.accent

        Rectangle {
            anchors.left: row.LayoutMirroring.enabled ? undefined : parent.left
            anchors.right: row.LayoutMirroring.enabled ? parent.right : undefined
            anchors.verticalCenter: parent.verticalCenter
            width: ControlMetrics.listSelectionPillWidth
            height: rowMouse.containsPress
                ? Math.min(ControlMetrics.listSelectionPillPressedHeight, parent.height - 8)
                : Math.min(ControlMetrics.listSelectionPillHeight, parent.height - 8)
            radius: width / 2
            visible: row.selected
            color: row.accent
            Behavior on height {
                NumberAnimation {
                    duration: Kirigami.Units.shortDuration > 0 ? ControlMetrics.controlFastDuration : 0
                    easing.type: Easing.OutQuad
                }
            }
        }

        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: TrayMetrics.compactRowContentInset
            anchors.rightMargin: TrayMetrics.compactRowContentInset
            spacing: TrayMetrics.compactRowSpacing

            Item {
                Layout.preferredWidth: TrayMetrics.compactRowIconExtent
                Layout.preferredHeight: TrayMetrics.compactRowIconExtent
                visible: row.iconSource.length > 0
                Components.NativeGlyph {
                    anchors.fill: parent
                    roleName: row.iconSource
                }
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: row.text
                textFormat: Text.PlainText
                color: Kirigami.Theme.textColor
                font.pixelSize: 12
                font.weight: row.selected ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }

            Loader {
                Layout.preferredWidth: item ? item.width : 0
                Layout.preferredHeight: item ? item.height : 0
                visible: row.trailing !== null
                sourceComponent: row.trailing
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            enabled: row.interactive
            hoverEnabled: row.interactive
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }
}
