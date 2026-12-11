// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "js/trayMetrics.js" as TrayMetrics
import "components/nativeAssetCache.js" as NativeAssets

// The parent is the optical slot; the child may have a larger transparent
// canvas. Apply SegoeIcons advanceWidth/bearing optical calibration for
// Windows Modern SVGs, and normalize padded legacy fallback SVGs.
Item {
    id: glyph
    property var source
    // For related states with the same canvas (e.g. volume waves), use
    // the full-state bounds to avoid changing size as the value changes.
    property var referenceSource: source
    property real baselineOffsetY: 0
    readonly property bool isWindowsModernSvg: String(source || "").indexOf("windows-modern") !== -1
    readonly property var optical: isWindowsModernSvg
        ? NativeAssets.glyphOpticalMetrics(referenceSource || source)
        : ({ scale: 1.0, dx: 0.0, dy: 0.0 })
    readonly property rect bounds: !isWindowsModernSvg && typeof Plasmoid.panelGlyphBounds === "function"
        ? Plasmoid.panelGlyphBounds(String(referenceSource || "")) : Qt.rect(0, 0, 1, 1)
    readonly property var placement: {
        if (isWindowsModernSvg) {
            const side = Math.max(0, Math.min(width, height)) * optical.scale;
            return {
                width: side,
                height: side,
                factor: optical.scale,
                x: (width - side) * 0.5 + Math.round(optical.dx * side * 2) * 0.5,
                y: (height - side) * 0.5 + Math.round(optical.dy * side * 2) * 0.5 + baselineOffsetY
            };
        }
        const base = TrayMetrics.opticalPlacement(bounds, width, height);
        return {
            width: base.width,
            height: base.height,
            factor: base.factor,
            x: base.x,
            y: base.y + baselineOffsetY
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
