// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "js/trayMetrics.js" as TrayMetrics
import "components/nativeAssetCache.js" as NativeAssets

// The parent is the optical slot; the child may have a larger transparent
// canvas. On the taskbar panel (allowOpticalScale === false), render all
// Windows 11 SegoeIcons glyphs at their true 1:1 uniform em-square snapped
// to exact physical device pixels (26x26px @ 150% -> Bluetooth/USB 26px,
// Volume 22px, Wi-Fi 19px, zero subpixel blur). Inside the compact "^"
// overflow grid (allowOpticalScale === true), normalize full-bleed 1.000em
// glyphs so every grid cell shares a uniform optical weight.
Item {
    id: glyph
    property var source
    // For related states with the same canvas (e.g. volume waves), use
    // the full-state bounds to avoid changing size as the value changes.
    property var referenceSource: source
    property real baselineOffsetY: 0
    property bool allowOpticalScale: false
    readonly property real dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)
    readonly property bool isWindowsModernSvg: String(source || "").indexOf("windows-modern") !== -1
    readonly property var optical: isWindowsModernSvg
        ? NativeAssets.glyphOpticalMetrics(referenceSource || source)
        : ({ scale: 1.0, dx: 0.0, dy: 0.0 })
    readonly property rect bounds: !isWindowsModernSvg && typeof Plasmoid.panelGlyphBounds === "function"
        ? Plasmoid.panelGlyphBounds(String(referenceSource || "")) : Qt.rect(0, 0, 1, 1)
    readonly property var placement: {
        if (isWindowsModernSvg) {
            const effScale = allowOpticalScale ? optical.scale : 1.0;
            const rawSide = Math.max(0, Math.min(width, height)) * effScale;
            const side = rawSide > 0 ? Math.max(1, Math.round(rawSide * dpr)) / dpr : 0;
            const rawX = (width - side) * 0.5 + optical.dx * side;
            const rawY = (height - side) * 0.5 + optical.dy * side + baselineOffsetY;
            return {
                width: side,
                height: side,
                factor: effScale,
                x: Math.round(rawX * dpr) / dpr,
                y: Math.round(rawY * dpr) / dpr
            };
        }
        const base = TrayMetrics.opticalPlacement(bounds, width, height);
        const sideW = base.width > 0 ? Math.max(1, Math.round(base.width * dpr)) / dpr : 0;
        const sideH = base.height > 0 ? Math.max(1, Math.round(base.height * dpr)) / dpr : 0;
        return {
            width: sideW,
            height: sideH,
            factor: base.factor,
            x: Math.round(base.x * dpr) / dpr,
            y: Math.round((base.y + baselineOffsetY) * dpr) / dpr
        };
    }

    Kirigami.Icon {
        x: glyph.placement.x
        y: glyph.placement.y
        width: glyph.placement.width
        height: glyph.placement.height
        source: glyph.source
        fallback: ""
        visible: String(glyph.source || "").length > 0
        roundToIconSize: false
        isMask: true
        color: Kirigami.Theme.textColor
    }
}
