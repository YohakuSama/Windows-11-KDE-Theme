// SPDX-License-Identifier: GPL-3.0-or-later
// Use the real Klipper history; moveToTop preserves the complete MIME payload.
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.private.clipboard as Clipboard
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../lib" as Lib
import "../js/colorType.js" as ColorType
import "../js/controlMetrics.js" as ControlMetrics
import "../js/trayMetrics.js" as TrayMetrics

ColumnLayout {
    id: page
    spacing: 0
    property Component footer: null
    signal back()
    signal itemSelected()
    signal closeRequested()
    property string activeTab: "clipboard"
    property alias tab: page.activeTab
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color accent: ColorType.accentForSurface(
        ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor),
        Qt.color(ColorType.cardFill(dark, false)), 4.5)
    property bool emojiPickerEnabled: true
    property bool emojiPickerLoaded: activeTab !== "clipboard"
    readonly property bool emojiTabsAvailable: emojiPickerEnabled && picker.status !== Loader.Error
    onActiveTabChanged: {
        if (activeTab !== "clipboard" && emojiPickerEnabled)
            emojiPickerLoaded = true;
    }
    onEmojiPickerEnabledChanged: {
        if (!emojiPickerEnabled) {
            emojiPickerLoaded = false;
            if (activeTab !== "clipboard")
                activeTab = "clipboard";
        }
    }

    // The default is the real shared Klipper history. Tests can substitute
    // an isolated model and controller without altering the user's history.
    property Component historySource: Component { Clipboard.HistoryModel {} }
    readonly property var historyModel: historyLoader.item
    property var historyController: historyModel
    readonly property int historyCount: historyModel ? historyModel.count : 0

    Keys.onEscapePressed: page.closeRequested()
    Loader {
        id: historyLoader
        visible: false
        sourceComponent: page.historySource
    }

    // Compact 42px Windows 11 26H2 top bar: tab strip + trailing close button
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        Layout.rightMargin: 8
        Layout.topMargin: 4
        Layout.preferredHeight: 42
        Layout.minimumHeight: 42
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            Repeater {
                model: page.emojiTabsAvailable ? [
                    {key: "clipboard", label: i18n("Clipboard"), icon: "edit-paste-symbolic", glyph: ""},
                    {key: "emoji", label: i18n("Emoji"), icon: "preferences-desktop-emoticons-symbolic", glyph: ""},
                    {key: "kaomoji", label: i18n("Kaomoji"), icon: "", glyph: ";-)"},
                    {key: "symbols", label: i18n("Symbols"), icon: "", glyph: "Ω+"}
                ] : [
                    {key: "clipboard", label: i18n("Clipboard"), icon: "edit-paste-symbolic", glyph: ""}
                ]

                delegate: QQC2.ToolButton {
                    id: tabButton
                    required property var modelData
                    readonly property bool selected: page.activeTab === modelData.key
                    Layout.fillWidth: page.emojiTabsAvailable
                    Layout.preferredWidth: page.emojiTabsAvailable ? -1 : 40
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter
                    padding: 0
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 0
                    rightPadding: 0
                    text: modelData.label
                    Accessible.name: text
                    onClicked: page.activeTab = modelData.key

                    contentItem: Item {
                        NativeGlyph {
                            id: tabGlyph
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            visible: tabButton.modelData.glyph === "" && nativeSource.length > 0
                            roleName: tabButton.modelData.icon
                            foreground: tabButton.selected ? page.accent : Kirigami.Theme.textColor
                        }
                        Text {
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - 4)
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            visible: tabButton.modelData.glyph !== "" || tabGlyph.nativeSource.length === 0
                            text: tabButton.modelData.glyph || tabButton.modelData.label
                            textFormat: Text.PlainText
                            color: tabButton.selected ? page.accent : Kirigami.Theme.textColor
                            font.pixelSize: tabButton.modelData.glyph !== "" ? 15 : 12
                            font.weight: tabButton.selected ? Font.DemiBold : Font.Normal
                        }
                    }

                    background: Rectangle {
                        radius: ControlMetrics.controlCornerRadius
                        readonly property color fg: Kirigami.Theme.textColor
                        color: tabButton.down ? Qt.rgba(fg.r, fg.g, fg.b, 0.11)
                            : (tabButton.hovered || tabButton.activeFocus || tabButton.selected)
                                ? Qt.rgba(fg.r, fg.g, fg.b, tabButton.hovered ? 0.08 : 0.04)
                                : "transparent"

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            width: tabButton.selected ? (tabButton.down ? 12 : 18) : 0
                            height: 3
                            radius: 1.5
                            opacity: tabButton.selected ? 1 : 0
                            visible: width > 0
                            color: page.accent
                            Behavior on width {
                                NumberAnimation {
                                    duration: Kirigami.Units.shortDuration > 0 ? ControlMetrics.controlFastDuration : 0
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Kirigami.Units.shortDuration > 0 ? ControlMetrics.controlFasterDuration : 0
                                }
                            }
                        }
                    }

                    PlasmaComponents3.ToolTip {
                        text: tabButton.text
                        visible: tabButton.hovered
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: !page.emojiTabsAvailable
            visible: !page.emojiTabsAvailable
        }

        NativeToolButton {
            id: closeBtn
            objectName: "wmClipboardClose"
            nativeRole: "window-close-symbolic"
            Layout.preferredWidth: nativeIcon.length > 0 ? 32 : implicitWidth
            Layout.preferredHeight: 32
            Layout.alignment: Qt.AlignVCenter
            text: i18n("Close")
            icon.width: 11
            icon.height: 11
            onClicked: page.closeRequested()
            PlasmaComponents3.ToolTip {
                text: closeBtn.text
                visible: closeBtn.hovered
            }
        }
    }

    // Compact 32px Clipboard subheader with FlyoutButton "Clear all"
    RowLayout {
        visible: page.activeTab === "clipboard"
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 2
        Layout.bottomMargin: 6
        Layout.preferredHeight: 32
        Layout.minimumHeight: 32
        spacing: 8

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: i18n("Clipboard")
            textFormat: Text.PlainText
            font.pixelSize: 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Lib.FlyoutButton {
            objectName: "wmClipboardClearAll"
            visible: page.historyCount > 0
                && (page.historyModel.starredCount === undefined || page.historyCount > page.historyModel.starredCount)
            text: i18n("Clear all")
            Layout.preferredHeight: Math.min(28, TrayMetrics.detailActionButtonHeight)
            Layout.alignment: Qt.AlignVCenter
            enabled: !!page.historyController
            onClicked: if (page.historyController) page.historyController.clearHistory()
        }
    }

    // Lazy-load optional KDE emoji data on first non-clipboard tab visit so
    // opening Win+V on Clipboard never parses 3,700 emojis synchronously.
    Loader {
        id: picker
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: page.activeTab !== "clipboard" && status === Loader.Ready
        active: page.emojiPickerEnabled && (page.activeTab !== "clipboard" || page.emojiPickerLoaded)
        source: "EmojiPicker.qml"
        onStatusChanged: {
            if (status === Loader.Error && page.activeTab !== "clipboard")
                page.activeTab = "clipboard";
        }
        onLoaded: item.mode = Qt.binding(() => page.activeTab)
    }
    Connections {
        target: picker.item
        function onPicked() { page.itemSelected(); }
    }

    ListView {
        id: history
        objectName: "wmClipboardHistory"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: 12
        Layout.rightMargin: 12
        Layout.bottomMargin: 12
        model: page.historyModel
        visible: page.activeTab === "clipboard" && count > 0
        spacing: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        HoverHandler { id: historyHover }
        QQC2.ScrollBar.vertical: Lib.FluentScrollBar {
            id: clipboardScrollBar
            objectName: "wmClipboardScrollBar"
            dark: page.dark
            viewportHovered: historyHover.hovered
            scrolling: history.moving || history.flicking
        }
        Kirigami.WheelHandler {
            target: history
            filterMouseEvents: true
            blockTargetWheel: true
            keyNavigationEnabled: false
            verticalStepSize: 120
        }

        delegate: Rectangle {
            id: card
            objectName: "wmClipboardCard"
            required property int index
            required property var model
            readonly property string itemUuid: String(model?.uuid || "")
            readonly property bool isImage: model.type === 4
            readonly property bool supportsPin: model.starred !== undefined
            readonly property bool pinned: supportsPin && model.starred
            readonly property bool cardPressed: selectArea.containsPress
            readonly property bool cardHoveredOrFocused: selectArea.containsMouse
                || selectArea.activeFocus || cardHover.hovered
            width: Math.max(1, history.width - (history.contentHeight > history.height ? clipboardScrollBar.width : 0))
            height: isImage ? 108 : 76
            radius: ControlMetrics.controlCornerRadius
            color: page.dark
                ? (cardPressed ? Qt.rgba(1, 1, 1, 0.035)
                    : cardHoveredOrFocused ? Qt.rgba(1, 1, 1, 0.085)
                    : Qt.rgba(1, 1, 1, 0.055))
                : (cardPressed ? Qt.rgba(1, 1, 1, 0.58)
                    : cardHoveredOrFocused ? Qt.rgba(1, 1, 1, 0.96)
                    : Qt.rgba(1, 1, 1, 0.78))
            border.width: 1
            border.color: selectArea.activeFocus
                ? page.accent
                : (page.dark ? Qt.rgba(1, 1, 1, 0.075) : Qt.rgba(0, 0, 0, 0.065))

            HoverHandler { id: cardHover }

            function focusSelectArea() {
                selectArea.forceActiveFocus(Qt.TabFocusReason);
            }

            function selectItem() {
                if (!itemUuid || !page.historyController) return;
                page.historyController.moveToTop(itemUuid);
                page.itemSelected();
            }

            MouseArea {
                id: selectArea
                objectName: "wmClipboardSelect"
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: cardActions.left
                anchors.rightMargin: 4
                z: 1
                hoverEnabled: true
                activeFocusOnTab: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: card.isImage ? i18n("Image") : String(card.model.display || "")
                Accessible.onPressAction: card.selectItem()
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) card.selectItem(); }
                Keys.onEnterPressed: event => { if (!event.isAutoRepeat) card.selectItem(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) card.selectItem(); }
                Keys.onUpPressed: event => {
                    if (card.index > 0) {
                        history.positionViewAtIndex(card.index - 1, ListView.Contain);
                        const prev = history.itemAtIndex(card.index - 1);
                        if (prev) prev.focusSelectArea();
                        event.accepted = true;
                    }
                }
                Keys.onDownPressed: event => {
                    if (card.index + 1 < history.count) {
                        history.positionViewAtIndex(card.index + 1, ListView.Contain);
                        const next = history.itemAtIndex(card.index + 1);
                        if (next) next.focusSelectArea();
                        event.accepted = true;
                    }
                }
                Keys.onDeletePressed: event => {
                    if (!event.isAutoRepeat && page.historyController && card.itemUuid.length > 0) {
                        page.historyController.remove(card.itemUuid);
                        event.accepted = true;
                    }
                }
                onClicked: card.selectItem()
            }

            Image {
                id: preview
                objectName: "wmClipboardPreview"
                visible: card.isImage
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                width: Math.max(1, Math.min(card.width - cardActions.width - 24, 220))
                readonly property real dpr: Math.max(1, Number(page.Window.window?.devicePixelRatio) || 1)
                source: card.isImage ? card.model.decoration : ""
                sourceSize: Qt.size(Math.max(1, Math.ceil(220 * dpr)), Math.max(1, Math.ceil(92 * dpr)))
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: card.LayoutMirroring.enabled ? Image.AlignRight : Image.AlignLeft
                cache: false
            }

            PlasmaComponents3.Label {
                objectName: "wmClipboardText"
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: cardActions.left
                anchors.rightMargin: 6
                anchors.top: parent.top
                anchors.topMargin: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                visible: !card.isImage || preview.status !== Image.Ready
                text: card.isImage ? i18n("Image") : String(card.model.display || "")
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                maximumLineCount: 3
            }

            Row {
                id: cardActions
                z: 2
                anchors.top: parent.top
                anchors.topMargin: 5
                anchors.right: parent.right
                anchors.rightMargin: 5
                spacing: 2

                NativeToolButton {
                    id: pinButton
                    objectName: "wmClipboardPin"
                    visible: card.supportsPin
                    nativeRole: card.pinned ? "window-unpin" : "window-pin"
                    width: nativeIcon.length > 0 ? 28 : Math.min(84, implicitWidth)
                    height: 28
                    text: card.pinned ? i18n("Unpin") : i18n("Pin")
                    icon.width: 15
                    icon.height: 15
                    icon.color: card.pinned ? page.accent : Kirigami.Theme.textColor
                    opacity: card.pinned || card.cardHoveredOrFocused || pinButton.activeFocus ? 1 : 0.72
                    onClicked: card.model.starred = !card.pinned

                    PlasmaComponents3.ToolTip {
                        text: pinButton.text
                        visible: pinButton.hovered
                    }
                }

                NativeToolButton {
                    id: deleteButton
                    objectName: "wmClipboardDelete"
                    nativeRole: "edit-delete-symbolic"
                    width: nativeIcon.length > 0 ? 28 : Math.min(84, implicitWidth)
                    height: 28
                    text: i18n("Delete")
                    icon.width: 15
                    icon.height: 15
                    enabled: !!page.historyController && card.itemUuid.length > 0
                    opacity: card.cardHoveredOrFocused || deleteButton.activeFocus ? 1 : 0.72
                    onClicked: {
                        if (page.historyController && card.itemUuid.length > 0)
                            page.historyController.remove(card.itemUuid);
                    }

                    PlasmaComponents3.ToolTip {
                        text: deleteButton.text
                        visible: deleteButton.hovered
                    }
                }
            }
        }
    }

    Item {
        objectName: "wmClipboardEmpty"
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: page.activeTab === "clipboard" && page.historyCount === 0
        readonly property string text: emptyTitle.text

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 40)
            spacing: 8

            NativeGlyph {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                roleName: "edit-paste-symbolic"
                foreground: Kirigami.Theme.textColor
                opacity: 0.55
            }

            PlasmaComponents3.Label {
                id: emptyTitle
                Layout.fillWidth: true
                text: i18n("Clipboard is empty")
                textFormat: Text.PlainText
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: i18n("You'll see your clipboard history here once you've copied something.")
                textFormat: Text.PlainText
                font.pixelSize: 12
                opacity: 0.72
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
