// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../lib" as Lib
import ".." as Components
import "../../js/trayMetrics.js" as TrayMetrics

ColumnLayout {
    id: section

    property string headerTitle: ""
    property bool deviceAvailable: false
    property string activeIconSource: ""
    property string activeLabel: ""
    property var deviceModel: null
    property var iconForModel: null
    property bool expanded: false
    readonly property bool hasMultiple: (deviceModel ? deviceModel.count : 0) > 1
        || ((deviceModel ? deviceModel.count : 0) > 0 && !deviceAvailable)
    readonly property bool effectiveExpanded: expanded && hasMultiple

    signal deviceSelected(var pulseObject)

    spacing: 0

    Lib.SectionHeader {
        text: section.headerTitle
    }

    Lib.ListRow {
        Layout.fillWidth: true
        selected: section.deviceAvailable
        interactive: section.hasMultiple
        enabled: section.deviceAvailable || section.hasMultiple
        iconSource: section.activeIconSource
        text: section.activeLabel
        trailing: section.hasMultiple ? arrowComponent : null
        onClicked: if (section.hasMultiple) section.expanded = !section.effectiveExpanded
    }

    Component {
        id: arrowComponent
        Components.NativeGlyph {
            width: TrayMetrics.sectionChevronExtent
            height: TrayMetrics.sectionChevronExtent
            roleName: "go-down-symbolic"
            rotation: section.effectiveExpanded ? 180 : 0
            Behavior on rotation {
                NumberAnimation { duration: Kirigami.Units.shortDuration > 0 ? TrayMetrics.sectionChevronRotateDuration : 0 }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: section.effectiveExpanded ? deviceList.implicitHeight : 0
        clip: true
        visible: section.effectiveExpanded || height > 0
        enabled: section.effectiveExpanded

        Behavior on Layout.preferredHeight {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration > 0 ? TrayMetrics.sectionExpandDuration : 0
                easing.type: Easing.OutQuad
            }
        }

        ColumnLayout {
            id: deviceList
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            Repeater {
                model: section.deviceModel

                delegate: Lib.ListRow {
                    Layout.fillWidth: true
                    selected: model.PulseObject && model.PulseObject.default
                    iconSource: section.iconForModel ? section.iconForModel(model) : ""
                    text: model.Description || model.Name || i18n("Unknown device")
                    onClicked: section.deviceSelected(model.PulseObject)
                }
            }
        }
    }
}
