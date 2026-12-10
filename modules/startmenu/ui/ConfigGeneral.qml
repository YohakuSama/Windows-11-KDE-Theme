/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef
 *
 *   Start menu configuration UI.
 *   Follows the Start.Next.Menu pattern: FormData.label directly on
 *   controls, not wrapped in Item.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes
import org.kde.plasma.private.kicker 0.1 as Kicker
import "components"
import "code/footerLocations.js" as Locations

KCM.SimpleKCM {
    id: configGeneral

    property string cfg_icon: Plasmoid.configuration.icon
    property bool cfg_useCustomButtonImage: Plasmoid.configuration.useCustomButtonImage
    property string cfg_customButtonImage: Plasmoid.configuration.customButtonImage
    // Keep the persisted 0/2/3 values; legacy 1 maps to centered at panel.
    property int cfg_displayPosition: Plasmoid.configuration.displayPosition
    property alias cfg_showRightColumn: showRightColumn.checked
    property alias cfg_showShutdownButton: showShutdownButton.checked
    property alias cfg_showSleepButton: showSleepButton.checked
    property alias cfg_showRestartButton: showRestartButton.checked
    property var cfg_rightColumnItems: Locations.normalize(Plasmoid.configuration.rightColumnItems)
    property alias cfg_allAppsSortMode: allAppsSortMode.currentIndex
    property alias cfg_menuTranslucency: menuTranslucency.currentIndex
    property alias cfg_startMenuSize: startMenuSize.currentIndex
    property alias cfg_showPinnedSection: pinnedSection.checked
    property alias cfg_showAllPinned: showAllPinned.checked
    property alias cfg_showRecentSection: recentSection.checked
    property alias cfg_showAllSection: allSection.checked
    property alias cfg_hideAccountIdentity: hideAccountIdentity.checked
    property alias cfg_allAppsViewMode: allAppsViewMode.currentIndex
    property alias cfg_showRecentApps: recentApps.checked
    property alias cfg_showRecentDocs: recentDocs.checked
    property alias cfg_showSearchSuggestions: searchSuggestions.checked
    property alias cfg_showSearchQuickSearches: searchQuickSearches.checked
    property alias cfg_showSearchTopApps: searchTopApps.checked

    readonly property bool usingDefaultStartLogo: !cfg_useCustomButtonImage && cfg_icon === "start-here"

    Kicker.ProcessRunner {
        id: menuEditorRunner
    }

    Kirigami.FormLayout {
        anchors.left: parent.left
        anchors.right: parent.right

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Appearance & Layout")
        }

        // ── Icon ───────────────────────────────────────────────────────
        Button {
            id: iconButton

            Kirigami.FormData.label: i18n("Icon:")

            implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.smallSpacing * 2
            implicitHeight: Kirigami.Units.iconSizes.large + Kirigami.Units.smallSpacing * 2

            checkable: true
            checked: false

            onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

            StartLogoIcon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.medium
                height: width
                visible: configGeneral.usingDefaultStartLogo
            }

            Kirigami.Icon {
                id: previewFrame
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.large
                height: width
                visible: !configGeneral.usingDefaultStartLogo
                source: configGeneral.cfg_useCustomButtonImage
                        ? configGeneral.cfg_customButtonImage
                        : configGeneral.cfg_icon
            }

            Menu {
                id: iconMenu
                y: parent.height

                onClosed: iconButton.checked = false

                MenuItem {
                    text: i18nc("@item:inmenu Open icon chooser dialog", "Choose…")
                    icon.name: "document-open-folder"
                    onClicked: iconDialog.open()
                }
                MenuItem {
                    text: i18nc("@item:inmenu Reset icon to default", "Clear Icon")
                    icon.name: "edit-clear"
                    onClicked: {
                        configGeneral.cfg_icon = "start-here"
                        configGeneral.cfg_useCustomButtonImage = false
                    }
                }
            }

            KIconThemes.IconDialog {
                id: iconDialog

                function setCustomButtonImage(image) {
                    configGeneral.cfg_customButtonImage = image
                        || configGeneral.cfg_icon
                        || "start-here"
                    configGeneral.cfg_useCustomButtonImage = true
                }

                onIconNameChanged: setCustomButtonImage(iconName)
            }
        }

        ComboBox {
            Kirigami.FormData.label: i18n("Menu position:")
            id: displayPosition
            model: [
                i18n("Follow Start button"),
                i18n("Center at panel"),
                i18n("Left at panel"),
            ]
            currentIndex: configGeneral.cfg_displayPosition === 3 ? 2
                        : configGeneral.cfg_displayPosition === 1
                          || configGeneral.cfg_displayPosition === 2 ? 1 : 0
            onActivated: function(index) {
                configGeneral.cfg_displayPosition = index === 2 ? 3 : index === 1 ? 2 : 0;
            }
        }

        ComboBox {
            id: startMenuSize
            Kirigami.FormData.label: i18n("Start menu size:")
            model: [i18n("Automatic"), i18n("Small"), i18n("Large")]
        }

        ComboBox {
            Kirigami.FormData.label: i18n("Menu translucency:")
            id: menuTranslucency
            model: [
                i18n("Follow desktop theme"),
                i18n("Translucent"),
                i18n("Opaque")
            ]
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Home & All Apps")
        }

        CheckBox {
            id: pinnedSection
            Kirigami.FormData.label: i18n("Pinned apps:")
            text: i18n("Show pinned section")
        }

        CheckBox {
            id: showAllPinned
            enabled: pinnedSection.checked
            leftPadding: mirrored ? 0 : (pinnedSection.indicator.width + pinnedSection.spacing)
            rightPadding: mirrored ? (pinnedSection.indicator.width + pinnedSection.spacing) : 0
            text: i18n("Expand all pinned apps by default")
        }

        CheckBox {
            id: recentSection
            Kirigami.FormData.label: i18n("Recommendations:")
            text: i18n("Show recent section")
        }

        CheckBox {
            id: recentApps
            enabled: recentSection.checked
            leftPadding: mirrored ? 0 : (recentSection.indicator.width + recentSection.spacing)
            rightPadding: mirrored ? (recentSection.indicator.width + recentSection.spacing) : 0
            text: i18n("Show recent applications")
        }

        CheckBox {
            id: recentDocs
            enabled: recentSection.checked
            leftPadding: mirrored ? 0 : (recentSection.indicator.width + recentSection.spacing)
            rightPadding: mirrored ? (recentSection.indicator.width + recentSection.spacing) : 0
            text: i18n("Show recent files")
        }

        CheckBox {
            id: allSection
            Kirigami.FormData.label: i18n("All apps:")
            text: i18n("Show all apps section")
        }

        ComboBox {
            id: allAppsViewMode
            Kirigami.FormData.label: i18n("All apps view:")
            model: [i18n("List"), i18n("Grid"), i18n("Category")]
            enabled: allSection.checked
        }

        ComboBox {
            Kirigami.FormData.label: i18n("All apps sort:")
            id: allAppsSortMode
            enabled: allSection.checked
            model: [
                i18n("Name (A-Z)"),
                i18n("Name (Z-A)"),
                i18n("Newest first"),
                i18n("Oldest first"),
                i18n("Category")
            ]
        }

        Button {
            Kirigami.FormData.label: i18n("Application catalog:")
            icon.name: "kmenuedit-symbolic"
            text: i18n("Edit Applications…")
            onClicked: menuEditorRunner.runMenuEditor()
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Footer & Power")
        }

        CheckBox {
            id: hideAccountIdentity
            Kirigami.FormData.label: i18n("Account:")
            text: i18n("Hide your name and profile picture on Start")
        }

        CheckBox {
            id: showShutdownButton
            Kirigami.FormData.label: i18n("Power menu:")
            text: i18n("Show power button")
        }

        CheckBox {
            id: showSleepButton
            enabled: showShutdownButton.checked
            leftPadding: mirrored ? 0 : (showShutdownButton.indicator.width + showShutdownButton.spacing)
            rightPadding: mirrored ? (showShutdownButton.indicator.width + showShutdownButton.spacing) : 0
            text: i18n("Show Sleep option")
        }

        CheckBox {
            id: showRestartButton
            enabled: showShutdownButton.checked
            leftPadding: mirrored ? 0 : (showShutdownButton.indicator.width + showShutdownButton.spacing)
            rightPadding: mirrored ? (showShutdownButton.indicator.width + showShutdownButton.spacing) : 0
            text: i18n("Show Restart option")
        }

        CheckBox {
            id: showRightColumn
            Kirigami.FormData.label: i18n("Folder shortcuts:")
            text: i18n("Show folder shortcuts in footer")
        }

        ColumnLayout {
            enabled: showRightColumn.checked
            spacing: 0
            Repeater {
                model: Locations.locations(i18n)
                delegate: CheckBox {
                    required property var modelData
                    leftPadding: mirrored ? 0 : (showRightColumn.indicator.width + showRightColumn.spacing)
                    rightPadding: mirrored ? (showRightColumn.indicator.width + showRightColumn.spacing) : 0
                    text: modelData.text
                    checked: configGeneral.cfg_rightColumnItems.indexOf(modelData.key) >= 0
                    onToggled: configGeneral.cfg_rightColumnItems =
                        Locations.toggle(configGeneral.cfg_rightColumnItems, modelData.key, checked)
                }
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Search")
        }

        CheckBox {
            id: searchSuggestions
            Kirigami.FormData.label: i18n("Search home:")
            text: i18n("Show suggested items in Search")
        }

        CheckBox {
            id: searchQuickSearches
            text: i18n("Show quick searches")
        }

        CheckBox {
            id: searchTopApps
            text: i18n("Show top apps in Search")
        }

        Button {
            Kirigami.FormData.label: i18n("Search providers:")
            icon.name: "configure"
            text: i18n("Configure Search Plugins…")
            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_plasmasearch")
        }
    }
}
