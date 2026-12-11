/*
    SPDX-FileCopyrightText: 2013 Bhushan Shah <bhush94@gmail.com>
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2015 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Qt.labs.platform as Platform

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.config as KConfig
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import "code/dateformat.js" as DateFormat

// qmllint disable unqualified
KCMUtils.SimpleKCM {
    id: appearancePage
    property alias cfg_autoFontAndSize: autoFontAndSizeRadioButton.checked

    property alias cfg_fontFamily: fontDialog.fontChosen.family
    property alias cfg_boldText: fontDialog.fontChosen.bold
    property alias cfg_italicText: fontDialog.fontChosen.italic
    property alias cfg_fontWeight: fontDialog.fontChosen.weight
    property alias cfg_fontStyleName: fontDialog.fontChosen.styleName
    property alias cfg_fontSize: fontDialog.fontChosen.pointSize

    property string cfg_timeFormat: ""
    property alias cfg_showLocalTimezone: showLocalTimeZone.checked
    property alias cfg_displayTimezoneFormat: displayTimeZoneFormat.currentIndex
    property alias cfg_showSeconds: showSecondsComboBox.currentIndex

    property alias cfg_showDate: showDate.checked
    property string cfg_dateFormat: "regionalDate"
    property alias cfg_customDateFormat: customDateFormat.text
    property alias cfg_use24hFormat: use24hFormat.currentIndex
    property alias cfg_dateDisplayFormat: dateDisplayFormat.currentIndex

    property alias cfg_expandedWidth: expandedWidthSpinBox.value
    property alias cfg_showNotificationButton: notificationButtonCheck.checked
    property alias cfg_showTimeInNotificationCenter: notificationTimeCheck.checked

    property real comboBoxWidth: Math.max(196,
                                          dateDisplayFormat.implicitWidth,
                                          showSecondsComboBox.implicitWidth,
                                          displayTimeZoneFormat.implicitWidth,
                                          use24hFormat.implicitWidth,
                                          dateFormat.implicitWidth)

    QQC2.ButtonGroup {
        id: timezoneVisibilityGroup
        buttons: [showLocalTimeZoneWhenDifferent, showLocalTimeZone]
    }

    QQC2.ButtonGroup {
        id: fontModeGroup
        buttons: [autoFontAndSizeRadioButton, manualFontAndSizeRadioButton]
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
                    label: i18n("Information:")

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.CheckBox {
                            id: showDate
                            Layout.fillWidth: true
                            text: i18n("Show date")
                        }

                        QQC2.ComboBox {
                            id: dateDisplayFormat
                            enabled: showDate.checked
                            visible: Plasmoid.formFactor !== PlasmaCore.Types.Vertical
                            Layout.preferredWidth: appearancePage.comboBoxWidth
                            model: [
                                i18n("Adaptive location"),
                                i18n("Always beside time"),
                                i18n("Always below time"),
                            ]
                            onActivated: appearancePage.cfg_dateDisplayFormat = currentIndex
                        }
                    }

                    QQC2.CheckBox {
                        id: notificationTimeCheck
                        text: i18n("Show time in the notification center")
                    }

                    QQC2.CheckBox {
                        id: notificationButtonCheck
                        text: i18n("Show notification center button beside the clock")
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18n("Show seconds:")

                    QQC2.ComboBox {
                        id: showSecondsComboBox
                        Layout.preferredWidth: appearancePage.comboBoxWidth
                        model: [
                            i18nc("@option:check", "Never"),
                            i18nc("@option:check", "Only in the tooltip"),
                            i18n("Always"),
                        ]
                        onActivated: appearancePage.cfg_showSeconds = currentIndex
                    }
                }
            }

            SettingsCard {
                SettingRow {
                    label: i18nc("@label:listbox", "Time display:")

                    QQC2.ComboBox {
                        id: use24hFormat
                        Layout.preferredWidth: appearancePage.comboBoxWidth
                        model: [
                            i18nc("@item:inlistbox time display option", "12-Hour"),
                            i18nc("@item:inlistbox time display option", "Windows 12-hour (AM/PM)"),
                            i18nc("@item:inlistbox time display option", "24-Hour"),
                            i18nc("@item:inlistbox time display option", "Use region defaults")
                        ]
                        onActivated: appearancePage.cfg_use24hFormat = currentIndex
                    }

                    QQC2.Button {
                        id: changeRegionalSettingsButton
                        visible: KConfig.KAuthorized.authorizeControlModule("kcm_regionandlang")
                        text: i18nc("@action:button opens kcm", "Change Regional Settings…")
                        icon.name: "preferences-desktop-locale-symbolic"
                        onClicked: KCMUtils.KCMLauncher.openSystemSettings("kcm_regionandlang")
                    }
                }

                CardDivider {}

                Item {
                    Layout.fillWidth: true
                    implicitHeight: dateFormatCol.implicitHeight + 22
                    enabled: showDate.checked

                    ColumnLayout {
                        id: dateFormatCol
                        anchors {
                            fill: parent
                            leftMargin: 16
                            rightMargin: 16
                            topMargin: 11
                            bottomMargin: 11
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: i18nc("@label:listbox", "Date format:").replace(/[:：]\s*$/, "")
                                textFormat: Text.PlainText
                            }

                            QQC2.Label {
                                id: dateExampleLabel
                                elide: Text.ElideRight
                                opacity: 0.72
                                font: Kirigami.Theme.smallFont
                                textFormat: Text.PlainText
                                text: dateFormat.currentIndex >= 0 && dateFormat.currentIndex < dateFormat.model.length
                                    ? dateFormat.model[dateFormat.currentIndex].formatter(new Date())
                                    : ""
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: (exampleHoverHandler.hovered || activeFocus) && implicitWidth > width

                                HoverHandler {
                                    id: exampleHoverHandler
                                }
                            }

                            QQC2.ComboBox {
                                id: dateFormat
                                Layout.preferredWidth: appearancePage.comboBoxWidth
                                textRole: "label"
                                model: [
                                    {
                                        label: i18nc("@item:inlistbox date display option, includes e.g. day of week and month as word", "Long date"),
                                        name: "longDate",
                                        formatter(d) { return Qt.formatDate(d, Qt.locale(), Locale.LongFormat); }
                                    },
                                    {
                                        label: i18nc("@item:inlistbox date display option, e.g. all numeric", "Windows numeric date"),
                                        name: "shortDate",
                                        formatter(d) { return Qt.formatDate(d, "yyyy/M/d"); }
                                    },
                                    {
                                        label: i18nc("@item:inlistbox date display option", "Regional short date"),
                                        name: "regionalDate",
                                        formatter(d) { return Qt.locale().toString(d, DateFormat.shortDateFullYear(Qt.locale().dateFormat(Locale.ShortFormat))); }
                                    },
                                    {
                                        label: i18nc("@item:inlistbox date display option, yyyy-mm-dd", "ISO date"),
                                        name: "isoDate",
                                        formatter(d) { return Qt.formatDate(d, Qt.ISODate); }
                                    },
                                    {
                                        label: i18nc("@item:inlistbox custom date format", "Custom"),
                                        name: "custom",
                                        formatter(d) { return Qt.locale().toString(d, customDateFormat.text); }
                                    },
                                ]
                                onActivated: appearancePage.cfg_dateFormat = model[currentIndex]["name"]

                                Component.onCompleted: {
                                    const isConfiguredDateFormat = item => item["name"] === Plasmoid.configuration.dateFormat;
                                    const found = model.findIndex(isConfiguredDateFormat);
                                    currentIndex = found >= 0 ? found : 0;
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: appearancePage.cfg_dateFormat === "custom"
                            spacing: 12

                            QQC2.TextField {
                                id: customDateFormat
                                Layout.fillWidth: true
                            }

                            QQC2.Label {
                                id: docLinkLabel
                                text: i18n("<a href=\"https://doc.qt.io/qt-6/qml-qtqml-qt.html#formatDateTime-method\">Time Format Documentation</a>")
                                font: Kirigami.Theme.smallFont
                                textFormat: Text.StyledText
                                onLinkActivated: link => Qt.openUrlExternally(link)

                                HoverHandler {
                                    cursorShape: docLinkLabel.hoveredLink ? Qt.PointingHandCursor : undefined
                                }
                            }
                        }
                    }
                }

                CardDivider {}

                SettingBlock {
                    label: i18n("Show time zone:")

                    QQC2.RadioButton {
                        id: showLocalTimeZoneWhenDifferent
                        text: i18n("Only when different from local time zone")
                    }

                    QQC2.RadioButton {
                        id: showLocalTimeZone
                        text: i18n("Always")
                    }
                }

                CardDivider {}

                SettingRow {
                    label: i18n("Display time zone as:")

                    QQC2.ComboBox {
                        id: displayTimeZoneFormat
                        Layout.preferredWidth: appearancePage.comboBoxWidth
                        model: [
                            i18n("Code"),
                            i18n("City"),
                            i18n("Offset from UTC time"),
                        ]
                        onActivated: appearancePage.cfg_displayTimezoneFormat = currentIndex
                    }

                    QQC2.Button {
                        id: switchTimeZoneButton
                        visible: KConfig.KAuthorized.authorizeControlModule("kcm_clock")
                        text: i18nc("@action:button opens kcm", "Switch Time Zone…")
                        icon.name: "preferences-system-time-symbolic"
                        onClicked: KCMUtils.KCMLauncher.openSystemSettings("kcm_clock")
                    }
                }
            }

            SettingsCard {
                SettingRow {
                    label: i18nc("@label:spinbox", "Popup width:")

                    QQC2.SpinBox {
                        id: expandedWidthSpinBox
                        from: 200
                        to: 800
                        stepSize: 10
                        textFromValue: function(value, locale) {
                            return value + " px";
                        }
                        valueFromText: function(text, locale) {
                            return parseInt(text) || 200;
                        }
                    }

                    QQC2.Button {
                        text: i18n("Reset (336 px)")
                        enabled: expandedWidthSpinBox.value !== 336
                        onClicked: expandedWidthSpinBox.value = 336
                    }
                }

                CardDivider {
                    visible: notificationsRow.visible
                }

                SettingRow {
                    id: notificationsRow
                    visible: KConfig.KAuthorized.authorizeControlModule("kcm_notifications")
                    label: i18n("Notifications:")

                    QQC2.Button {
                        icon.name: "preferences-desktop-notification-bell-symbolic"
                        text: i18n("Configure System Notifications…")
                        onClicked: KCMUtils.KCMLauncher.openSystemSettings("kcm_notifications")
                    }
                }
            }

            SettingsCard {
                SettingBlock {
                    label: i18nc("@label:group", "Text display:")

                    QQC2.RadioButton {
                        id: autoFontAndSizeRadioButton
                        text: i18nc("@option:radio", "Automatic")
                    }

                    QQC2.Label {
                        text: i18nc("@label", "Text will follow the system font and expand to fill the available space.")
                        Layout.leftMargin: autoFontAndSizeRadioButton.indicator.width + autoFontAndSizeRadioButton.spacing
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.72
                        font: Kirigami.Theme.smallFont
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.RadioButton {
                            id: manualFontAndSizeRadioButton
                            Layout.fillWidth: true
                            text: i18nc("@option:radio setting for manually configuring the font settings", "Manual")
                            checked: !appearancePage.cfg_autoFontAndSize
                            onClicked: {
                                if (appearancePage.cfg_fontFamily === "") {
                                    fontDialog.fontChosen = Kirigami.Theme.defaultFont
                                }
                            }
                        }

                        QQC2.Button {
                            text: i18nc("@action:button", "Choose Style…")
                            icon.name: "settings-configure-symbolic"
                            enabled: manualFontAndSizeRadioButton.checked
                            onClicked: {
                                fontDialog.currentFont = fontDialog.fontChosen
                                fontDialog.open()
                            }
                        }
                    }

                    QQC2.Label {
                        visible: manualFontAndSizeRadioButton.checked
                        Layout.leftMargin: manualFontAndSizeRadioButton.indicator.width + manualFontAndSizeRadioButton.spacing
                        text: i18nc("@info %1 is the font size, %2 is the font family", "%1pt %2", appearancePage.cfg_fontSize, fontDialog.fontChosen.family)
                        textFormat: Text.PlainText
                        font: fontDialog.fontChosen
                    }

                    QQC2.Label {
                        visible: manualFontAndSizeRadioButton.checked
                        Layout.leftMargin: manualFontAndSizeRadioButton.indicator.width + manualFontAndSizeRadioButton.spacing
                        text: i18nc("@info", "Note: size may be reduced if the panel is not thick enough.")
                        textFormat: Text.PlainText
                        opacity: 0.72
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
        }
    }

    Platform.FontDialog {
        id: fontDialog
        title: i18nc("@title:window", "Choose a Font")
        modality: Qt.WindowModal
        parentWindow: appearancePage.Window.window

        property font fontChosen

        onAccepted: {
            fontChosen = font
        }
    }

    Component.onCompleted: {
        if (!Plasmoid.configuration.showLocalTimezone) {
            showLocalTimeZoneWhenDifferent.checked = true;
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
