// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "code/clockMetrics.js" as ClockMetrics
import "nativeAssetCache.js" as NativeAssets

PlasmaComponents.Button {
    id: control
    property bool quiet: false
    property bool attentionActive: false
    property string nativeIconName: ""
    property string missingIconText: text
    readonly property bool missingIcon: nativeIconName.length > 0 && nativeIconSource.length === 0
    readonly property bool textFallback: missingIcon && display === PlasmaComponents.AbstractButton.IconOnly
    readonly property bool textTruncated: buttonLabel.visible && buttonLabel.truncated
    Accessible.name: text
    readonly property string nativeIconSource: NativeAssets.resolveDirectRole(
        nativeIconName,
        rel => StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile),
        ["actions", "status"])
    icon.name: ""
    focusPolicy: Qt.TabFocus
    implicitHeight: ClockMetrics.flyoutButtonExtent
    padding: 6
    leftPadding: 8
    rightPadding: 8
    icon.width: 15
    icon.height: 15
    font.pixelSize: 12
    Win11Palette { id: colors }
    readonly property bool selected: checked || attentionActive
    // Pointer activation must not leave the keyboard focus outline behind.
    readonly property bool keyboardFocus: activeFocus && visualFocus
    readonly property color foregroundColor: selected
        ? (enabled ? colors.accentText : colors.accentTextDisabled)
        : (enabled ? colors.text : colors.textDisabled)
    icon.color: foregroundColor
    palette.buttonText: foregroundColor
    // The stock ButtonContent uses a theme-aware Kirigami.Icon but does not
    // force a mask for file URLs. Explicitly tint the private SVG; if an
    // icon-only action lacks its import, show its text instead of a blank slot.
    contentItem: GridLayout {
        id: content
        readonly property bool iconShown: control.nativeIconSource.length > 0
            && control.display !== PlasmaComponents.AbstractButton.TextOnly
        readonly property bool labelShown: control.textFallback ? control.missingIconText.length > 0
            : control.text.length > 0 && control.display !== PlasmaComponents.AbstractButton.IconOnly
        columns: control.display === PlasmaComponents.AbstractButton.TextBesideIcon ? 2 : 1
        rowSpacing: control.spacing
        columnSpacing: control.spacing

        Item {
            visible: content.iconShown
            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: control.display !== PlasmaComponents.AbstractButton.TextBesideIcon || !content.labelShown
            Layout.fillHeight: true
            Layout.minimumWidth: Math.min(content.width, content.height, implicitWidth)
            Layout.minimumHeight: Math.min(content.width, content.height, implicitHeight)
            Layout.maximumWidth: control.icon.width
            Layout.maximumHeight: control.icon.height
            implicitWidth: control.icon.width
            implicitHeight: control.icon.height

            Kirigami.Icon {
                id: buttonIcon
                readonly property var optical: NativeAssets.glyphOpticalMetrics(control.nativeIconSource || control.nativeIconName)
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Math.round(optical.dx * width * 2) * 0.5
                anchors.verticalCenterOffset: Math.round(optical.dy * height * 2) * 0.5
                width: Math.min(parent.width, parent.height) * optical.scale
                height: width
                source: control.nativeIconSource
                fallback: ""
                visible: control.nativeIconSource.length > 0
                isMask: true
                color: control.icon.color
                roundToIconSize: false
                animated: false
            }
        }

        PlasmaComponents.Label {
            id: buttonLabel
            visible: content.labelShown
            Layout.minimumWidth: 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: control.textFallback ? control.missingIconText : control.Kirigami.MnemonicData.richTextLabel
            textFormat: control.textFallback ? Text.PlainText : Text.AutoText
            font: control.font
            color: control.foregroundColor
            horizontalAlignment: control.display === PlasmaComponents.AbstractButton.TextBesideIcon
                && content.iconShown ? (control.mirrored ? Text.AlignRight : Text.AlignLeft) : Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    background: Rectangle {
        radius: ClockMetrics.flyoutButtonRadius
        color: control.selected
            ? (!control.enabled ? colors.accentDisabled
                : control.down ? colors.accentPressed
                : control.hovered || control.keyboardFocus ? colors.accentHovered : colors.accent)
            : control.quiet
            ? (control.down ? colors.subtlePressed
                : control.hovered || control.keyboardFocus ? colors.subtleHover : "transparent")
            : (control.down ? colors.buttonPressed
                : control.hovered || control.keyboardFocus ? colors.buttonHover : colors.buttonSurface)
        border.width: control.quiet && !control.selected && !control.keyboardFocus ? 0 : 1
        border.color: control.keyboardFocus || (control.selected && control.enabled) ? colors.accent : colors.buttonBorder
        opacity: control.enabled ? 1 : 0.55
    }
}
