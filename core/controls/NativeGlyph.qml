// SPDX-License-Identifier: GPL-3.0-or-later
// System controls may use only semantically mapped original Windows artwork.
// No icon-theme lookup: missing resources must not produce Breeze/unknown.
import QtQuick
import QtQuick.Window
import QtCore
import org.kde.kirigami as Kirigami
import "nativeAssetCache.js" as NativeAssets

Kirigami.Icon {
    id: glyph
    property string roleName: ""
    // Only use a fallback when it describes the same real device category.
    property string fallbackRoleName: ""
    property color foreground: Kirigami.Theme.textColor
    function locateAsset(rel) {
        return StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile);
    }
    readonly property real dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)
    readonly property string nativeSource: NativeAssets.resolveRole(roleName, locateAsset)
        || NativeAssets.resolveRole(fallbackRoleName, locateAsset)
    readonly property var opticalMetrics: NativeAssets.glyphOpticalMetrics(nativeSource || roleName)
    source: nativeSource
    fallback: ""
    visible: nativeSource.length > 0
    isMask: true
    color: foreground
    animated: false
    roundToIconSize: false
    transform: [
        Scale {
            origin.x: glyph.width * 0.5
            origin.y: glyph.height * 0.5
            xScale: glyph.opticalMetrics.scale
            yScale: glyph.opticalMetrics.scale
        },
        Translate {
            x: Math.round(glyph.opticalMetrics.dx * glyph.width * glyph.dpr) / glyph.dpr
            y: Math.round(glyph.opticalMetrics.dy * glyph.height * glyph.dpr) / glyph.dpr
        }
    ]
}
