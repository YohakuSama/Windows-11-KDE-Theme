/*
 * SPDX-FileCopyrightText: 2016 Marco Martin <mart@kde.org>
 * SPDX-FileCopyrightText: 2020 Noah Davis <noahadvs@gmail.com>
 * SPDX-FileCopyrightText: 2026 Windows Modern contributors
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// Adapt Plasma ButtonContent's layout and focus roles, explicitly masking
// the private monochrome source instead of relying on icon-theme lookup.
RowLayout {
    id: content
    required property var button
    property string roleName: ""
    // Only full-width action lists request a consistent leading text edge.
    property bool leadingAligned: false
    // Opt in only for external device actions. Shell controls continue
    // using private Windows glyphs exclusively.
    property bool preserveActionIcon: false
    readonly property string nativeSource: glyph.nativeSource
    readonly property string displayedSource: nativeSource
        || (preserveActionIcon ? roleName : "")
    readonly property string labelText: button.Kirigami.MnemonicData.richTextLabel
    readonly property bool usingFocusBackground: !button.flat && buttonSvg.hasElement("hint-focus-highlighted-background")
        && button.visualFocus && !(button.pressed || button.checked)
    readonly property int defaultIconSize: button.flat ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.small
    readonly property bool iconShown: displayedSource.length > 0 && button.display !== T.Button.TextOnly
    readonly property bool labelShown: labelText.length > 0 && button.display !== T.Button.IconOnly
    readonly property bool leadingRow: leadingAligned && button.display === T.Button.TextBesideIcon
    readonly property bool iconSlotShown: iconShown || leadingRow
    spacing: button.spacing
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignCenter
        columns: content.button.display === T.Button.TextBesideIcon ? 2 : 1
        rowSpacing: content.button.spacing
        columnSpacing: rowSpacing
        NativeGlyph {
            id: glyph
            objectName: "wmNativeButtonGlyph"
            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: content.button.display !== T.Button.TextBesideIcon || !content.labelShown
            Layout.fillHeight: true
            Layout.minimumWidth: Math.min(content.width, content.height, implicitWidth)
            Layout.minimumHeight: Math.min(content.width, content.height, implicitHeight)
            Layout.maximumWidth: content.leadingRow ? content.defaultIconSize
                : content.button.icon.width > 0 ? content.button.icon.width : Number.POSITIVE_INFINITY
            Layout.maximumHeight: content.button.icon.height > 0 ? content.button.icon.height : Number.POSITIVE_INFINITY
            implicitWidth: content.leadingRow ? content.defaultIconSize
                : content.button.icon.width > 0 ? content.button.icon.width : content.defaultIconSize
            implicitHeight: content.button.icon.height > 0 ? content.button.icon.height : content.defaultIconSize
            visible: content.iconSlotShown
            roleName: content.roleName
            source: content.displayedSource
            // An external action may retain its declared artwork, but
            // must not acquire an unrelated generic tool glyph.
            fallback: ""
            isMask: nativeSource.length > 0
            foreground: content.button.icon.color.a > 0 ? content.button.icon.color
                : content.usingFocusBackground ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
        }
        PlasmaComponents3.Label {
            objectName: "wmNativeButtonLabel"
            visible: content.labelShown
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: content.labelText
            font: content.button.font
            color: content.usingFocusBackground ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            horizontalAlignment: content.button.display !== T.Button.TextUnderIcon && (content.iconShown || content.leadingRow)
                ? (content.LayoutMirroring.enabled ? Text.AlignRight : Text.AlignLeft)
                : Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    NativeGlyph {
        visible: content.button.Accessible.role === Accessible.ButtonMenu && content.labelShown && nativeSource.length > 0
        Layout.preferredWidth: Kirigami.Units.iconSizes.small
        Layout.preferredHeight: Layout.preferredWidth
        Layout.alignment: Qt.AlignCenter
        roleName: "go-down-symbolic"
    }
    KSvg.Svg {
        id: buttonSvg
        imagePath: "widgets/button"
    }
}
