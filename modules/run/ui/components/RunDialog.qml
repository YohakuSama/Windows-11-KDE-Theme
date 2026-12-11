// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import "../lib" as Lib
import "../js/colorType.js" as ColorType
import "../js/controlMetrics.js" as ControlMetrics

Item {
    id: root
    property var commandRunner: null
    property rect workArea: Qt.rect(0, 0, 0, 0)
    property string errorMessage: ""
    property var commandHistory: []
    property int maxHistoryCount: 20
    property int historyIndex: -1
    property string draftCommand: ""
    property bool browseDialogOpen: false
    property alias commandText: queryField.text
    property int targetX: 0
    property int targetY: 0

    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color detachedSurface: dark ? "#1C1C1C" : ColorType.cardFill(false, false)
    readonly property color accent: ColorType.accentForSurface(
        ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor),
        detachedSurface, dark ? 4.5 : 3)
    readonly property var historyList: {
        const current = Array.isArray(commandHistory) ? commandHistory : [];
        const items = [];
        for (let i = 0; i < current.length; ++i) {
            const entry = String(current[i] || "").trim();
            if (entry.length > 0)
                items.push(entry);
        }
        return items;
    }
    readonly property bool opened: dialog.visible
    readonly property rect windowGeometry: Qt.rect(
        opened ? dialog.x : targetX,
        opened ? dialog.y : targetY,
        dialog.width,
        dialog.height)
    readonly property bool canRun: commandText.trim().length > 0 && !queryField.inputMethodComposing

    signal historyUpdated(var history)
    signal closed()

    function recordCommand(command) {
        const trimmed = String(command || "").trim();
        if (!trimmed.length) return;
        const current = Array.isArray(commandHistory) ? commandHistory : [];
        const limit = Math.max(1, maxHistoryCount);
        const next = [trimmed];
        for (let i = 0; i < current.length && next.length < limit; ++i) {
            const item = String(current[i] || "").trim();
            if (item.length > 0 && item !== trimmed && next.indexOf(item) < 0) {
                next.push(item);
            }
        }
        commandHistory = next;
        historyIndex = -1;
        draftCommand = "";
        historyUpdated(next);
    }

    function localPathFromUrl(fileUrl) {
        const raw = String(fileUrl || "");
        if (!raw.length) return "";
        if (raw.startsWith("file://")) {
            let path = raw.slice(7);
            try {
                path = decodeURIComponent(path);
            } catch (err) {
                void err;
            }
            return path;
        }
        return raw;
    }

    function formatBrowseCommand(localPath) {
        if (!localPath.length) return "";
        if (/[\s"'\\$`]/.test(localPath))
            return "\"" + localPath.replace(/(["\\$`])/g, "\\$1") + "\"";
        return localPath;
    }

    function openBrowseDialog() {
        historyPopup.close();
        browseDialogOpen = true;
        browseDialog.open();
    }

    function finishBrowseDialog() {
        Qt.callLater(function() {
            root.browseDialogOpen = false;
            if (dialog.visible) {
                dialog.requestActivate();
                queryField.forceActiveFocus();
            }
        });
    }

    function positionWindow() {
        if (workArea.width <= 0 || workArea.height <= 0) return;
        const margin = 12;
        const rtl = Qt.application.layoutDirection === Qt.RightToLeft;
        const minX = workArea.x;
        const maxX = Math.max(minX, workArea.x + workArea.width - dialog.width);
        const desiredX = rtl
            ? (workArea.x + workArea.width - dialog.width - margin)
            : (workArea.x + margin);
        const minY = workArea.y;
        const maxY = Math.max(minY, workArea.y + workArea.height - dialog.height);
        const desiredY = workArea.y + workArea.height - dialog.height - margin;
        targetX = Math.round(Math.min(maxX, Math.max(minX, desiredX)));
        targetY = Math.round(Math.min(maxY, Math.max(minY, desiredY)));
        dialog.x = targetX;
        dialog.y = targetY;
    }

    function open(area) {
        if (!area || area.width <= 0 || area.height <= 0) return;
        workArea = area;
        errorMessage = "";
        historyIndex = -1;
        draftCommand = "";
        historyPopup.close();
        positionWindow();
        dialog.visible = true;
        positionWindow();
        Qt.callLater(function() {
            if (!root.opened) return;
            root.positionWindow();
            queryField.forceActiveFocus();
            queryField.selectAll();
        });
    }

    function close() {
        historyPopup.close();
        dialog.visible = false;
    }

    function cancel() {
        errorMessage = "";
        historyIndex = -1;
        draftCommand = "";
        close();
    }

    function submit() {
        if (!canRun) return false;
        historyPopup.close();
        const trimmed = commandText.trim();
        if (!commandRunner || typeof commandRunner.runCommand !== "function") {
            errorMessage = i18n("Run service is unavailable");
            return false;
        }
        if (!commandRunner.runCommand(trimmed)) {
            errorMessage = i18n("Command execution is blocked by system policy");
            return false;
        }
        recordCommand(trimmed);
        close();
        commandText = "";
        errorMessage = "";
        return true;
    }

    FileDialog {
        id: browseDialog
        title: i18n("Browse")
        fileMode: FileDialog.OpenFile
        onAccepted: {
            const path = root.localPathFromUrl(selectedFile);
            if (path.length > 0) {
                queryField.text = root.formatBrowseCommand(path);
                queryField.cursorPosition = queryField.text.length;
                root.historyIndex = -1;
                root.errorMessage = "";
            }
            root.finishBrowseDialog();
        }
        onRejected: root.finishBrowseDialog()
    }

    PlasmaCore.Dialog {
        id: dialog
        objectName: "wmRunDialogWindow"
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.Dialog
        location: PlasmaCore.Types.Floating
        hideOnWindowDeactivate: !root.browseDialogOpen
        backgroundHints: PlasmaCore.Dialog.StandardBackground
        visible: false
        onVisibleChanged: {
            if (!visible) {
                historyPopup.close();
                root.historyIndex = -1;
                root.draftCommand = "";
                root.closed();
            }
        }
        onWidthChanged: if (visible) root.positionWindow()
        onHeightChanged: if (visible) root.positionWindow()

        Item {
            id: panel
            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
            LayoutMirroring.childrenInherit: true

            readonly property int frameHorizontal: Math.round(dialog.margins.left + dialog.margins.right)
            readonly property int frameVertical: Math.round(dialog.margins.top + dialog.margins.bottom)
            readonly property int minButtonsOuterWidth: Math.ceil(footerRow.implicitWidth) + 34
            readonly property int targetOuterWidth: Math.max(412, minButtonsOuterWidth)
            readonly property int maxOuterWidth: root.workArea.width > 0
                ? Math.max(220, Math.floor(root.workArea.width - 24))
                : targetOuterWidth
            readonly property int outerWidth: Math.min(targetOuterWidth, maxOuterWidth)
            readonly property int wantedOuterHeight: Math.max(214, Math.ceil(dialogLayout.implicitHeight) + 2)
            readonly property int maxOuterHeight: root.workArea.height > 0
                ? Math.max(120, Math.floor(root.workArea.height - 24))
                : wantedOuterHeight
            readonly property int outerHeight: Math.min(wantedOuterHeight, maxOuterHeight)

            width: Math.max(1, outerWidth - frameHorizontal)
            height: Math.max(1, outerHeight - frameVertical)

            FontMetrics {
                id: commandMetrics
                font: queryField.font
            }

            Keys.onEscapePressed: event => {
                if (queryField.inputMethodComposing) {
                    event.accepted = false;
                    return;
                }
                if (historyPopup.visible) {
                    historyPopup.close();
                    event.accepted = true;
                    return;
                }
                event.accepted = true;
                root.cancel();
            }

            // Span the full interior inside the 1px outer frame border so the
            // header close button and contrasting footer bar sit flush.
            Item {
                id: outerSurface
                x: 1 - Math.round(dialog.margins.left)
                y: 1 - Math.round(dialog.margins.top)
                width: Math.max(1, panel.width + panel.frameHorizontal - 2)
                height: Math.max(1, panel.height + panel.frameVertical - 2)

                ColumnLayout {
                    id: dialogLayout
                    anchors.fill: parent
                    spacing: 0

                    // Top header row (36 DIP)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        Layout.minimumHeight: 36
                        Layout.leftMargin: 14
                        Layout.rightMargin: 4
                        spacing: 8

                        NativeGlyph {
                            id: headerRunGlyph
                            objectName: "wmRunHeaderGlyph"
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            Layout.alignment: Qt.AlignVCenter
                            roleName: "system-run-symbolic"
                            fallbackRoleName: "wm-run-symbolic"
                            foreground: Kirigami.Theme.textColor
                        }

                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: i18n("Run")
                            textFormat: Text.PlainText
                            font.pixelSize: Math.max(12, Kirigami.Theme.smallFont.pixelSize)
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        Item {
                            id: closeButton
                            objectName: "wmRunCloseButton"
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: i18n("Close")
                            Accessible.onPressAction: root.cancel()
                            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.cancel(); }
                            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.cancel(); }
                            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) root.cancel(); }

                            Rectangle {
                                anchors.fill: parent
                                radius: ControlMetrics.controlCornerRadius
                                color: closeMouse.containsPress ? "#B22719"
                                    : (closeMouse.containsMouse || closeButton.activeFocus) ? "#C42B1C"
                                    : "transparent"
                            }

                            NativeGlyph {
                                id: closeGlyph
                                anchors.centerIn: parent
                                width: 11
                                height: 11
                                roleName: "window-close-symbolic"
                                foreground: (closeMouse.containsMouse || closeMouse.containsPress || closeButton.activeFocus)
                                    ? "#FFFFFF" : Kirigami.Theme.textColor
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: closeGlyph.nativeSource.length === 0
                                text: "×"
                                textFormat: Text.PlainText
                                font.pixelSize: 15
                                color: (closeMouse.containsMouse || closeMouse.containsPress || closeButton.activeFocus)
                                    ? "#FFFFFF" : Kirigami.Theme.textColor
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cancel()
                            }

                            PlasmaComponents3.ToolTip {
                                visible: closeMouse.containsMouse
                                text: i18n("Close")
                            }
                        }
                    }

                    // Dialog body: instruction row, Open: input row, and optional error feedback
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16
                        Layout.topMargin: 8
                        Layout.bottomMargin: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Item {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignTop
                                visible: runGlyph.nativeSource.length > 0

                                NativeGlyph {
                                    id: runGlyph
                                    objectName: "wmRunGlyph"
                                    anchors.fill: parent
                                    roleName: "wm-run-symbolic"
                                    fallbackRoleName: "system-run-symbolic"
                                    foreground: root.accent
                                }
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: i18n("Type the name of a program, folder, document, or Internet resource, and Plasma will open it for you.")
                                textFormat: Text.PlainText
                                font.pixelSize: Math.max(12, Kirigami.Theme.smallFont.pixelSize)
                                color: Kirigami.Theme.textColor
                                wrapMode: Text.WordWrap
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            PlasmaComponents3.Label {
                                Layout.alignment: Qt.AlignVCenter
                                text: i18n("Open:")
                                textFormat: Text.PlainText
                                font.pixelSize: Math.max(12, Kirigami.Theme.smallFont.pixelSize)
                                color: Kirigami.Theme.textColor
                            }

                            Rectangle {
                                id: inputContainer
                                Layout.fillWidth: true
                                Layout.minimumWidth: 80
                                Layout.preferredHeight: Math.max(32, Math.ceil(commandMetrics.height) + 12)
                                radius: ControlMetrics.controlCornerRadius
                                color: root.dark
                                    ? (queryField.activeFocus ? "#1F1F1F"
                                        : inputHover.hovered ? "#14FFFFFF" : "#0FFFFFFF")
                                    : (queryField.activeFocus ? "#FFFFFF"
                                        : inputHover.hovered ? "#CCF9F9F9" : "#B3FFFFFF")
                                border.width: 1
                                border.color: root.dark ? "#18FFFFFF" : "#14000000"

                                HoverHandler { id: inputHover }

                                // WinUI 2px bottom accent focus stripe (1px neutral rest underline)
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: 1
                                    anchors.rightMargin: 1
                                    height: queryField.activeFocus ? 2 : 1
                                    radius: 1
                                    color: queryField.activeFocus
                                        ? root.accent
                                        : (root.dark ? "#8BFFFFFF" : "#72000000")
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 2
                                    anchors.rightMargin: 2
                                    spacing: 0

                                    PlasmaComponents3.TextField {
                                        id: queryField
                                        objectName: "wmRunCommandField"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.minimumWidth: 0
                                        leftPadding: 8
                                        rightPadding: 6
                                        topPadding: 4
                                        bottomPadding: 4
                                        Accessible.name: i18n("Open:")
                                        selectByMouse: true
                                        font.pixelSize: Math.max(13, Kirigami.Theme.defaultFont.pixelSize)
                                        background: Item {}
                                        onAccepted: root.submit()
                                        Keys.onUpPressed: event => {
                                            if (queryField.inputMethodComposing) {
                                                event.accepted = false;
                                                return;
                                            }
                                            const hist = root.historyList;
                                            if (hist.length === 0) return;
                                            if (root.historyIndex < 0) {
                                                root.draftCommand = queryField.text;
                                                root.historyIndex = 0;
                                            } else if (root.historyIndex + 1 < hist.length) {
                                                root.historyIndex += 1;
                                            }
                                            queryField.text = String(hist[root.historyIndex] || "");
                                            queryField.cursorPosition = queryField.text.length;
                                            event.accepted = true;
                                        }
                                        Keys.onDownPressed: event => {
                                            if (queryField.inputMethodComposing) {
                                                event.accepted = false;
                                                return;
                                            }
                                            if (root.historyIndex < 0) {
                                                if (root.historyList.length > 0 && !historyPopup.visible) {
                                                    historyPopup.open();
                                                    event.accepted = true;
                                                } else {
                                                    event.accepted = false;
                                                }
                                                return;
                                            }
                                            const hist = root.historyList;
                                            root.historyIndex -= 1;
                                            queryField.text = root.historyIndex >= 0 && root.historyIndex < hist.length
                                                ? String(hist[root.historyIndex] || "")
                                                : root.draftCommand;
                                            queryField.cursorPosition = queryField.text.length;
                                            event.accepted = true;
                                        }
                                    }

                                    Item {
                                        id: historyButton
                                        objectName: "wmRunHistoryButton"
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        Layout.alignment: Qt.AlignVCenter
                                        enabled: root.historyList.length > 0
                                        opacity: enabled ? 1 : 0.38
                                        activeFocusOnTab: enabled
                                        Accessible.role: Accessible.ButtonMenu
                                        Accessible.name: i18n("Command history")
                                        Accessible.onPressAction: if (enabled) {
                                            historyPopup.visible ? historyPopup.close() : historyPopup.open();
                                        }
                                        Keys.onReturnPressed: event => {
                                            if (enabled && !event.isAutoRepeat)
                                                historyPopup.visible ? historyPopup.close() : historyPopup.open();
                                        }
                                        Keys.onEnterPressed: event => {
                                            if (enabled && !event.isAutoRepeat)
                                                historyPopup.visible ? historyPopup.close() : historyPopup.open();
                                        }
                                        Keys.onSpacePressed: event => {
                                            if (enabled && !event.isAutoRepeat)
                                                historyPopup.visible ? historyPopup.close() : historyPopup.open();
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 1
                                            radius: Math.max(2, ControlMetrics.controlCornerRadius - 1)
                                            color: Qt.rgba(Kirigami.Theme.textColor.r,
                                                Kirigami.Theme.textColor.g,
                                                Kirigami.Theme.textColor.b,
                                                historyMouse.containsPress ? 0.12
                                                    : (historyMouse.containsMouse || historyButton.activeFocus || historyPopup.visible) ? 0.07 : 0)
                                        }

                                        NativeGlyph {
                                            anchors.centerIn: parent
                                            width: 15
                                            height: 15
                                            roleName: "go-down-symbolic"
                                            foreground: Kirigami.Theme.textColor
                                            rotation: historyPopup.visible ? 180 : 0
                                            Behavior on rotation {
                                                NumberAnimation {
                                                    duration: Kirigami.Units.shortDuration > 0 ? ControlMetrics.controlFasterDuration : 0
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: historyMouse
                                            anchors.fill: parent
                                            enabled: historyButton.enabled
                                            hoverEnabled: true
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: historyPopup.visible ? historyPopup.close() : historyPopup.open()
                                        }

                                        PlasmaComponents3.ToolTip {
                                            visible: historyMouse.containsMouse && historyButton.enabled
                                            text: i18n("Command history")
                                        }
                                    }
                                }
                            }
                        }

                        PlasmaComponents3.Label {
                            id: errorLabel
                            Layout.fillWidth: true
                            visible: root.errorMessage.length > 0
                            text: root.errorMessage
                            textFormat: Text.PlainText
                            font.pixelSize: Math.max(12, Kirigami.Theme.smallFont.pixelSize)
                            color: Kirigami.Theme.negativeTextColor
                            wrapMode: Text.WordWrap
                        }
                    }

                    // Bottom contrasting card footer action bar
                    Rectangle {
                        id: footerBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(58, footerRow.implicitHeight + 24)
                        radius: Math.max(0, ControlMetrics.overlayCornerRadius - 1)
                        topLeftRadius: 0
                        topRightRadius: 0
                        color: ColorType.footerTint(root.dark)

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: ColorType.divider(root.dark)
                        }

                        RowLayout {
                            id: footerRow
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            anchors.topMargin: 12
                            anchors.bottomMargin: 12
                            spacing: 8

                            Item { Layout.fillWidth: true }

                            Lib.FlyoutButton {
                                id: runButton
                                objectName: "wmRunButton"
                                primary: true
                                Layout.minimumWidth: 76
                                Layout.preferredWidth: Math.max(76, Math.ceil(implicitWidth))
                                Layout.preferredHeight: 32
                                text: i18n("OK")
                                Accessible.name: text
                                enabled: root.canRun
                                onClicked: root.submit()
                            }

                            Lib.FlyoutButton {
                                id: cancelButton
                                objectName: "wmRunCancelButton"
                                Layout.minimumWidth: 76
                                Layout.preferredWidth: Math.max(76, Math.ceil(implicitWidth))
                                Layout.preferredHeight: 32
                                text: i18n("Cancel")
                                Accessible.name: text
                                onClicked: root.cancel()
                            }

                            Lib.FlyoutButton {
                                id: browseButton
                                objectName: "wmRunBrowseButton"
                                Layout.minimumWidth: 84
                                Layout.preferredWidth: Math.max(84, Math.ceil(implicitWidth))
                                Layout.preferredHeight: 32
                                text: i18n("Browse…")
                                Accessible.name: text
                                onClicked: root.openBrowseDialog()
                            }
                        }
                    }
                }

                // In-scene history dropdown popup so clicking never deactivates the dialog window
                QQC2.Popup {
                    id: historyPopup
                    objectName: "wmRunHistoryPopup"
                    parent: outerSurface
                    popupType: QQC2.Popup.Item
                    modal: true
                    dim: false
                    focus: true
                    padding: 4
                    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

                    readonly property point inputOrigin: inputContainer.mapToItem(outerSurface, 0, 0)
                    readonly property int desiredHeight: Math.min(112, Math.max(32, root.historyList.length * 28 + 8))
                    readonly property int spaceBelow: Math.max(0, Math.floor(outerSurface.height - (inputOrigin.y + inputContainer.height) - 6))
                    readonly property int spaceAbove: Math.max(0, Math.floor(inputOrigin.y - 6))
                    readonly property bool openAbove: spaceBelow < desiredHeight && spaceAbove > spaceBelow

                    x: Math.max(4, Math.min(outerSurface.width - width - 4, Math.round(inputOrigin.x)))
                    y: openAbove
                        ? Math.max(4, Math.round(inputOrigin.y - height - 3))
                        : Math.round(inputOrigin.y + inputContainer.height + 3)
                    width: Math.max(120, Math.min(outerSurface.width - 8, Math.round(inputContainer.width)))
                    height: Math.max(32, Math.min(desiredHeight, Math.max(spaceAbove, spaceBelow, 32)))

                    background: Rectangle {
                        radius: ControlMetrics.controlCornerRadius
                        color: ColorType.popupSurface(root.dark)
                        border.width: 1
                        border.color: ColorType.cardBorder(root.dark)
                    }

                    contentItem: ListView {
                        id: historyListView
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.historyList
                        currentIndex: root.historyIndex
                        keyNavigationEnabled: true

                        HoverHandler { id: historyListHover }
                        QQC2.ScrollBar.vertical: Lib.FluentScrollBar {
                            dark: root.dark
                            viewportHovered: historyListHover.hovered
                            scrolling: historyListView.moving || historyListView.flicking
                        }

                        delegate: QQC2.ItemDelegate {
                            id: histItem
                            required property int index
                            required property string modelData
                            width: historyListView.width
                            height: 28
                            text: modelData
                            onClicked: {
                                queryField.text = modelData;
                                root.historyIndex = index;
                                historyPopup.close();
                                queryField.forceActiveFocus();
                                queryField.cursorPosition = queryField.text.length;
                            }
                            Keys.onReturnPressed: event => {
                                if (!event.isAutoRepeat) histItem.clicked();
                            }
                            Keys.onEnterPressed: event => {
                                if (!event.isAutoRepeat) histItem.clicked();
                            }
                            background: Rectangle {
                                radius: ControlMetrics.controlCornerRadius
                                color: ColorType.rowFill(root.dark,
                                    root.historyIndex === histItem.index,
                                    histItem.hovered || histItem.activeFocus,
                                    histItem.down)
                            }
                            contentItem: Text {
                                leftPadding: 8
                                rightPadding: 8
                                text: histItem.modelData
                                textFormat: Text.PlainText
                                font.pixelSize: Math.max(12, Kirigami.Theme.smallFont.pixelSize)
                                color: Kirigami.Theme.textColor
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
