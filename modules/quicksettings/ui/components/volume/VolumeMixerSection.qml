import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../../lib" as Lib
import ".." as Components
import "../../js/colorType.js" as ColorType
import "../../js/controlMetrics.js" as ControlMetrics
import "../../js/funcs.js" as Funcs
import "../../js/trayMetrics.js" as TrayMetrics

ColumnLayout {
    id: section

    property var models
    property color shellAccent: ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)
    property bool hasApps: models.sinkInputFilterModel.count > 0
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color accent: ColorType.accentForSurface(shellAccent,
        Qt.color(ColorType.cardFill(dark, false)))

    spacing: 4
    visible: hasApps

    Repeater {
        model: models.sinkInputFilterModel

        delegate: Item {
            id: appRow
            required property var model
            readonly property string appName: (model.Client && model.Client.name) || model.Name || i18n("Unknown application")
            Layout.fillWidth: true
            Layout.preferredHeight: appCardColumn.implicitHeight + 12

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: TrayMetrics.detailRowOuterInset
                anchors.rightMargin: TrayMetrics.detailRowOuterInset
                radius: ControlMetrics.controlCornerRadius
                color: ColorType.rowFill(section.dark, false, rowHover.hovered, false)

                HoverHandler { id: rowHover }

                ColumnLayout {
                    id: appCardColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: TrayMetrics.compactRowContentInset
                    anchors.rightMargin: TrayMetrics.compactRowContentInset
                    spacing: 2

                    // Row 1: 20px Application Icon + Full Elided Application Name
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        spacing: TrayMetrics.compactRowSpacing

                        Item {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            Layout.alignment: Qt.AlignVCenter

                            // Preserve genuine application branding. Only the
                            // generic system fallback comes from Windows.
                            Kirigami.Icon {
                                id: applicationIcon
                                anchors.fill: parent
                                source: appRow.model.IconName || ""
                                fallback: ""
                                visible: !!appRow.model.IconName && valid
                                opacity: appRow.model.Muted ? 0.5 : 1
                                isMask: false
                                roundToIconSize: false
                            }

                            Components.NativeGlyph {
                                anchors.fill: parent
                                roleName: "audio-volume-high-symbolic"
                                opacity: appRow.model.Muted ? 0.55 : 0.85
                                visible: !applicationIcon.visible && nativeSource.length > 0
                            }
                        }

                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: appRow.appName
                            textFormat: Text.PlainText
                            color: Kirigami.Theme.textColor
                            opacity: appRow.model.Muted ? 0.65 : 1
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                    }

                    // Row 2: 28x28 Mute Button + Full-Width WinUI Slider
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        spacing: 6

                        Item {
                            id: appMuteSlot
                            objectName: "wmVolumeMixerAppMuteButton"
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: appRow.model.Muted
                                ? i18n("Unmute %1", appRow.appName) : i18n("Mute %1", appRow.appName)
                            Accessible.onPressAction: appRow.model.Muted = !appRow.model.Muted
                            Keys.onReturnPressed: event => {
                                if (!event.isAutoRepeat) appRow.model.Muted = !appRow.model.Muted;
                            }
                            Keys.onEnterPressed: event => {
                                if (!event.isAutoRepeat) appRow.model.Muted = !appRow.model.Muted;
                            }
                            Keys.onSpacePressed: event => {
                                if (!event.isAutoRepeat) appRow.model.Muted = !appRow.model.Muted;
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: ControlMetrics.controlCornerRadius
                                color: Qt.rgba(Kirigami.Theme.textColor.r,
                                    Kirigami.Theme.textColor.g,
                                    Kirigami.Theme.textColor.b,
                                    muteMouse.containsPress ? 0.12
                                        : (appMuteHover.hovered || appMuteSlot.activeFocus) ? 0.07 : 0)
                                border.width: appMuteSlot.activeFocus ? 1 : 0
                                border.color: section.accent
                            }

                            Components.NativeGlyph {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                roleName: Funcs.volIconName(appRow.model.Volume ?? 0, !!appRow.model.Muted, true)
                                opacity: appRow.model.Muted ? 0.65 : 1
                            }

                            MouseArea {
                                id: muteMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appRow.model.Muted = !appRow.model.Muted
                            }

                            PlasmaComponents3.ToolTip {
                                visible: appMuteHover.hovered
                                text: appMuteSlot.Accessible.name
                            }

                            HoverHandler { id: appMuteHover }
                        }

                        Lib.Slider {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            implicitHeight: 32
                            shellAccent: section.shellAccent
                            sliderAccessibleName: appRow.appName
                            from: 0
                            to: 65536
                            value: appRow.model.Muted ? 0 : appRow.model.Volume
                            stepSize: Math.round(65536 / 100)
                            onMoved: v => {
                                appRow.model.Volume = v;
                                appRow.model.Muted = v === 0;
                            }
                            onReleased: section.models.playFeedback(appRow.model.DeviceIndex)
                        }
                    }
                }
            }
        }
    }
}
