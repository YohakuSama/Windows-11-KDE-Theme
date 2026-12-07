// A white, icon-only button for the lock screen's status row.
import QtQuick
import QtQuick.Controls
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "controlMetrics.js" as ControlMetrics
import "lockMetrics.js" as LockMetrics

PlasmaComponents3.ToolButton {
    id: button
    property bool popupOpen: false
    property bool highContrast: false
    contentItem: Item {
        NativeGlyph {
            anchors.centerIn: parent
            width: Math.min(LockMetrics.statusGlyphExtent, parent.width, parent.height)
            height: width
            roleName: button.icon.name
            foreground: button.highContrast && (button.popupOpen || button.hovered || button.down) ? "#000000" : "#FFFFFF"
        }
    }
    implicitWidth: LockMetrics.statusButtonExtent
    implicitHeight: LockMetrics.statusButtonExtent
    width: LockMetrics.statusButtonExtent
    height: LockMetrics.statusButtonExtent
    icon.width: LockMetrics.statusGlyphExtent
    icon.height: LockMetrics.statusGlyphExtent
    icon.color: "#FFFFFF"
    display: AbstractButton.IconOnly
    flat: true
    focusPolicy: Qt.NoFocus
    background: Rectangle {
        radius: ControlMetrics.controlCornerRadius
        color: {
            if (button.highContrast) {
                return (button.popupOpen || button.hovered || button.down) ? "#1AEBFF" : "#000000";
            }
            if (button.down) return "#33FFFFFF";
            if (button.popupOpen) return "#28FFFFFF";
            if (button.hovered) return "#20FFFFFF";
            return "transparent";
        }
        border.width: button.highContrast ? 1 : (button.activeFocus || button.popupOpen ? 1 : 0)
        border.color: button.highContrast ? "#FFFFFF" : (button.activeFocus ? "#FFFFFF" : "#40FFFFFF")
    }
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
    Accessible.name: text
    PlasmaComponents3.ToolTip.text: text
    PlasmaComponents3.ToolTip.visible: hovered && !popupOpen && text.length > 0
    PlasmaComponents3.ToolTip.delay: 500
}
