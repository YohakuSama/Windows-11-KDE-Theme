/*
    SPDX-FileCopyrightText: 2015 Martin Klapetek <mklapetek@kde.org>
    SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import "code/dateformat.js" as DateFormat

// qmllint disable unqualified
KCMUtils.ScrollViewKCM {
    id: calendarPage

    signal configurationChanged()

    property alias cfg_showWeekNumbers: showWeekNumbers.checked
    property int cfg_firstDayOfWeek
    property string cfg_alternateCalendar
    property bool unsavedChanges: false
    readonly property var calendarLocale: Qt.locale(DateFormat.calendarLocaleName(
        i18nc("@info calendar display locale (translate to a Qt locale name)", "system"), Qt.locale().name))

    extraFooterTopPadding: true

    function saveConfig() {
        Plasmoid.configuration.enabledCalendarPlugins = eventPluginsManager.enabledPlugins;
        Plasmoid.configuration.writeConfig()
        unsavedChanges = false
    }

    function checkUnsavedChanges() {
        calendarPage.unsavedChanges = !(Plasmoid.configuration.enabledCalendarPlugins.every(entry => eventPluginsManager.enabledPlugins.includes(entry))
            && eventPluginsManager.enabledPlugins.every(entry => Plasmoid.configuration.enabledCalendarPlugins.includes(entry)))
    }

    PlasmaCalendar.EventPluginsManager {
        id: eventPluginsManager
        Component.onCompleted: {
            populateEnabledPluginsList(Plasmoid.configuration.enabledCalendarPlugins);
        }
    }

    header: ColumnLayout {
        id: headerRoot
        spacing: 0

        readonly property int comboWidth: Math.max(
            210, firstDayOfWeekCombo.implicitWidth, alternateCalendarCombo.implicitWidth)

        Rectangle {
            readonly property bool darkSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            implicitHeight: headerCardCol.implicitHeight + 2
            radius: 6
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.045 : 0.035)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.085 : 0.09)

            ColumnLayout {
                id: headerCardCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 1
                }
                spacing: 0

                SettingRow {
                    label: i18nc("@option:check formdata label", "General:")

                    QQC2.CheckBox {
                        id: showWeekNumbers
                        text: i18nc("@option:check", "Show week numbers")
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18nc("@label:listbox", "First day of week:")

                    QQC2.ComboBox {
                        id: firstDayOfWeekCombo
                        Layout.preferredWidth: headerRoot.comboWidth
                        textRole: "text"
                        model: [-1, 0, 1, 2, 3, 4, 5, 6].map(day => ({
                            day,
                            text: day === -1 ? i18nc("@item:inlistbox first day of week option", "Use region defaults") : calendarPage.calendarLocale.dayName(day),
                        }))
                        onActivated: index => {
                            calendarPage.cfg_firstDayOfWeek = model[index].day;
                        }
                        currentIndex: model.findIndex(item => item.day === calendarPage.cfg_firstDayOfWeek)
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18n("Additional calendar:")

                    QQC2.ComboBox {
                        id: alternateCalendarCombo
                        Layout.preferredWidth: headerRoot.comboWidth
                        textRole: "text"
                        valueRole: "value"
                        model: [
                            {text: i18nc("@item:inlistbox first day of week option", "Use region defaults"), value: "auto"},
                            {text: i18n("Chinese lunar calendar"), value: "chineseLunar"},
                            {text: i18n("Gregorian calendar only"), value: "none"}
                        ]
                        currentIndex: Math.max(0, model.findIndex(item => item.value === calendarPage.cfg_alternateCalendar))
                        onActivated: index => calendarPage.cfg_alternateCalendar = model[index].value
                    }
                }
            }
        }
    }

    view: ListView {
        id: pluginListView
        activeFocusOnTab: true
        model: eventPluginsManager.model
        header: Kirigami.InlineViewHeader {
            text: i18nc("@title:column", "Available Add-Ons")
            width: pluginListView.width
        }
        headerPositioning: ListView.OverlayHeader
        delegate: QQC2.CheckDelegate {
            id: delegate
            required property var model
            width: pluginListView.width
            checked: model.checked
            text: model.display
            property string subtitle: model.toolTip
            icon.source: model.decoration

            Accessible.onPressAction: {
                toggle();
                clicked();
            }

            onClicked: {
                model.checked = checked;
                calendarPage.checkUnsavedChanges();
            }

            contentItem: Kirigami.IconTitleSubtitle {
                width: delegate.availableWidth
                icon: icon.fromControlsIcon(delegate.icon)
                title: delegate.text
                subtitle: delegate.subtitle
                selected: delegate.highlighted || delegate.pressed
            }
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
        implicitHeight: Math.max(48, rowInner.implicitHeight + 18)

        RowLayout {
            id: rowInner
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
                topMargin: 9
                bottomMargin: 9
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
}
// qmllint enable unqualified
