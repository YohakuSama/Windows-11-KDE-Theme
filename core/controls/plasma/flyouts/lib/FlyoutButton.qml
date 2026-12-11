// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/colorType.js" as ColorType
import "../js/controlMetrics.js" as ControlMetrics
import "../js/trayMetrics.js" as TrayMetrics
import "../components/nativeAssetCache.js" as NativeAssets

PlasmaComponents3.Button {
    id: control

    property bool primary: false
    property bool quiet: false
    property bool attentionActive: false
    property bool leadingAligned: false
    property bool preserveActionIcon: false
    property string nativeIconName: ""
    property string missingIconText: text
    property color shellAccent: ColorType.shellAccentSource(
        Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)

    // Win11Palette-aligned tokens resolved against the active Kirigami scheme.
    readonly property bool isDark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color detachedPanel: isDark ? "#1C1C1C" : ColorType.cardFill(false, false)
    readonly property color buttonSurface: isDark ? "#0FFFFFFF" : "#B3FFFFFF"
    readonly property color buttonHover: isDark ? "#15FFFFFF" : "#80F9F9F9"
    readonly property color buttonPressed: isDark ? "#08FFFFFF" : "#4DF9F9F9"
    readonly property color buttonBorder: isDark ? "#12FFFFFF" : "#0F000000"
    readonly property color subtleHover: isDark ? "#0FFFFFFF" : "#09000000"
    readonly property color subtlePressed: isDark ? "#0AFFFFFF" : "#06000000"
    readonly property color textInk: isDark ? "#FFFFFF" : "#1E1E1E"
    readonly property color textDisabled: isDark ? "#5A5A5A" : "#A0A0A0"
    readonly property color accent: ColorType.accentForSurface(shellAccent, detachedPanel, isDark ? 4.5 : 3)
    readonly property color accentHover: ColorType.blendOver(accent, detachedPanel, 0.9)
    readonly property color accentPressed: ColorType.blendOver(accent, detachedPanel, 0.8)
    readonly property color accentDisabled: ColorType.accentStateBrush(isDark, accent, false, false, false)
    readonly property color accentText: ColorType.contrastingForeground(accent)
    readonly property color accentTextDisabled: ColorType.onAccentDisabledText(isDark)

    readonly property string nativeIconSource: NativeAssets.resolveRole(
        nativeIconName,
        rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile))
    readonly property string effectiveIconSource: nativeIconSource
        || (preserveActionIcon ? nativeIconName : "")
    readonly property bool missingIcon: nativeIconName.length > 0 && effectiveIconSource.length === 0
    readonly property bool textFallback: missingIcon && display === PlasmaComponents3.AbstractButton.IconOnly
    readonly property bool textTruncated: buttonLabel.visible && buttonLabel.truncated

    readonly property bool accentFilled: primary || checked || attentionActive
    // Pointer activation must not leave the keyboard focus outline behind.
    readonly property bool keyboardFocus: activeFocus && visualFocus
    readonly property color foregroundColor: accentFilled
        ? (enabled ? accentText : accentTextDisabled)
        : (enabled ? textInk : textDisabled)

    Accessible.name: text
    icon.name: ""
    focusPolicy: Qt.TabFocus
    implicitHeight: TrayMetrics.detailActionButtonHeight
    topPadding: 5
    bottomPadding: 5
    leftPadding: 12
    rightPadding: 12
    spacing: 6
    icon.width: 15
    icon.height: 15
    font.pixelSize: 12
    icon.color: foregroundColor
    palette.buttonText: foregroundColor

    contentItem: GridLayout {
        id: content
        readonly property bool iconShown: control.effectiveIconSource.length > 0
            && control.display !== PlasmaComponents3.AbstractButton.TextOnly
        readonly property bool labelShown: control.textFallback ? control.missingIconText.length > 0
            : control.text.length > 0 && control.display !== PlasmaComponents3.AbstractButton.IconOnly
        readonly property bool leadingRow: control.leadingAligned
            && control.display === PlasmaComponents3.AbstractButton.TextBesideIcon
        readonly property bool iconSlotShown: iconShown || leadingRow
        columns: control.display === PlasmaComponents3.AbstractButton.TextBesideIcon
            && iconSlotShown && labelShown ? 2 : 1
        rowSpacing: control.spacing
        columnSpacing: control.spacing

        Item {
            visible: content.iconSlotShown
            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: control.display !== PlasmaComponents3.AbstractButton.TextBesideIcon || !content.labelShown
            Layout.fillHeight: true
            Layout.minimumWidth: Math.min(content.width, content.height, implicitWidth)
            Layout.minimumHeight: Math.min(content.width, content.height, implicitHeight)
            Layout.maximumWidth: control.icon.width
            Layout.maximumHeight: control.icon.height
            implicitWidth: control.icon.width
            implicitHeight: control.icon.height

            Kirigami.Icon {
                readonly property var optical: NativeAssets.glyphOpticalMetrics(control.effectiveIconSource || control.nativeIconName)
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Math.round(optical.dx * width * 2) * 0.5
                anchors.verticalCenterOffset: Math.round(optical.dy * height * 2) * 0.5
                width: Math.min(parent.width, parent.height) * optical.scale
                height: width
                source: control.effectiveIconSource
                // Preserve explicitly supplied device artwork, not an
                // invented gear when that artwork cannot be loaded.
                fallback: ""
                visible: content.iconShown
                isMask: control.nativeIconSource.length > 0 || control.effectiveIconSource.endsWith("-symbolic")
                color: control.icon.color
                roundToIconSize: false
                animated: false
            }
        }

        PlasmaComponents3.Label {
            id: buttonLabel
            visible: content.labelShown
            Layout.minimumWidth: 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: control.textFallback ? control.missingIconText : control.Kirigami.MnemonicData.richTextLabel
            textFormat: control.textFallback ? Text.PlainText : Text.AutoText
            font: control.font
            color: control.foregroundColor
            horizontalAlignment: control.display === PlasmaComponents3.AbstractButton.TextBesideIcon
                && content.iconSlotShown ? (control.mirrored ? Text.AlignRight : Text.AlignLeft) : Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    background: Rectangle {
        radius: ControlMetrics.controlCornerRadius
        color: control.accentFilled
            ? (!control.enabled ? control.accentDisabled
                : control.down ? control.accentPressed
                : control.hovered || control.keyboardFocus ? control.accentHover : control.accent)
            : control.quiet
            ? (control.down ? control.subtlePressed
                : control.hovered || control.keyboardFocus ? control.subtleHover : "transparent")
            : (control.down ? control.buttonPressed
                : control.hovered || control.keyboardFocus ? control.buttonHover : control.buttonSurface)
        border.width: control.quiet && !control.accentFilled && !control.keyboardFocus ? 0 : 1
        border.color: control.keyboardFocus
            ? (control.accentFilled ? (control.isDark ? "#FFFFFF" : "#000000") : control.accent)
            : control.accentFilled && control.enabled ? "#14FFFFFF" : control.buttonBorder
        opacity: control.enabled || control.accentFilled ? 1 : 0.55

        // Subtle WinUI AccentButtonBorderBrush top highlight edge.
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: Math.max(1, parent.radius - 1)
            anchors.rightMargin: Math.max(1, parent.radius - 1)
            height: 1
            visible: control.accentFilled && control.enabled && !control.down
            color: Qt.rgba(1, 1, 1, 0.16)
        }
    }
}
