// SPDX-License-Identifier: GPL-3.0-or-later
// The emoji data and copy helper are provided by Plasma's own emoji picker.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.emoji as Emoji
import "../lib" as Lib
import "../js/colorType.js" as ColorType
import "../js/controlMetrics.js" as ControlMetrics

ColumnLayout {
    id: picker
    property string mode: "emoji"
    property int emojiCategoryIndex: 0
    property int localCategoryIndex: 0
    signal picked()
    spacing: 8

    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color surfaceBase: dark ? "#1C1C1C" : ColorType.cardFill(false, false)
    readonly property color accent: ColorType.accentForSurface(
        ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor),
        surfaceBase, dark ? 4.5 : 3)
    readonly property color accentHover: ColorType.blendOver(accent, surfaceBase, 0.9)
    readonly property color accentPressed: ColorType.blendOver(accent, surfaceBase, 0.8)
    readonly property color accentForeground: ColorType.contrastingForeground(accent)

    Emoji.EmojiModel { id: emojis }
    Emoji.CategoryModelFilter {
        id: emojiFilter
        category: picker.emojiCategoryIndex > 0 && picker.emojiCategoryIndex - 1 < emojis.categories.length
            ? emojis.categories[picker.emojiCategoryIndex - 1] : "All"
        sourceModel: Emoji.SearchModelFilter {
            sourceModel: emojis
            search: searchField.text
        }
    }

    readonly property var kaomojiGroups: [
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Happy"), entries: ["(^_^)", "(＾▽＾)", "(≧▽≦)", "(✿◠‿◠)", "(´▽`ʃ♡ƪ)", "(o^▽^o)", "(⌒‿⌒)", "(•‿•)"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Sad"), entries: ["(T_T)", "(；ω；)", "(╥﹏╥)", "(｡•́︿•̀｡)", "(ಥ_ಥ)", "(╯︵╰,)"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Love"), entries: ["(♥‿♥)", "(♡˙︶˙♡)", "(´｡• ᵕ •｡`) ♡", "(づ￣ ³￣)づ", "(っ˘з(˘⌣˘ )"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Other"), entries: ["¯\\_(ツ)_/¯", "(¬_¬)", "(・_・;)", "(・∀・)", "(ง •̀_•́)ง", "(╯°□°）╯︵ ┻━┻", "ʕ•ᴥ•ʔ"]}
    ]
    readonly property var symbolGroups: [
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Punctuation"), entries: ["…","·","•","‧","«","»","‹","›","‘","’","“","”","¿","¡","※","§","¶","†","‡"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Currency"), entries: ["¥","￥","€","£","$","¢","₩","₹","₽","₿","₺","₫","₴","₱","₪","฿"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Mathematics"), entries: ["±","×","÷","≠","≈","≤","≥","∞","√","∑","∏","∫","∂","∆","∇","π","°","∠","∈","∉","⊂","∪","∩","∝","≡","∴","∵","‰"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Arrows"), entries: ["←","↑","→","↓","↔","↕","↖","↗","↘","↙","↩","↪","⇐","⇒","⇔","⟶","⟵"]},
        {name: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Other"), entries: ["©","®","™","℠","℃","℉","✓","✔","✕","✖","★","☆","♠","♣","♥","♦","♩","♪","♫","♬","○","●","□","■","△","▲","◇","◆"]}
    ]
    readonly property var groups: mode === "kaomoji" ? kaomojiGroups : symbolGroups
    readonly property var categoryLabels: mode === "emoji"
        ? [i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "All")].concat(
            emojis.categories.map(category => i18ndc("org.kde.plasma.emojier", "Emoji Category", category)))
        : [i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "All")].concat(
            (groups || []).map(group => group.name))
    readonly property int activeCategoryIndex: mode === "emoji" ? emojiCategoryIndex : localCategoryIndex

    readonly property var textEntries: {
        const available = groups || [];
        const entries = localCategoryIndex > 0
            ? (available[localCategoryIndex - 1]?.entries || [])
            : available.reduce((all, group) => all.concat(group.entries), []);
        return searchField.text ? entries.filter(entry => entry.includes(searchField.text)) : entries;
    }

    onModeChanged: {
        searchField.clear();
        emojiCategoryIndex = 0;
        localCategoryIndex = 0;
        categoryStrip.positionViewAtBeginning();
    }

    function selectCategory(index) {
        if (mode === "emoji")
            emojiCategoryIndex = index;
        else
            localCategoryIndex = index;
        categoryStrip.positionViewAtIndex(index, ListView.Contain);
    }

    function copy(value) {
        if (!value) return;
        Emoji.CopyHelper.copyTextToClipboard(value);
        picker.picked();
    }

    // WinUI search box with leading 14px find glyph, clear button, and 2px bottom accent focus bar
    QQC2.TextField {
        id: searchField
        objectName: "wmEmojiSearch"
        Layout.fillWidth: true
        Layout.minimumHeight: ControlMetrics.menuItemMinimumHeight
        Layout.preferredHeight: ControlMetrics.menuItemMinimumHeight
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        Layout.topMargin: 4
        leftPadding: searchField.LayoutMirroring.enabled
            ? (clearSearchButton.visible ? clearSearchButton.width + 6 : 10)
            : 32
        rightPadding: searchField.LayoutMirroring.enabled
            ? 32
            : (clearSearchButton.visible ? clearSearchButton.width + 6 : 10)
        topPadding: 5
        bottomPadding: 5
        placeholderText: picker.mode === "emoji"
            ? i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Search emoji")
            : i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Search")
        color: Kirigami.Theme.textColor
        placeholderTextColor: Qt.rgba(Kirigami.Theme.textColor.r,
            Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.58)
        selectByMouse: true
        Keys.onDownPressed: event => {
            const targetGrid = picker.mode === "emoji" ? emojiGrid : localGrid;
            if (targetGrid.visible && targetGrid.count > 0) {
                targetGrid.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
        }

        background: Rectangle {
            radius: ControlMetrics.controlCornerRadius
            color: picker.dark
                ? (searchField.activeFocus ? "#1F1F1F"
                    : searchField.hovered ? "#14FFFFFF" : "#0FFFFFFF")
                : (searchField.activeFocus ? "#FFFFFF"
                    : searchField.hovered ? "#CCF9F9F9" : "#B3FFFFFF")
            border.width: 1
            border.color: picker.dark ? "#18FFFFFF" : "#14000000"

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 1
                anchors.rightMargin: 1
                height: searchField.activeFocus ? 2 : 1
                radius: 1
                color: searchField.activeFocus
                    ? picker.accent
                    : (picker.dark ? "#8BFFFFFF" : "#72000000")
            }
        }

        NativeGlyph {
            anchors.left: searchField.LayoutMirroring.enabled ? undefined : parent.left
            anchors.right: searchField.LayoutMirroring.enabled ? parent.right : undefined
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            roleName: "edit-find-symbolic"
            foreground: Kirigami.Theme.textColor
            opacity: 0.72
        }

        NativeToolButton {
            id: clearSearchButton
            objectName: "wmEmojiSearchClear"
            visible: searchField.text.length > 0
            nativeRole: "window-close-symbolic"
            anchors.left: searchField.LayoutMirroring.enabled ? parent.left : undefined
            anchors.right: searchField.LayoutMirroring.enabled ? undefined : parent.right
            anchors.leftMargin: 3
            anchors.rightMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            text: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "Clear search")
            icon.width: 11
            icon.height: 11
            onClicked: {
                searchField.clear();
                searchField.forceActiveFocus();
            }
            PlasmaComponents3.ToolTip {
                text: clearSearchButton.text
                visible: clearSearchButton.hovered
            }
        }
    }

    // Horizontal scrollable Win11 category pill strip (replaces desktop QQC2.ComboBox)
    ListView {
        id: categoryStrip
        objectName: "wmEmojiCategoryStrip"
        orientation: ListView.Horizontal
        layoutDirection: Qt.application.layoutDirection
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: picker.categoryLabels

        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const rawDelta = Math.abs(event.pixelDelta.x) > 0 ? event.pixelDelta.x
                    : Math.abs(event.angleDelta.x) > 0 ? event.angleDelta.x / 2
                    : (event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2);
                if (rawDelta === 0) return;
                const maxX = Math.max(0, categoryStrip.contentWidth - categoryStrip.width);
                categoryStrip.contentX = Math.max(0, Math.min(maxX, categoryStrip.contentX - rawDelta));
                event.accepted = true;
            }
        }

        delegate: Item {
            id: categoryPill
            required property int index
            required property string modelData
            readonly property bool selected: picker.activeCategoryIndex === index
            width: Math.max(40, Math.ceil(pillLabel.implicitWidth) + 22)
            height: 28
            y: 1
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData
            Accessible.checked: selected
            Accessible.onPressAction: picker.selectCategory(index)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) picker.selectCategory(index); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) picker.selectCategory(index); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) picker.selectCategory(index); }

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: categoryPill.selected
                    ? (pillMouse.containsPress ? picker.accentPressed
                        : (pillMouse.containsMouse || categoryPill.activeFocus) ? picker.accentHover
                        : picker.accent)
                    : (picker.dark
                        ? (pillMouse.containsPress ? Qt.rgba(1, 1, 1, 0.04)
                            : (pillMouse.containsMouse || categoryPill.activeFocus) ? Qt.rgba(1, 1, 1, 0.10)
                            : Qt.rgba(1, 1, 1, 0.06))
                        : (pillMouse.containsPress ? Qt.rgba(0, 0, 0, 0.03)
                            : (pillMouse.containsMouse || categoryPill.activeFocus) ? Qt.rgba(0, 0, 0, 0.08)
                            : Qt.rgba(0, 0, 0, 0.045)))
                border.width: 1
                border.color: categoryPill.activeFocus
                    ? (categoryPill.selected ? (picker.dark ? "#FFFFFF" : "#000000") : picker.accent)
                    : categoryPill.selected ? "#14FFFFFF"
                    : (picker.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.065))
            }

            Text {
                id: pillLabel
                anchors.centerIn: parent
                text: categoryPill.modelData
                textFormat: Text.PlainText
                font.pixelSize: 12
                font.weight: categoryPill.selected ? Font.DemiBold : Font.Normal
                color: categoryPill.selected ? picker.accentForeground : Kirigami.Theme.textColor
            }

            MouseArea {
                id: pillMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: picker.selectCategory(categoryPill.index)
            }
        }
    }

    GridView {
        id: emojiGrid
        objectName: "wmEmojiGrid"
        layoutDirection: Qt.application.layoutDirection
        visible: picker.mode === "emoji"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        Layout.bottomMargin: 12
        model: emojiFilter
        clip: true
        cellWidth: width / Math.max(1, Math.floor(width / 48))
        cellHeight: 48
        reuseItems: true
        keyNavigationEnabled: true
        activeFocusOnTab: count > 0
        boundsBehavior: Flickable.StopAtBounds
        HoverHandler { id: emojiHover }
        QQC2.ScrollBar.vertical: Lib.FluentScrollBar {
            dark: picker.dark
            viewportHovered: emojiHover.hovered
            scrolling: emojiGrid.moving || emojiGrid.flicking
        }
        Kirigami.WheelHandler {
            target: emojiGrid
            filterMouseEvents: true
            blockTargetWheel: true
            keyNavigationEnabled: false
            verticalStepSize: 120
        }
        delegate: QQC2.ItemDelegate {
            id: emojiCell
            required property var model
            width: emojiGrid.cellWidth
            height: emojiGrid.cellHeight
            text: model.display
            background: Rectangle {
                radius: ControlMetrics.controlCornerRadius
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                    Kirigami.Theme.textColor.b, emojiCell.down ? 0.12
                        : emojiCell.hovered || emojiCell.activeFocus ? 0.08 : 0)
            }
            contentItem: Text {
                text: emojiCell.text
                color: Kirigami.Theme.textColor
                font.family: "emoji"
                font.pixelSize: 26
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Accessible.name: model.toolTip
            PlasmaComponents3.ToolTip {
                text: emojiCell.model.toolTip
                visible: emojiCell.hovered
            }
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            onClicked: picker.copy(text)
        }
        PlasmaComponents3.Label {
            anchors.centerIn: parent
            visible: emojiGrid.count === 0
            text: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "No matching emoji found")
            textFormat: Text.PlainText
            opacity: 0.75
        }
    }

    GridView {
        id: localGrid
        objectName: "wmSymbolGrid"
        layoutDirection: Qt.application.layoutDirection
        visible: picker.mode === "kaomoji" || picker.mode === "symbols"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        Layout.bottomMargin: 12
        model: picker.textEntries
        clip: true
        cellWidth: width / Math.max(1, Math.floor(width / (picker.mode === "kaomoji" ? 132 : 44)))
        cellHeight: picker.mode === "kaomoji" ? 44 : 40
        keyNavigationEnabled: true
        activeFocusOnTab: count > 0
        boundsBehavior: Flickable.StopAtBounds
        HoverHandler { id: localHover }
        QQC2.ScrollBar.vertical: Lib.FluentScrollBar {
            dark: picker.dark
            viewportHovered: localHover.hovered
            scrolling: localGrid.moving || localGrid.flicking
        }
        Kirigami.WheelHandler {
            target: localGrid
            filterMouseEvents: true
            blockTargetWheel: true
            keyNavigationEnabled: false
            verticalStepSize: 120
        }
        delegate: QQC2.ItemDelegate {
            id: textCell
            required property string modelData
            width: localGrid.cellWidth
            height: localGrid.cellHeight
            text: modelData
            background: Rectangle {
                radius: ControlMetrics.controlCornerRadius
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                    Kirigami.Theme.textColor.b, textCell.down ? 0.12
                        : textCell.hovered || textCell.activeFocus ? 0.08 : 0)
            }
            contentItem: Text {
                text: textCell.text
                color: Kirigami.Theme.textColor
                font.pixelSize: picker.mode === "kaomoji" ? 14 : 21
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) picker.copy(text); }
            onClicked: picker.copy(text)
        }
        PlasmaComponents3.Label {
            anchors.centerIn: parent
            visible: localGrid.count === 0
            text: i18nd("plasma_applet_org.kde.windowsmodern.systemtray", "No results")
            textFormat: Text.PlainText
            opacity: 0.75
        }
    }
}
