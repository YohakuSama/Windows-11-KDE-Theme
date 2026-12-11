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

import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

// qmllint disable unqualified
KCMUtils.SimpleKCM {
    id: root

    readonly property bool iconOnly: Plasmoid.pluginName === "org.kde.plasma.icontasks"
        || Plasmoid.pluginName === "org.kde.windowsmodern.icontasks"

    property alias cfg_groupingStrategy: groupingStrategy.currentIndex
    property alias cfg_groupedTaskVisualization: groupedTaskVisualization.currentIndex
    property alias cfg_groupPopups: groupPopups.checked
    property alias cfg_onlyGroupWhenFull: onlyGroupWhenFull.checked
    property int cfg_sortingStrategy
    property alias cfg_separateLaunchers: separateLaunchers.checked
    property alias cfg_hideLauncherOnStart: hideLauncherOnStart.checked
    property alias cfg_middleClickAction: middleClickAction.currentIndex
    property alias cfg_wheelEnabled: wheelEnabled.currentIndex
    property alias cfg_wheelSkipMinimized: wheelSkipMinimized.checked
    property alias cfg_showOnlyCurrentScreen: showOnlyCurrentScreen.checked
    property alias cfg_showOnlyCurrentDesktop: showOnlyCurrentDesktop.checked
    property alias cfg_showOnlyCurrentActivity: showOnlyCurrentActivity.checked
    property alias cfg_showOnlyMinimized: showOnlyMinimized.checked
    property alias cfg_minimizeActiveTaskOnClick: minimizeActive.checked
    property alias cfg_unhideOnAttention: unhideOnAttention.checked
    property alias cfg_reverseMode: reverseMode.checked

    headerPaddingEnabled: false
    header: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            id: annoyingAppWorkaroundMessage

            Layout.fillWidth: true
            position: Kirigami.InlineMessage.Position.Header

            text: i18nc("@info", "If you're using this setting to work around an application that demands attention too often, first look for a setting in the app to disable that behavior. If you don't find one, consider reporting this as a bug to the app's developer.")
        }
    }

    DBus.DBusServiceWatcher {
        id: effectWatcher
        busType: DBus.BusType.Session
        watchedService: "org.kde.KWin.Effect.WindowView1"
    }

    QQC2.ButtonGroup {
        id: reverseModeRadioButtonGroup
    }

    ColumnLayout {
        spacing: 0

        ColumnLayout {
            id: behaviorColumn
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: 680
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 8
            Layout.bottomMargin: 20
            spacing: 12

            readonly property int comboWidth: 248

            SettingsCard {
                SettingRow {
                    label: i18nc("@label:listbox how to group tasks", "Group:")

                    QQC2.ComboBox {
                        id: groupingStrategy
                        Layout.preferredWidth: behaviorColumn.comboWidth
                        model: [
                            i18nc("@item:inlistbox how to group tasks", "Do not group"),
                            i18nc("@item:inlistbox how to group tasks", "By program name")
                        ]
                    }
                }

                CardDivider {}

                Item {
                    Layout.fillWidth: true
                    implicitHeight: groupedClickCol.implicitHeight + 20

                    ColumnLayout {
                        id: groupedClickCol
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 10
                            bottomMargin: 10
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: i18nc("@label:listbox completes sentence like: … cycles through tasks", "Clicking grouped task:").replace(/[:：]\s*$/, "")
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                            }

                            QQC2.ComboBox {
                                id: groupedTaskVisualization
                                Layout.preferredWidth: behaviorColumn.comboWidth
                                enabled: groupingStrategy.currentIndex !== 0
                                model: [
                                    i18nc("@item:inlistbox Completes the sentence 'Clicking grouped task cycles through tasks' ", "Cycles through tasks"),
                                    i18nc("@item:inlistbox Completes the sentence 'Clicking grouped task shows small window previews' ", "Shows small window previews"),
                                    i18nc("@item:inlistbox Completes the sentence 'Clicking grouped task shows large window previews' ", "Shows large window previews"),
                                    i18nc("@item:inlistbox Completes the sentence 'Clicking grouped task shows textual list' ", "Shows textual list"),
                                ]
                                Accessible.name: currentText
                                Accessible.onPressAction: currentIndex = currentIndex === count - 1 ? 0 : (currentIndex + 1)
                            }
                        }

                        Kirigami.InlineMessage {
                            Layout.fillWidth: true
                            visible: groupedTaskVisualization.currentIndex === 2 && !effectWatcher.registered
                            type: Kirigami.MessageType.Warning
                            text: i18nc("@info displayed as InlineMessage", "The compositor does not support displaying windows side by side, so a textual list will be displayed instead.")
                        }

                        QQC2.CheckBox {
                            id: groupPopups
                            visible: !root.iconOnly
                            text: i18nc("@option:check grouped task", "Combine into single button")
                            enabled: groupingStrategy.currentIndex > 0
                        }

                        QQC2.CheckBox {
                            id: onlyGroupWhenFull
                            visible: !root.iconOnly
                            text: i18nc("@option:check grouped task","Group only when the Task Manager is full")
                            enabled: groupingStrategy.currentIndex > 0 && groupPopups.checked
                            Accessible.onPressAction: toggle()
                        }
                    }
                }

                CardDivider {}

                Item {
                    Layout.fillWidth: true
                    implicitHeight: sortCol.implicitHeight + 20

                    ColumnLayout {
                        id: sortCol
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 10
                            bottomMargin: 10
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: i18nc("@label:listbox sort tasks in grouped task", "Sort:").replace(/[:：]\s*$/, "")
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                            }

                            QQC2.ComboBox {
                                id: sortingStrategy
                                Layout.preferredWidth: behaviorColumn.comboWidth
                                textRole: "text"
                                valueRole: "value"
                                model: [
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "Do not sort"),
                                        "value": TaskManager.TasksModel.SortDisabled,
                                    },
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "Manually"),
                                        "value": TaskManager.TasksModel.SortManual,
                                    },
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "Alphabetically"),
                                        "value": TaskManager.TasksModel.SortAlpha,
                                    },
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "By desktop"),
                                        "value": TaskManager.TasksModel.SortVirtualDesktop,
                                    },
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "By activity"),
                                        "value": TaskManager.TasksModel.SortActivity,
                                    },
                                    {
                                        "text": i18nc("@item:inlistbox sort tasks in grouped task", "By horizontal window position"),
                                        "value": TaskManager.TasksModel.SortWindowPositionHorizontal,
                                    },
                                ]
                                onActivated: root.cfg_sortingStrategy = currentValue
                                Component.onCompleted: currentIndex = indexOfValue(root.cfg_sortingStrategy)
                            }
                        }

                        QQC2.CheckBox {
                            id: separateLaunchers
                            visible: !root.iconOnly
                            text: i18nc("@option:check configure task sorting", "Keep launchers separate")
                            enabled: sortingStrategy.currentValue === TaskManager.TasksModel.SortManual
                        }

                        QQC2.CheckBox {
                            id: hideLauncherOnStart
                            visible: !root.iconOnly
                            text: i18nc("@option:check for icons-and-text task manager", "Hide launchers after application startup")
                        }
                    }
                }
            }

            SettingsCard {
                SettingRow {
                    label: i18nc("@label for checkbox Part of a sentence: 'Clicking active task minimizes the task'", "Clicking active task:")

                    QQC2.CheckBox {
                        id: minimizeActive
                        text: i18nc("@option:check Part of a sentence: 'Clicking active task minimizes the task'", "Minimizes the task")
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18nc("@label:listbox completes sentence like: … does nothing", "Middle-clicking any task:")

                    QQC2.ComboBox {
                        id: middleClickAction
                        Layout.preferredWidth: behaviorColumn.comboWidth
                        model: [
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task does nothing'", "Does nothing"),
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task closes window or group'", "Closes window or group"),
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task opens a new window'", "Opens a new window"),
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task minimizes/restores window or group'", "Minimizes/Restores window or group"),
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task toggles grouping'", "Toggles grouping"),
                            i18nc("@item:inlistbox Part of a sentence: 'Middle-clicking any task brings it to the current virtual desktop'", "Brings it to the current virtual desktop")
                        ]
                    }
                }

                CardDivider {}

                Item {
                    Layout.fillWidth: true
                    implicitHeight: wheelCol.implicitHeight + 20

                    ColumnLayout {
                        id: wheelCol
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 10
                            bottomMargin: 10
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: i18nc("@label:listbox Part of a sentence: 'Scrolling behavior does nothing/cycles through tasks/cycles through the selected task's windows/adjusts the hovered task’s volume''", "Scrolling behavior:").replace(/[:：]\s*$/, "")
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                            }

                            QQC2.ComboBox {
                                id: wheelEnabled
                                Layout.preferredWidth: behaviorColumn.comboWidth
                                model: [
                                    i18nc("@item:inlistbox Part of a sentence: 'Scrolling behavior does nothing'", "Does nothing"),
                                    i18nc("@item:inlistbox Part of a sentence: 'Scrolling behavior cycles through all tasks'", "Cycles through all tasks"),
                                    i18nc("@item:inlistbox Part of a sentence: 'Scrolling behavior cycles through the hovered task's windows'", "Cycles through the hovered task’s windows"),
                                    i18nc("@item:inlistbox Part of a sentence: 'Scrolling behavior adjusts the hovered task’s volume'", "Adjusts the hovered task’s volume"),
                                ]
                            }
                        }

                        QQC2.CheckBox {
                            id: wheelSkipMinimized
                            text: i18nc("@option:check mouse wheel task cycling", "Skip minimized tasks")
                            enabled: wheelEnabled.currentIndex === 1 || wheelEnabled.currentIndex === 2
                        }
                    }
                }
            }

            SettingsCard {
                SettingBlock {
                    label: i18nc("@label for checkbox group, completes sentence like: … from current screen", "Show only tasks:")

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 6

                        QQC2.CheckBox {
                            id: showOnlyCurrentDesktop
                            text: i18nc("@option:check completes sentence: show only tasks", "From the current desktop")
                        }

                        QQC2.CheckBox {
                            id: showOnlyCurrentActivity
                            text: i18nc("@option:check completes sentence: show only tasks", "From the current activity")
                        }

                        QQC2.CheckBox {
                            id: showOnlyCurrentScreen
                            text: i18nc("@option:check completes sentence: show only tasks", "From the current screen")
                        }

                        QQC2.CheckBox {
                            id: showOnlyMinimized
                            text: i18nc("@option:check completes sentence: show only tasks", "That are minimized")
                        }
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18nc("@label for checkbox, completes sentence: … unhide if window wants attention", "When panel is hidden:")

                    QQC2.CheckBox {
                        id: unhideOnAttention
                        text: i18nc("@option:check completes sentence: When panel is hidden", "Unhide when a window wants attention")
                        onToggled: {
                            annoyingAppWorkaroundMessage.visible = !unhideOnAttention.checked;
                        }
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18nc("@label for radiobutton group completes sentence like: … on the bottom", "New tasks appear:")

                    QQC2.RadioButton {
                        checked: !reverseMode.checked
                        text: {
                            if (Plasmoid.formFactor === PlasmaCore.Types.Vertical) {
                                return i18nc("@option:check completes sentence: New tasks appear", "On the bottom")
                            }
                            if (Application.layoutDirection === Qt.LeftToRight) {
                                return i18nc("@option:check completes sentence: New tasks appear", "To the right");
                            } else {
                                return i18nc("@option:check completes sentence: New tasks appear", "To the left")
                            }
                        }
                        QQC2.ButtonGroup.group: reverseModeRadioButtonGroup
                    }

                    QQC2.RadioButton {
                        id: reverseMode
                        checked: Plasmoid.configuration.reverseMode === true
                        text: {
                            if (Plasmoid.formFactor === PlasmaCore.Types.Vertical) {
                                return i18nc("@option:check completes sentence: New tasks appear", "On the top")
                            }
                            if (Application.layoutDirection === Qt.LeftToRight) {
                                return i18nc("@option:check completes sentence: New tasks appear", "To the left");
                            } else {
                                return i18nc("@option:check completes sentence: New tasks appear", "To the right");
                            }
                        }
                        QQC2.ButtonGroup.group: reverseModeRadioButtonGroup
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
