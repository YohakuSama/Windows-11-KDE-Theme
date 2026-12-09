// SPDX-License-Identifier: GPL-3.0-or-later
// System controls may use only semantically mapped original Windows artwork.
// No icon-theme lookup: missing resources must not produce Breeze/unknown.
import QtQuick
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
    readonly property string nativeSource: NativeAssets.resolveRole(roleName, locateAsset)
        || NativeAssets.resolveRole(fallbackRoleName, locateAsset)
    source: nativeSource
    fallback: ""
    visible: nativeSource.length > 0
    isMask: true
    color: foreground
    animated: false
    roundToIconSize: false
}
