/*
    SPDX-FileCopyrightText: 2013 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

// qmllint disable unqualified
KCMUtils.SimpleKCM {
    id: root

    readonly property bool plasmaPaAvailable: Qt.createComponent("PulseAudio.qml").status === Component.Ready
    readonly property bool plasmoidVertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool iconOnly: Plasmoid.pluginName === "org.kde.plasma.icontasks"
        || Plasmoid.pluginName === "org.kde.windowsmodern.icontasks"

    property alias cfg_showToolTips: showToolTips.checked
    property alias cfg_highlightWindows: highlightWindows.checked
    property bool cfg_indicateAudioStreams
    property bool cfg_interactiveMute
    property bool cfg_tooltipControls
    property alias cfg_fill: fill.checked
    property alias cfg_maxStripes: maxStripes.value
    property alias cfg_forceStripes: forceStripes.checked
    property alias cfg_taskMaxWidth: taskMaxWidth.currentIndex
    property int cfg_iconSpacing: 0

    QQC2.ButtonGroup {
        id: stripesGroup
        buttons: [forbidStripes, allowStripes, forceStripes]
    }

    Component.onCompleted: {
        if (maxStripes.value === 1) {
            forbidStripes.checked = true;
        } else if (!Plasmoid.configuration.forceStripes && maxStripes.value > 1) {
            allowStripes.checked = true;
        } else if (Plasmoid.configuration.forceStripes && maxStripes.value > 1) {
            forceStripes.checked = true;
        }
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
            spacing: 12

            SettingsCard {
                SettingBlock {
                    label: i18nc("@label for several checkboxes", "General:")

                    QQC2.CheckBox {
                        id: showToolTips
                        text: i18nc("@option:check section General", "Show small window previews when hovering over tasks")
                    }

                    QQC2.CheckBox {
                        id: highlightWindows
                        text: showToolTips.checked
                            ? i18nc("@option:check section General", "Hide other windows when hovering over previews")
                            : i18nc("@option:check section General", "Hide other windows when hovering over tooltips")
                    }

                    QQC2.CheckBox {
                        id: indicateAudioStreams
                        text: i18nc("@option:check section General", "Show an indicator when a task is playing audio")
                        checked: root.cfg_indicateAudioStreams && root.plasmaPaAvailable
                        onToggled: root.cfg_indicateAudioStreams = checked
                        enabled: root.plasmaPaAvailable
                    }

                    QQC2.CheckBox {
                        id: interactiveMute
                        leftPadding: mirrored ? 0 : (indicateAudioStreams.indicator.width + indicateAudioStreams.spacing)
                        rightPadding: mirrored ? (indicateAudioStreams.indicator.width + indicateAudioStreams.spacing) : 0
                        text: i18nc("@option:check section General", "Mute task when clicking indicator")
                        checked: root.cfg_interactiveMute && root.plasmaPaAvailable
                        onToggled: root.cfg_interactiveMute = checked
                        enabled: indicateAudioStreams.checked && root.plasmaPaAvailable
                    }

                    QQC2.CheckBox {
                        id: tooltipControls
                        text: i18nc("@option:check section General", "Show media and volume controls in tooltip")
                        checked: root.cfg_tooltipControls && root.plasmaPaAvailable
                        onToggled: root.cfg_tooltipControls = checked
                        enabled: root.plasmaPaAvailable
                    }

                    QQC2.CheckBox {
                        id: fill
                        text: i18nc("@option:check section General", "Fill free space on panel")
                    }
                }
            }

            SettingsCard {
                SettingRow {
                    visible: !root.iconOnly && !root.plasmoidVertical
                    label: i18nc("@label:listbox", "Maximum task width:")

                    QQC2.ComboBox {
                        id: taskMaxWidth
                        Layout.minimumWidth: 196
                        model: [
                            i18nc("@item:inlistbox how wide a task item should be", "Narrow"),
                            i18nc("@item:inlistbox how wide a task item should be", "Medium"),
                            i18nc("@item:inlistbox how wide a task item should be", "Wide")
                        ]
                    }
                }

                CardDivider {
                    visible: !root.iconOnly && !root.plasmoidVertical
                }

                SettingRow {
                    visible: root.iconOnly
                    label: i18nc("@label:listbox", "Spacing between icons:")

                    QQC2.ComboBox {
                        Layout.minimumWidth: 196
                        model: [
                            {
                                "label": i18nc("@item:inlistbox Icon spacing", "Small"),
                                "spacing": 0
                            },
                            {
                                "label": i18nc("@item:inlistbox Icon spacing", "Normal"),
                                "spacing": 1
                            },
                            {
                                "label": i18nc("@item:inlistbox Icon spacing", "Large"),
                                "spacing": 3
                            },
                        ]
                        textRole: "label"
                        currentIndex: switch (root.cfg_iconSpacing) {
                            case 0: return 0;
                            case 1: return 1;
                            case 3: return 2;
                            default: return 1;
                        }
                        onActivated: {
                            root.cfg_iconSpacing = model[currentIndex]["spacing"];
                        }
                    }
                }

                CardDivider {
                    visible: root.iconOnly
                }

                SettingBlock {
                    label: root.plasmoidVertical
                        ? i18nc("@label for radio button group, completes sentence: … when panel is low on space etc.", "Use multi-column view:")
                        : i18nc("@label for radio button group, completes sentence: … when panel is low on space etc.", "Use multi-row view:")

                    QQC2.RadioButton {
                        id: forbidStripes
                        onToggled: {
                            if (checked) {
                                maxStripes.value = 1
                            }
                        }
                        text: i18nc("@option:radio Never use multi-column view for Task Manager", "Never")
                    }

                    QQC2.RadioButton {
                        id: allowStripes
                        onToggled: {
                            if (checked) {
                                maxStripes.value = Math.max(2, maxStripes.value)
                            }
                        }
                        text: i18nc("@option:radio completes sentence: Use multi-column/row view", "When panel is low on space and thick enough")
                    }

                    QQC2.RadioButton {
                        id: forceStripes
                        onToggled: {
                            if (checked) {
                                maxStripes.value = Math.max(2, maxStripes.value)
                            }
                        }
                        text: i18nc("@option:radio completes sentence: Use multi-column/row view", "Always when panel is thick enough")
                    }
                }

                CardDivider {}

                SettingRow {
                    label: root.plasmoidVertical
                        ? i18nc("@label:spinbox maximum number of columns for tasks", "Maximum columns:")
                        : i18nc("@label:spinbox maximum number of rows for tasks", "Maximum rows:")

                    QQC2.SpinBox {
                        id: maxStripes
                        enabled: maxStripes.value > 1
                        from: 1
                    }
                }
            }
        }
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

    component CardDivider: Rectangle {
        readonly property bool darkSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.07 : 0.075)
    }

    component SettingRow: Item {
        id: rowRoot
        property string label: ""
        default property alias controlData: rowControls.data
        Layout.fillWidth: true
        implicitHeight: Math.max(50, rowInner.implicitHeight + 20)

        RowLayout {
            id: rowInner
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
                topMargin: 10
                bottomMargin: 10
            }
            spacing: 16

            QQC2.Label {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: rowRoot.label.replace(/[:：]\s*$/, "")
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }

            RowLayout {
                id: rowControls
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: 8
            }
        }
    }

    component SettingBlock: Item {
        id: blockRoot
        property string label: ""
        default property alias blockData: blockCol.data
        Layout.fillWidth: true
        implicitHeight: blockOuter.implicitHeight + 24

        ColumnLayout {
            id: blockOuter
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
                topMargin: 12
                bottomMargin: 12
            }
            spacing: 8

            QQC2.Label {
                Layout.fillWidth: true
                text: blockRoot.label.replace(/[:：]\s*$/, "")
                textFormat: Text.PlainText
            }

            ColumnLayout {
                id: blockCol
                Layout.fillWidth: true
                spacing: 6
            }
        }
    }
}
// qmllint enable unqualified
