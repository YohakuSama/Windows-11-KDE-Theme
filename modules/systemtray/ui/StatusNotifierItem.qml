/*
    SPDX-FileCopyrightText: 2016 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "js/funcs.js" as Funcs
import "js/trayMetrics.js" as TrayMetrics
import "components/nativeAssetCache.js" as NativeAssets

AbstractItem {
    id: taskIcon

    itemId: model?.Id ?? ""
    text: model?.Title || model?.ToolTipTitle || ""
    mainText: model?.ToolTipTitle || text
    subText: model?.ToolTipSubTitle ?? ""
    textFormat: Text.AutoText
    active: inVisibleLayout || mainText.length > 0 || subText.length > 0
    readonly property string languageLabel: inVisibleLayout
        ? Funcs.inputMethodLabel(itemId, model?.IconName || "", model?.ToolTipTitle || "") : ""
    readonly property string languageGlyphRole: {
        switch (languageLabel) {
        case "中": return "wm-ime-zh-symbolic";
        case "英": return "wm-ime-en-symbolic";
        case "简": return "wm-ime-hans-symbolic";
        case "繁": return "wm-ime-hant-symbolic";
        case "日": return "wm-ime-ja-symbolic";
        case "あ": return "wm-ime-hiragana-symbolic";
        case "한": return "wm-ime-ko-symbolic";
        default: return "";
        }
    }
    function locateAsset(rel) {
        return StandardPaths.locate(StandardPaths.GenericDataLocation, rel, StandardPaths.LocateFile);
    }
    readonly property string languageGlyphSource: {
        if (!languageGlyphRole.length) return "";
        const relative = "status/" + languageGlyphRole + ".svg";
        for (const prefix of ["windows-modern/native-assets/icons/", "icons/windows-modern/", "icons/windows-modern-light/"]) {
            const found = NativeAssets.locateCached(prefix + relative, locateAsset);
            if (found.length) return found;
        }
        return "";
    }
    readonly property int languageBoxExtent: TrayMetrics.panelImeGlyphExtent(
        taskIcon.iconContainer.height, Math.min(taskIcon.width, taskIcon.height))
    readonly property string nativeSniGlyphRole: {
        if (languageLabel.length > 0 || iconItem.textPixmap
                || taskIcon.model?.status === PlasmaCore.Types.NeedsAttentionStatus) {
            return "";
        }
        const rawName = String(taskIcon.model?.IconName || "").split("/").pop().toLowerCase()
            .replace(/\.(svgz?|png|xpm)$/, "").replace(/_+/g, "-");
        if (/^input-keyboard(?:-symbolic)?$/.test(rawName)
                || (/^fcitx5?$/i.test(taskIcon.itemId)
                    && ((!rawName && !taskIcon.model?.Icon)
                        || /^(?:org\.fcitx\.fcitx5|fcitx5?(?:-(?:kbd|noinputmethod|rime-disable(?:d)?))?)(?:-symbolic)?$/.test(rawName)))) {
            return "input-keyboard-symbolic";
        }
        if (/^system-software-update(?:-symbolic)?$/.test(rawName)) {
            return "system-software-update-symbolic";
        }
        if (/^(?:audio-input-microphone|microphone-sensitivity-(?:high|medium|low))(?:-symbolic)?$/.test(rawName)) {
            return "audio-input-microphone-symbolic";
        }
        if (/^microphone-sensitivity-muted(?:-symbolic)?$/.test(rawName)) {
            return "microphone-sensitivity-muted-symbolic";
        }
        if (/^camera-(?:web|on)(?:-symbolic)?$/.test(rawName)) {
            return "camera-web-symbolic";
        }
        if (/^camera-off(?:-symbolic)?$/.test(rawName)) {
            return "camera-off-symbolic";
        }
        if (/^(?:screen-shared|video-display)(?:-symbolic)?$/.test(rawName)) {
            return "preferences-desktop-display-symbolic";
        }
        return "";
    }
    readonly property string nativeSniGlyphSource: {
        if (!nativeSniGlyphRole.length) return "";
        for (const prefix of ["windows-modern/native-assets/icons/", "icons/windows-modern/", "icons/windows-modern-light/"]) {
            const found = NativeAssets.resolveDirectRole(
                nativeSniGlyphRole, locateAsset, ["status", "actions", "devices", "apps"], prefix);
            if (found.length) return found;
        }
        return "";
    }

    readonly property real panelDpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)
    readonly property real panelBaselineOffsetY: taskIcon.inVisibleLayout && !taskIcon.trayRoot.vertical ? (1 / panelDpr) : 0

    Kirigami.Icon {
        parent: taskIcon.iconContainer
        readonly property int maxSlotExtent: Math.min(taskIcon.width, taskIcon.height)
        readonly property int glyphExtent: taskIcon.inHiddenLayout
            ? TrayMetrics.overflowStatusGlyphExtent(taskIcon.iconContainer.height, maxSlotExtent)
            : TrayMetrics.panelStatusGlyphExtent(taskIcon.iconContainer.height, maxSlotExtent)
        readonly property var optical: NativeAssets.glyphOpticalMetrics(taskIcon.nativeSniGlyphSource || taskIcon.nativeSniGlyphRole)
        readonly property real effScale: taskIcon.inHiddenLayout ? optical.scale : 1.0
        readonly property real snappedSide: Math.max(1, Math.round(glyphExtent * effScale * taskIcon.panelDpr)) / taskIcon.panelDpr
        x: Math.round(((parent.width - snappedSide) * 0.5 + optical.dx * snappedSide) * taskIcon.panelDpr) / taskIcon.panelDpr
        y: Math.round(((parent.height - snappedSide) * 0.5 + optical.dy * snappedSide + taskIcon.panelBaselineOffsetY) * taskIcon.panelDpr) / taskIcon.panelDpr
        width: snappedSide
        height: snappedSide
        visible: taskIcon.languageLabel.length === 0 && taskIcon.nativeSniGlyphSource.length > 0
        source: taskIcon.nativeSniGlyphSource
        fallback: ""
        isMask: true
        color: Kirigami.Theme.textColor
        roundToIconSize: false
        active: false
    }

    Kirigami.Icon {
        parent: taskIcon.iconContainer
        readonly property var optical: NativeAssets.glyphOpticalMetrics(taskIcon.languageGlyphSource || taskIcon.languageGlyphRole)
        readonly property real snappedSide: Math.max(1, Math.round(taskIcon.languageBoxExtent * taskIcon.panelDpr)) / taskIcon.panelDpr
        x: Math.round(((parent.width - snappedSide) * 0.5 + optical.dx * snappedSide) * taskIcon.panelDpr) / taskIcon.panelDpr
        y: Math.round(((parent.height - snappedSide) * 0.5 + optical.dy * snappedSide + taskIcon.panelBaselineOffsetY) * taskIcon.panelDpr) / taskIcon.panelDpr
        width: snappedSide
        height: snappedSide
        visible: taskIcon.languageLabel.length > 0 && taskIcon.languageGlyphSource.length > 0
        source: taskIcon.languageGlyphSource
        fallback: ""
        isMask: true
        color: Kirigami.Theme.textColor
        roundToIconSize: false
        active: false
    }

    Text {
        parent: taskIcon.iconContainer
        anchors.centerIn: parent
        width: taskIcon.width
        height: taskIcon.height
        visible: taskIcon.languageLabel.length > 0 && taskIcon.languageGlyphSource.length === 0
        text: taskIcon.languageLabel
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: Text.FixedSize
        color: Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.weight: Font.Normal
        font.pixelSize: TrayMetrics.panelImeFontPixelSize(
            taskIcon.iconContainer.height, Math.min(taskIcon.width, taskIcon.height))
    }

    Kirigami.Icon {
        id: iconItem
        parent: taskIcon.iconContainer
        // Fcitx can publish its real submode as a padded text pixmap.
        // Keep the original content and share the known IME optical slot.
        readonly property bool textPixmap: taskIcon.inVisibleLayout
            && /^fcitx5?$/i.test(taskIcon.itemId) && !(taskIcon.model?.IconName || "")
            && !!taskIcon.model?.Icon && taskIcon.model?.status !== PlasmaCore.Types.NeedsAttentionStatus
        readonly property int maxAppExtent: Math.min(taskIcon.width, taskIcon.height)
        readonly property int sniExtent: textPixmap ? taskIcon.languageBoxExtent
            : (taskIcon.inHiddenLayout
                ? TrayMetrics.overflowAppIconExtent(parent.height, maxAppExtent)
                : TrayMetrics.panelAppIconExtent(parent.height, maxAppExtent))
        readonly property rect glyphBounds: textPixmap && typeof Plasmoid.panelPixmapGlyphBounds === "function"
            ? Plasmoid.panelPixmapGlyphBounds(taskIcon.model.Icon) : Qt.rect(0, 0, 1, 1)
        readonly property var placement: textPixmap ? TrayMetrics.opticalPlacement(glyphBounds, sniExtent, sniExtent)
            : ({x: 0, y: 0, width: sniExtent, height: sniExtent})
        readonly property real snappedW: Math.max(1, Math.round(placement.width * taskIcon.panelDpr)) / taskIcon.panelDpr
        readonly property real snappedH: Math.max(1, Math.round(placement.height * taskIcon.panelDpr)) / taskIcon.panelDpr
        x: Math.round(((parent.width - sniExtent) * 0.5 + placement.x) * taskIcon.panelDpr) / taskIcon.panelDpr
        y: Math.round(((parent.height - sniExtent) * 0.5 + placement.y) * taskIcon.panelDpr) / taskIcon.panelDpr
        width: snappedW
        height: snappedH
        roundToIconSize: false
        visible: taskIcon.languageLabel.length === 0 && taskIcon.nativeSniGlyphSource.length === 0

        source: {
            if (taskIcon.model?.status === PlasmaCore.Types.NeedsAttentionStatus) {
                if (taskIcon.model?.AttentionIcon) {
                    return taskIcon.model.AttentionIcon
                }
                if (taskIcon.model?.AttentionIconName) {
                    return taskIcon.model.AttentionIconName
                }
            }
            return taskIcon.model?.Icon || taskIcon.model?.IconName || ""
        }
        active: false
    }

    onActivated: pos => {
        if (model.ItemIsMenu) {
            Plasmoid.openContextMenu(model.DataEngineSource, pos, taskIcon);
            return;
        }

        Plasmoid.activate(model.DataEngineSource, pos, taskIcon)
    }

    onContextMenu: mouse => {
        if (mouse === null) {
            Plasmoid.openContextMenu(model.DataEngineSource, Plasmoid.popupPosition(taskIcon, taskIcon.width / 2, taskIcon.height / 2), taskIcon);
        } else {
            Plasmoid.openContextMenu(model.DataEngineSource, Plasmoid.popupPosition(taskIcon, mouse.x, mouse.y), taskIcon);
        }
    }

    onClicked: mouse => {
        const pos = Plasmoid.popupPosition(taskIcon, mouse.x, mouse.y);

        switch (mouse.button) {
        case Qt.LeftButton:
            taskIcon.activated(pos)
            break;
        case Qt.RightButton:
            Plasmoid.openContextMenu(model.DataEngineSource, pos, taskIcon);
            break;
        case Qt.MiddleButton:
            Plasmoid.secondaryActivate(model.DataEngineSource, pos)
            break;
        }
    }

    onWheel: wheel => {
        //don't send activateVertScroll with a delta of 0, some clients seem to break (kmix)
        if (wheel.angleDelta.y !== 0) {
            Plasmoid.scroll(model.DataEngineSource, wheel.angleDelta.y, "vertical")
        }
        if (wheel.angleDelta.x !== 0) {
            Plasmoid.scroll(model.DataEngineSource, wheel.angleDelta.x, "horizontal")
        }
    }
}
