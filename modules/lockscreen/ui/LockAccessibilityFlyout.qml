// SPDX-License-Identifier: GPL-3.0-or-later
// Windows 11 26H2 Win+L Lock Screen Accessibility secondary flyout.
// Provides real, session-safe lock-screen accessibility controls within
// kscreenlocker's security boundary (On-screen keyboard, Contrast themes,
// Large text) with WinUI toggle switches and live status feedback.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import "controlMetrics.js" as ControlMetrics
import "lockMetrics.js" as LockMetrics
import "lockText.js" as LockText

Popup {
    id: flyout
    popupType: Popup.Item
    width: 296
    padding: 8
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property bool highContrast: false
    property bool largeText: false
    readonly property real textScale: largeText ? 1.18 : 1.0
    readonly property bool oskAvailable: Keyboards.KWinVirtualKeyboard.available
    readonly property bool oskActive: Keyboards.KWinVirtualKeyboard.active

    signal toggleHighContrastRequested()
    signal toggleLargeTextRequested()

    function l10n(key) {
        return LockText.tr(key, i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", key), Qt.uiLanguage, Qt.locale().name);
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 120; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.98; to: 1.0; duration: 120; easing.type: Easing.OutCubic }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 90; easing.type: Easing.InQuad }
    }

    background: Rectangle {
        color: flyout.highContrast ? "#000000" : "#F2242424"
        border.color: flyout.highContrast ? "#FFFFFF" : "#3F3F3F"
        border.width: flyout.highContrast ? 2 : 1
        radius: LockMetrics.menuRadius
    }

    component AccessibilityToggleRow: AbstractButton {
        id: rowBtn
        property string glyphRole: ""
        property bool checkedState: false
        property string subtitle: ""

        Layout.fillWidth: true
        implicitHeight: subtitle.length > 0 ? 48 : 40
        focusPolicy: Qt.TabFocus
        hoverEnabled: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: text
        Accessible.checked: checkedState

        background: Rectangle {
            radius: ControlMetrics.controlCornerRadius
            color: {
                if (!rowBtn.enabled) return "transparent";
                if (flyout.highContrast) return rowBtn.hovered || rowBtn.down ? "#26FFFFFF" : "transparent";
                return rowBtn.down ? "#22FFFFFF" : (rowBtn.hovered ? "#16FFFFFF" : "transparent");
            }
            border.width: rowBtn.activeFocus ? 1 : 0
            border.color: "#FFFFFF"
        }

        contentItem: RowLayout {
            spacing: 10

            Item { width: 2 }

            NativeGlyph {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                Layout.alignment: Qt.AlignVCenter
                roleName: rowBtn.glyphRole
                foreground: rowBtn.enabled ? "#FFFFFF" : "#77FFFFFF"
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: rowBtn.text
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: Math.round(13 * flyout.textScale)
                    color: rowBtn.enabled ? "#FFFFFF" : "#77FFFFFF"
                }

                Text {
                    visible: rowBtn.subtitle.length > 0
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: rowBtn.subtitle
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: Math.round(11 * flyout.textScale)
                    color: "#9E9E9E"
                }
            }

            // WinUI 26H2 40x20 ToggleSwitch pill
            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 20
                Layout.alignment: Qt.AlignVCenter
                radius: 10
                color: {
                    if (!rowBtn.enabled) return "#14FFFFFF";
                    if (rowBtn.checkedState) return flyout.highContrast ? "#1AEBFF" : "#4CC2FF";
                    return rowBtn.hovered ? "#18FFFFFF" : "#0DFFFFFF";
                }
                border.width: rowBtn.checkedState ? 0 : 1
                border.color: rowBtn.enabled ? "#8AFFFFFF" : "#40FFFFFF"

                Rectangle {
                    width: rowBtn.down && rowBtn.enabled ? 14 : 12
                    height: 12
                    radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    x: rowBtn.checkedState ? (parent.width - width - 4) : 4
                    color: {
                        if (!rowBtn.enabled) return "#66FFFFFF";
                        return rowBtn.checkedState ? "#000000" : "#D6D6D6";
                    }
                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 90 } }
                }
            }

            Item { width: 2 }
        }
    }

    contentItem: ColumnLayout {
        spacing: 4

        AccessibilityToggleRow {
            id: oskRow
            glyphRole: "input-keyboard-virtual-symbolic"
            text: flyout.l10n("On-screen keyboard")
            enabled: flyout.oskAvailable
            checkedState: flyout.oskAvailable && flyout.oskActive
            subtitle: flyout.oskAvailable ? "" : flyout.l10n("Unavailable")
            onClicked: {
                if (flyout.oskAvailable)
                    Keyboards.KWinVirtualKeyboard.active = !Keyboards.KWinVirtualKeyboard.active;
            }
        }

        AccessibilityToggleRow {
            id: contrastRow
            glyphRole: "wm-contrast-symbolic"
            text: flyout.l10n("Contrast themes")
            checkedState: flyout.highContrast
            onClicked: flyout.toggleHighContrastRequested()
        }

        AccessibilityToggleRow {
            id: largeTextRow
            glyphRole: "preferences-desktop-font-symbolic"
            text: flyout.l10n("Large text")
            checkedState: flyout.largeText
            onClicked: flyout.toggleLargeTextRequested()
        }
    }
}
