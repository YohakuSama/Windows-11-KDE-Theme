/*
    SPDX-FileCopyrightText: 2026 Jeysef <jeysef@users.noreply.github.com>
    SPDX-License-Identifier: GPL-3.0-or-later

    Windows 11 taskbar Search display modes.
*/
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

// i18n() is put into the context by Plasma, where qmllint cannot see it.
// qmllint disable unqualified
KCM.SimpleKCM {
    id: configGeneral
    property int cfg_searchMode

    ButtonGroup {
        id: modeGroup
    }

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

            SectionHeader {
                text: i18nc("@label:group", "Show search as:").replace(/[:：]\s*$/, "")
            }

            SettingsCard {
                Item {
                    Layout.fillWidth: true
                    implicitHeight: modeCol.implicitHeight + 24

                    ColumnLayout {
                        id: modeCol
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 12
                            bottomMargin: 12
                        }
                        spacing: 6

                        RadioButton {
                            text: i18nc("@option:radio", "Search box")
                            ButtonGroup.group: modeGroup
                            checked: configGeneral.cfg_searchMode === 0
                            onToggled: if (checked) configGeneral.cfg_searchMode = 0
                        }
                        RadioButton {
                            text: i18nc("@option:radio", "Search icon and label")
                            ButtonGroup.group: modeGroup
                            checked: configGeneral.cfg_searchMode === 1
                            onToggled: if (checked) configGeneral.cfg_searchMode = 1
                        }
                        RadioButton {
                            text: i18nc("@option:radio", "Search icon only")
                            ButtonGroup.group: modeGroup
                            checked: configGeneral.cfg_searchMode === 2
                            onToggled: if (checked) configGeneral.cfg_searchMode = 2
                        }

                        Label {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            text: i18nc("@info", "Vertical panels always show the icon.")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }

            SectionHeader {
                text: i18n("Search Results & Indexing")
            }

            SettingsCard {
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(50, providersRow.implicitHeight + 20)

                    RowLayout {
                        id: providersRow
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 10
                            bottomMargin: 10
                        }
                        spacing: 16

                        Label {
                            Layout.fillWidth: true
                            text: i18n("Search providers:").replace(/[:：]\s*$/, "")
                            textFormat: Text.PlainText
                            wrapMode: Text.WordWrap
                        }

                        Button {
                            icon.name: "configure-symbolic"
                            text: i18n("Configure Search Plugins…")
                            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_plasmasearch")
                        }
                    }
                }
            }
        }
    }

    component SectionHeader: Label {
        Layout.fillWidth: true
        Layout.topMargin: 4
        font.weight: Font.DemiBold
        textFormat: Text.PlainText
    }

    component SettingsCard: Rectangle {
        readonly property bool darkSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5
        default property alias cardData: cardColumn.data
        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + 2
        radius: 6
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.045 : 0.035)
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.085 : 0.09)

        ColumnLayout {
            id: cardColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 1
            }
            spacing: 0
        }
    }
}
// qmllint enable unqualified
