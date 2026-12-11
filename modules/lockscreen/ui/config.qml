import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.kirigami as Kirigami

// qmllint disable unqualified
Kirigami.ScrollablePage {
    title: i18n("Lock Screen")

    ColumnLayout {
        spacing: 0

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: 680
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 8
            Layout.bottomMargin: 20
            spacing: 10

            QQC2.Label {
                Layout.fillWidth: true
                Layout.topMargin: 4
                text: i18n("Lock screen:").replace(/[:：]\s*$/, "")
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }

            Rectangle {
                readonly property bool darkSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5
                Layout.fillWidth: true
                implicitHeight: lockCardCol.implicitHeight + 24
                radius: 6
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.045 : 0.035)
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.085 : 0.09)

                ColumnLayout {
                    id: lockCardCol
                    anchors {
                        fill: parent
                        leftMargin: 16
                        rightMargin: 16
                        topMargin: 12
                        bottomMargin: 12
                    }
                    spacing: 8

                    QQC2.CheckBox {
                        id: showClockCheck
                        text: i18n("Show clock")
                        checked: cfg_alwaysShowClock
                        onCheckedChanged: cfg_alwaysShowClock = checked
                    }

                    QQC2.CheckBox {
                        enabled: showClockCheck.checked
                        leftPadding: mirrored ? 0 : (showClockCheck.indicator.width + showClockCheck.spacing)
                        rightPadding: mirrored ? (showClockCheck.indicator.width + showClockCheck.spacing) : 0
                        text: i18n("Hide clock when prompt is hidden")
                        checked: cfg_hideClockWhenIdle
                        onCheckedChanged: cfg_hideClockWhenIdle = checked
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        implicitHeight: 1
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
                    }

                    QQC2.CheckBox {
                        text: i18n("Show media controls")
                        checked: cfg_showMediaControls
                        onCheckedChanged: cfg_showMediaControls = checked
                    }
                }
            }
        }
    }
}
// qmllint enable unqualified
