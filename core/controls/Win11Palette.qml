/*
    SPDX-FileCopyrightText: 2026 Jeysef

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami
import "code/colorType.js" as ColorType

// Windows 11 color tokens from docs/STYLE.md, resolved against the active
// Kirigami theme so both the dark and light global variants are supported.
QtObject {
    readonly property bool isDark: ColorType.isDark(Kirigami.Theme.backgroundColor)

    readonly property color background:       isDark ? "#202020" : "#F9F9F9"
    readonly property color surface:          isDark ? "#2C2C2C" : "#FFFFFF"
    readonly property color surfaceBorder:    ColorType.cardBorder(isDark)
    // WinUI ControlFillColorDefault/Secondary/Tertiary & ControlStrokeColorDefault on Acrylic cards:
    readonly property color buttonSurface:    isDark ? "#0FFFFFFF" : "#B3FFFFFF"
    readonly property color buttonHover:      isDark ? "#15FFFFFF" : "#80F9F9F9"
    readonly property color buttonPressed:    isDark ? "#08FFFFFF" : "#4DF9F9F9"
    readonly property color buttonBorder:     isDark ? "#12FFFFFF" : "#0F000000"
    readonly property color subtleHover:      isDark ? "#0FFFFFFF" : "#09000000"
    readonly property color subtlePressed:    isDark ? "#0AFFFFFF" : "#06000000"
    readonly property color smoke:            ColorType.smokeFill()
    // Dark detached flyout base matches WinUI SolidBackgroundFillColorSecondary (#FF1C1C1C @326554);
    // alpha matches ColorType.cardFill(_, true) so the compositor algebraically un-blends the veil.
    readonly property color detachedPanel: isDark ? "#1C1C1C" : ColorType.cardFill(false, false)
    readonly property color acrylicPanel: ColorType.cardFill(isDark, true)
    // WinUI LayerOnAcrylicFillColorDefault (#09FFFFFF Dark @326463, #40FFFFFF Light @326463).
    readonly property color calendarBodyTint: ColorType.layerOnAcrylicFill(isDark)
    readonly property color panelTint: isDark ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.30)
    readonly property color progressTrack: ColorType.trackFill(isDark)
    readonly property color panelBorder: ColorType.divider(isDark)
    readonly property color cardTint: isDark ? Qt.rgba(1, 1, 1, 0.045) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color text:             isDark ? "#FFFFFF" : "#1E1E1E"
    readonly property color textSecondary:    isDark ? "#BDBDBD" : "#5A5A5A"
    readonly property color textDisabled:     isDark ? "#5A5A5A" : "#A0A0A0"
    // The desktop theme inherits the live global scheme, including KDE's
    // wallpaper-derived and user-selected accents. Choose a readable ink.
    function luminance(color) { return ColorType.luminance(color); }
    function contrast(a, b) { return ColorType.contrastRatio(a, b); }
    function accentForSurface(source, surface, minimum) { return ColorType.accentForSurface(source, surface, minimum); }
    readonly property color accentSource: ColorType.shellAccentSource(Kirigami.Theme.focusColor, Kirigami.Theme.highlightColor)
    readonly property color accent: accentForSurface(accentSource, detachedPanel, isDark ? 4.5 : 3)
    readonly property color accentHovered: ColorType.blendOver(accent, detachedPanel, 0.9)
    readonly property color accentPressed: ColorType.blendOver(accent, detachedPanel, 0.8)
    readonly property color accentDisabled: ColorType.accentStateBrush(isDark, accent, false, false, false)
    readonly property color accentText: ColorType.contrastingForeground(accent)
    readonly property color accentTextDisabled: ColorType.onAccentDisabledText(isDark)
    readonly property color accentLink: accentForSurface(Kirigami.Theme.linkColor, detachedPanel, 4.5)
    readonly property color hover:            isDark ? "#3F3F3F" : "#E9E9E9"
    readonly property color pressed:          isDark ? "#4A4A4A" : "#DADADA"
}
