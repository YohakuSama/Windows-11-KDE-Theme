/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2019-2020 Konrad Materka <materka@gmail.com>
    SPDX-FileCopyrightText: 2022 ivan (@ratijas) tkachenko <me@ratijas.tk>
    SPDX-FileCopyrightText: 2025 Kristen McWilliam <kristen@kde.org>
    SPDX-FileCopyrightText: 2025 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2026 Nathaniel Krebs <areyoufeelingitnowmrkrebs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.kquickcontrols as KQC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

// qmllint disable unqualified
KCMUtils.ScrollViewKCM {
    id: iconsPage

    signal configurationChanged
    property bool unsavedChanges: !(changedVisibility.size === 0 && changedShortcuts.size === 0)

    property bool cfg_scaleIconsToFit
    property int cfg_iconSpacing
    property bool cfg_showBatteryPercentage
    property bool cfg_reverseIconOrder
    property bool cfg_showAllItems
    property int cfg_scale: 100
    property bool cfg_pin: false
    property bool cfg_showAirplane: true
    property bool cfg_showBatterySaver: true
    property bool cfg_showNightLight: true
    property bool cfg_showColorScheme: true
    property bool cfg_showMicMute: true
    property bool cfg_showHotspot: true
    property list<string> cfg_shownItems: []
    property list<string> cfg_hiddenItems: []
    property list<string> cfg_extraItems: []
    property list<string> cfg_disabledStatusNotifiers: []

    // We can share one combobox model across all delegates, they all have the same options
    readonly property var comboBoxModel: {
        const autoElement = {
            "value": "auto",
            "text": i18nc("@item:inlistbox Show this System Tray item when relevant", "Show when relevant")
        };
        const shownElement = {
            "value": "shown",
            "text": i18nc("@item:inlistbox Always show this System Tray item", "Always show")
        };
        const hiddenElement = {
            "value": "hidden",
            "text": i18nc("@item:inlistbox Show this System Tray item only in the expanded popup", "Show only in popup")
        };
        const disabledElement = {
            "value": "disabled",
            "text": i18nc("@item:inlistbox Never show this System Tray item; disable it", "Never show (disabled)")
        };

        return cfg_showAllItems ? [autoElement, disabledElement] : [autoElement, shownElement, hiddenElement, disabledElement];
    }

    readonly property var changedShortcuts: new Map()
    readonly property var changedVisibility: new Map()

    function saveConfig() {
        for (const [key, value] of changedVisibility.entries()) {
            updateVisibility(key, value);
        }
        for (const [key, value] of changedShortcuts.entries()) {
            key.globalShortcut = value;
        }
        changedShortcuts.clear();
        changedVisibility.clear();
        cfg_shownItemsChanged();
        cfg_hiddenItemsChanged();
        cfg_extraItemsChanged();
        cfg_disabledStatusNotifiersChanged();
        changedShortcutsChanged();
        changedVisibilityChanged();
    }

    function updateVisibility(itemId: string, visibility: string): void {
        const shownIndex = cfg_shownItems.indexOf(itemId);
        const hiddenIndex = cfg_hiddenItems.indexOf(itemId);
        const extraIndex = cfg_extraItems.indexOf(itemId);
        const disabledSniIndex = cfg_disabledStatusNotifiers.indexOf(itemId);

        if (shownIndex > -1) {
            cfg_shownItems.splice(shownIndex, 1);
        }
        if (hiddenIndex > -1) {
            cfg_hiddenItems.splice(hiddenIndex, 1);
        }
        if (extraIndex > -1) {
            cfg_extraItems.splice(extraIndex, 1);
        }
        if (disabledSniIndex > -1) {
            cfg_disabledStatusNotifiers.splice(disabledSniIndex, 1);
        }

        switch (visibility) {
        case "auto":
        case "auto-sni":
            cfg_extraItems.push(itemId);
            break;
        case "shown":
            cfg_extraItems.push(itemId);
        /* fallthrough*/
        case "shown-sni":
            cfg_shownItems.push(itemId);
            break;
        case "hidden":
            cfg_extraItems.push(itemId);
        /* fallthrough */
        case "hidden-sni":
            cfg_hiddenItems.push(itemId);
            break;
        case "disabled-sni":
            cfg_disabledStatusNotifiers.push(itemId);
            break;
        }
    }

    function categoryName(category) {
        switch (category) {
        case "ApplicationStatus":
            return i18n("Application Status");
        case "Communications":
            return i18n("Communications");
        case "SystemServices":
            return i18n("System Services");
        case "Hardware":
            return i18n("Hardware Control");
        case "UnknownCategory":
        default:
            return i18n("Miscellaneous");
        }
    }

    Connections {
        target: Plasmoid.configSystemTrayModel
        function onRowsRemoved() {
            let idsToRemove = [...iconsPage.changedVisibility.keys()];
            for (let i = 0; i < Plasmoid.configSystemTrayModel.rowCount() && idsToRemove.length > 0; ++i) {
                let itemId = Plasmoid.configSystemTrayModel.index(i, 0).data(Qt.UserRole + 2);
                idsToRemove = idsToRemove.filter(id => id !== itemId);
            }
            idsToRemove.forEach(id => {
                iconsPage.changedVisibility.delete(id);
            });
            if (idsToRemove.length > 0) {
                iconsPage.changedVisibilityChanged();
            }
        }
    }

    header: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            id: disablingSniMessage
            property string appName

            function showWithAppName(appName: string) {
                disablingSniMessage.appName = appName;
                visible = true;
            }

            Layout.fillWidth: true
            type: Kirigami.MessageType.Warning
            text: xi18nc("@info:usagetip", "Look for a setting in <application>%1</application> to disable its tray icon before doing it here. Some apps’ tray icons were not designed to be disabled, and using this setting may cause them to behave unexpectedly.<nl/><nl/>Use this setting at your own risk, and do not report issues to KDE or the app’s author.", appName)
            actions: [
                Kirigami.Action {
                    text: i18nc("@action:button", "I understand the risks")
                    onTriggered: disablingSniMessage.visible = false
                }
            ]
        }

        Kirigami.InlineMessage {
            id: disablingKlipperMessage

            visible: iconsPage.changedVisibility.get("org.kde.plasma.clipboard") === "disabled"
            Layout.fillWidth: true
            type: Kirigami.MessageType.Warning
            text: xi18nc("@info:usagetip", "Disabling the clipboard is not recommended, as it will cause copied data to be lost when the application it was copied from is closed.<nl/><nl/>Only do this if you’ve manually added a standalone Clipboard widget somewhere else, or are using a 3rd-party clipboard manager. Also, instead consider configuring the clipboard to not save history, or to only remember one item at a time.")
        }

        QQC2.TabBar {
            id: sectionTabs
            Layout.fillWidth: true
            currentIndex: 0

            QQC2.TabButton {
                text: i18n("Tray Icons")
                icon.name: "view-list-icons-symbolic"
            }
            QQC2.TabButton {
                text: i18n("Panel & Flyouts")
                icon.name: "configure-symbolic"
            }
        }
    }

    view: ListView {
        id: itemsList
        visible: sectionTabs.currentIndex === 0

        property real keySequenceColumnWidth: Kirigami.Units.gridUnit * 6
        readonly property int iconSize: Kirigami.Units.iconSizes.smallMedium

        clip: true

        model: KItemModels.KSortFilterProxyModel {
            id: sortFilterProxyModel
            filterCaseSensitivity: Qt.CaseInsensitive
            Component.onCompleted: sourceModel = Plasmoid.configSystemTrayModel
        }
        reuseItems: true

        headerPositioning: ListView.OverlayHeader
        header: ColumnLayout {
            width: itemsList.width
            spacing: 0

            Kirigami.InlineViewHeader {
                Layout.fillWidth: true
                text: i18nc("@title:column", "Entries")
                actions: [
                    Kirigami.Action {
                        id: showAllCheckBox
                        text: i18nc("@option:check, This is referring to system tray entries", "Always show all")
                        onToggled: iconsPage.cfg_showAllItems = checked
                        checked: iconsPage.cfg_showAllItems
                        displayComponent: QQC2.CheckBox {
                            horizontalPadding: Kirigami.Units.largeSpacing
                            text: showAllCheckBox.text
                            checked: showAllCheckBox.checked
                            onToggled: showAllCheckBox.toggle()
                        }
                    },
                    Kirigami.Action {
                        id: searchAction
                        property string searchText: ""
                        displayComponent: Kirigami.SearchField {
                            placeholderText: i18n("Filter tray items…")
                            onTextChanged: {
                                itemsList.currentIndex = -1
                                sortFilterProxyModel.filterString = text
                            }
                        }
                    }
                ]
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: columnHeaderRow.implicitHeight + Kirigami.Units.smallSpacing * 2
                color: Kirigami.Theme.alternateBackgroundColor

                RowLayout {
                    id: columnHeaderRow
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.largeSpacing
                    anchors.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.smallSpacing

                    QQC2.Label {
                        Layout.fillWidth: true
                        text: i18n("Item")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.72
                        textFormat: Text.PlainText
                    }
                    QQC2.Label {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 8.5
                        text: i18n("Visibility")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.72
                        textFormat: Text.PlainText
                    }
                    QQC2.Label {
                        Layout.preferredWidth: itemsList.keySequenceColumnWidth
                        text: i18n("Shortcut")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.72
                        textFormat: Text.PlainText
                    }
                    QQC2.Label {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                        horizontalAlignment: Text.AlignHCenter
                        text: i18n("Options")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.72
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        section {
            property: "category"
            delegate: Kirigami.ListSectionHeader {
                required property string section

                text: iconsPage.categoryName(section)
                width: itemsList.width
            }
        }

        delegate: TrayItemDelegate {}
    }

    QQC2.ScrollView {
        id: panelSettingsScroll
        anchors.fill: parent
        visible: sectionTabs.currentIndex === 1
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: panelSettingsScroll.availableWidth
            spacing: 0

            ColumnLayout {
                id: formLayout
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Layout.maximumWidth: 680
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 12
                Layout.bottomMargin: 20
                spacing: 10

                readonly property int maxComboboxWidth: Math.max(
                    210, sizeChooser.implicitWidth, spacingChooser.implicitWidth, layoutChooser.implicitWidth)

                SectionHeader {
                    text: i18n("Panel Icons")
                }

                SettingsCard {
                    SettingRow {
                        label: i18nc("@label:listbox Whether the system tray icons in the Panel always stay small or scale with the Panel's size", "Panel icon size:")

                        QQC2.ComboBox {
                            id: sizeChooser

                            readonly property string scaleString: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                ? i18nc("@item:inlistbox Icon size", "Scale with Panel height")
                                : i18nc("@item:inlistbox Icon size", "Scale with Panel width")

                            Layout.preferredWidth: formLayout.maxComboboxWidth
                            model: [
                                {
                                    "label": i18nc("@item:inlistbox Icon size", "Windows default (16 px)"),
                                    "size": "small"
                                },
                                {
                                    "label": scaleString,
                                    "size": "scale"
                                }
                            ]
                            textRole: "label"
                            currentIndex: iconsPage.cfg_scaleIconsToFit ? 1 : 0
                            onActivated: {
                                iconsPage.cfg_scaleIconsToFit = model[currentIndex]["size"] == "scale";
                            }
                        }
                    }

                    CardDivider {}

                    SettingRow {
                        label: i18nc("@label:listbox The spacing between system tray icons in the Panel", "Spacing:")
                        subtitle: Kirigami.Settings.tabletMode
                            ? i18nc("@info:usagetip under a combobox when Touch Mode is on", "Automatically set to Large when in Touch Mode")
                            : ""

                        QQC2.ComboBox {
                            id: spacingChooser
                            Layout.preferredWidth: formLayout.maxComboboxWidth
                            model: [
                                {
                                    "label": i18nc("@item:inlistbox Icon spacing", "Small"),
                                    "spacing": 1
                                },
                                {
                                    "label": i18nc("@item:inlistbox Icon spacing", "Windows default"),
                                    "spacing": 2
                                },
                                {
                                    "label": i18nc("@item:inlistbox Icon spacing", "Large"),
                                    "spacing": 6
                                }
                            ]
                            textRole: "label"
                            currentIndex: switch (iconsPage.cfg_iconSpacing) {
                                case 1: return 0;
                                case 2: return 1;
                                case 6: return 2;
                                default: return 1;
                            }
                            onActivated: {
                                iconsPage.cfg_iconSpacing = model[currentIndex]["spacing"];
                            }
                        }
                    }

                    CardDivider {}

                    SettingRow {
                        label: i18n("Icon order:")

                        QQC2.ComboBox {
                            id: layoutChooser
                            Layout.preferredWidth: formLayout.maxComboboxWidth
                            textRole: "text"
                            valueRole: "value"

                            readonly property bool isVertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

                            model: isVertical
                                ? [
                                    { "text": i18n("Standard (overflow arrow at top)"), "value": false },
                                    { "text": i18n("Reversed (overflow arrow at bottom)"), "value": true }
                                ]
                                : [
                                    { "text": i18n("Standard (overflow arrow on left)"), "value": false },
                                    { "text": i18n("Reversed (overflow arrow on right)"), "value": true }
                                ]

                            currentIndex: iconsPage.cfg_reverseIconOrder ? 1 : 0
                            onActivated: iconsPage.cfg_reverseIconOrder = currentValue
                        }
                    }

                    CardDivider {}

                    SettingRow {
                        label: i18n("Status indicators:")

                        QQC2.CheckBox {
                            text: i18n("Show battery percentage")
                            checked: iconsPage.cfg_showBatteryPercentage
                            onToggled: iconsPage.cfg_showBatteryPercentage = checked
                        }
                    }
                }

                SectionHeader {
                    text: i18n("Quick Settings & Flyouts")
                }

                SettingsCard {
                    SettingRow {
                        label: i18n("Flyout UI scale:")

                        QQC2.SpinBox {
                            id: flyoutScaleSpin
                            from: 80
                            to: 150
                            stepSize: 5
                            value: iconsPage.cfg_scale
                            textFromValue: (val, loc) => val + "%"
                            valueFromText: (txt, loc) => Math.max(80, Math.min(150, parseInt(txt) || 100))
                            onValueModified: iconsPage.cfg_scale = value
                        }

                        QQC2.Button {
                            text: i18n("Reset (100%)")
                            enabled: iconsPage.cfg_scale !== 100
                            onClicked: iconsPage.cfg_scale = 100
                        }
                    }

                    CardDivider {}

                    SettingRow {
                        label: i18n("Popup behavior:")

                        QQC2.CheckBox {
                            text: i18n("Keep Quick Settings open when clicking outside")
                            checked: iconsPage.cfg_pin
                            onToggled: iconsPage.cfg_pin = checked
                        }
                    }

                    CardDivider {}

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: tilesBlockCol.implicitHeight + 24

                        ColumnLayout {
                            id: tilesBlockCol
                            anchors {
                                fill: parent
                                leftMargin: 16
                                rightMargin: 16
                                topMargin: 12
                                bottomMargin: 12
                            }
                            spacing: 10

                            QQC2.Label {
                                Layout.fillWidth: true
                                text: i18n("Quick settings tiles:").replace(/[:：]\s*$/, "")
                                textFormat: Text.PlainText
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 3
                                columnSpacing: 16
                                rowSpacing: 6

                                QQC2.CheckBox {
                                    text: i18n("Airplane mode")
                                    checked: iconsPage.cfg_showAirplane
                                    onToggled: iconsPage.cfg_showAirplane = checked
                                }

                                QQC2.CheckBox {
                                    text: i18n("Energy saver")
                                    checked: iconsPage.cfg_showBatterySaver
                                    onToggled: iconsPage.cfg_showBatterySaver = checked
                                }

                                QQC2.CheckBox {
                                    text: i18n("Night Light")
                                    checked: iconsPage.cfg_showNightLight
                                    onToggled: iconsPage.cfg_showNightLight = checked
                                }

                                QQC2.CheckBox {
                                    text: i18n("Dark Mode")
                                    checked: iconsPage.cfg_showColorScheme
                                    onToggled: iconsPage.cfg_showColorScheme = checked
                                }

                                QQC2.CheckBox {
                                    text: i18n("Microphone")
                                    checked: iconsPage.cfg_showMicMute
                                    onToggled: iconsPage.cfg_showMicMute = checked
                                }

                                QQC2.CheckBox {
                                    text: i18n("Hotspot")
                                    checked: iconsPage.cfg_showHotspot
                                    onToggled: iconsPage.cfg_showHotspot = checked
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Re-add separator line between footer and list view
    extraFooterTopPadding: true

    component SectionHeader: QQC2.Label {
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

    component CardDivider: Rectangle {
        readonly property bool darkSurface: Kirigami.Theme.backgroundColor.hslLightness < 0.5
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, darkSurface ? 0.07 : 0.075)
    }

    component SettingRow: Item {
        id: rowRoot
        property string label: ""
        property string subtitle: ""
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

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                QQC2.Label {
                    Layout.fillWidth: true
                    text: rowRoot.label.replace(/[:：]\s*$/, "")
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                }

                QQC2.Label {
                    visible: rowRoot.subtitle.length > 0
                    Layout.fillWidth: true
                    text: rowRoot.subtitle
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.WordWrap
                }
            }

            RowLayout {
                id: rowControls
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: 8
            }
        }
    }

    /*!
    * Delegate representing each system tray item.
    */
    component TrayItemDelegate: QQC2.ItemDelegate {
        id: listItem

        required property var applet
        required property var decoration
        required property string displayText
        required property int index
        required property string itemId
        required property string itemType

        width: itemsList.width
        topPadding: 6
        bottomPadding: 6

        Kirigami.Theme.useAlternateBackgroundColor: true

        highlighted: false
        hoverEnabled: true
        down: false

        readonly property bool isPlasmoid: itemType === "Plasmoid"

        contentItem: FocusScope {
            implicitHeight: childrenRect.height

            onActiveFocusChanged: if (activeFocus) {
                listItem.ListView.view.positionViewAtIndex(listItem.index, ListView.Contain);
            }

            RowLayout {
                width: parent.width
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    implicitWidth: itemsList.iconSize
                    implicitHeight: itemsList.iconSize
                    source: listItem.decoration
                    animated: false
                }

                QQC2.Label {
                    id: nameLabel
                    Layout.fillWidth: true
                    maximumLineCount: 1
                    text: listItem.displayText
                    textFormat: Text.PlainText
                    elide: Text.ElideRight

                    QQC2.ToolTip {
                        visible: listItem.hovered && nameLabel.truncated
                        text: nameLabel.text
                    }
                }

                QQC2.ComboBox {
                    id: visibilityComboBox

                    readonly property bool fixedCore: listItem.isPlasmoid && [
                        "org.kde.plasma.networkmanagement", "org.kde.plasma.volume",
                        "org.kde.plasma.battery"
                    ].includes(listItem.itemId)
                    readonly property string currentVisibility: iconsPage.changedVisibility.has(listItem.itemId) ? iconsPage.changedVisibility.get(listItem.itemId).replace("-sni", "") : originalVisibility
                    readonly property string originalVisibility: {
                        if (fixedCore) {
                            return "shown";
                        }
                        if (iconsPage.cfg_showAllItems || iconsPage.cfg_shownItems.indexOf(listItem.itemId) !== -1) {
                            return "shown";
                        } else if (iconsPage.cfg_hiddenItems.indexOf(listItem.itemId) !== -1) {
                            return "hidden";
                        } else if ((listItem.isPlasmoid && iconsPage.cfg_extraItems.indexOf(listItem.itemId) === -1) || (!listItem.isPlasmoid && iconsPage.cfg_disabledStatusNotifiers.indexOf(listItem.itemId) > -1)) {
                            return "disabled";
                        } else {
                            return "auto";
                        }
                    }

                    implicitContentWidthPolicy: QQC2.ComboBox.WidestText

                    enabled: !fixedCore && !iconsPage.cfg_showAllItems && listItem.itemId
                    textRole: "text"
                    valueRole: "value"

                    QQC2.ToolTip {
                        visible: fixedCore && fixedCoreHover.hovered
                        text: i18n("Network, volume, and battery are always grouped in the Quick Settings status pill")
                    }
                    HoverHandler {
                        id: fixedCoreHover
                        enabled: visibilityComboBox.fixedCore
                    }

                    currentIndex: {
                        for (let i = 0; i < model.length; i++) {
                            if (model[i].value === currentVisibility) {
                                return i;
                            }
                        }

                        return 0;
                    }
                    model: iconsPage.comboBoxModel

                    onActivated: {
                        if (currentValue !== originalVisibility) {
                            if (currentValue === "disabled" && !listItem.isPlasmoid) {
                                disablingSniMessage.showWithAppName(nameLabel.text);
                            }
                            iconsPage.changedVisibility.set(listItem.itemId, currentValue + (listItem.isPlasmoid ? "" : "-sni"));
                        } else {
                            iconsPage.changedVisibility.delete(listItem.itemId);
                        }
                        iconsPage.changedVisibilityChanged();
                    }
                }

                KQC.KeySequenceItem {
                    id: keySequenceItem
                    Layout.minimumWidth: itemsList.keySequenceColumnWidth
                    Layout.preferredWidth: itemsList.keySequenceColumnWidth

                    function updateColumnWidth() {
                        itemsList.keySequenceColumnWidth = Math.max(implicitWidth, itemsList.keySequenceColumnWidth);
                    }

                    Component.onCompleted: Qt.callLater(updateColumnWidth)

                    visible: listItem.isPlasmoid
                    enabled: visibilityComboBox.currentValue !== "disabled"
                    readonly property string originalKeySequence: listItem.applet ? listItem.applet.plasmoid.globalShortcut : ""
                    keySequence: iconsPage.changedShortcuts.has(listItem.applet?.plasmoid) ? iconsPage.changedShortcuts.get(listItem.applet?.plasmoid) : originalKeySequence

                    onCaptureFinished: {
                        if (listItem.applet) {
                            if (keySequence !== listItem.applet.plasmoid.globalShortcut) {
                                iconsPage.changedShortcuts.set(listItem.applet.plasmoid, keySequence.toString());
                            } else {
                                iconsPage.changedShortcuts.delete(listItem.applet.plasmoid);
                            }
                            iconsPage.changedShortcutsChanged();

                            updateColumnWidth()
                        }
                    }
                }
                Item {
                    Layout.minimumWidth: itemsList.keySequenceColumnWidth
                    Layout.maximumWidth: itemsList.keySequenceColumnWidth
                    visible: !keySequenceItem.visible
                }

                QQC2.Button {
                    readonly property QtObject configureAction: (listItem.applet && listItem.applet.plasmoid.internalAction("configure")) || null

                    Accessible.name: configureAction ? configureAction.text : ""
                    icon.name: "configure-symbolic"
                    enabled: configureAction && configureAction.visible && configureAction.enabled
                    opacity: enabled ? 1 : 0
                    onClicked: configureAction.trigger()

                    QQC2.ToolTip {
                        text: parent.Accessible.name.replace(/&(?=\S)/g, "")
                    }
                }
            }
        }
    }
}
// qmllint enable unqualified
