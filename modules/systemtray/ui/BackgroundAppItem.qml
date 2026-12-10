/*
    SPDX-FileCopyrightText: 2016 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2025 David Redondo <kde@david-redondo.de>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.extras
import "js/trayMetrics.js" as TrayMetrics

AbstractItem {
    id: taskIcon

    itemId: model?.itemId ?? ""
    text: model?.name ?? ""
    mainText: text
    subText: model?.message ?? ""
    textFormat: Text.AutoText
    active: inVisibleLayout || mainText.length > 0 || subText.length > 0

    Kirigami.Icon {
        id: iconItem
        parent: taskIcon.iconContainer
        anchors.centerIn: iconItem.parent
        readonly property int appIconExtent: TrayMetrics.panelStatusGlyphExtent(
            iconItem.parent.height, Math.min(taskIcon.width, taskIcon.height))
        width: appIconExtent
        height: appIconExtent
        roundToIconSize: false

        source: taskIcon.model?.icon ?? ""
        active: false
    }

    onContextMenu: mouse => {
        if (mouse === null) {
            openContextMenu(Plasmoid.popupPosition(taskIcon, taskIcon.width / 2, taskIcon.height / 2));
        } else {
            openContextMenu(Plasmoid.popupPosition(taskIcon, mouse.x, mouse.y));
        }
    }

    onClicked: mouse => {
        const pos = Plasmoid.popupPosition(taskIcon, mouse.x, mouse.y);
        switch (mouse.button) {
        case Qt.LeftButton:
            taskIcon.activated(pos)
            break;
        case Qt.RightButton:
            openContextMenu(pos);
            break;
        }
    }

    function baseModelIndex() {
        const gridView = taskIcon.overflowGridView ?? taskIcon.trayRoot.hiddenLayout;
        if (!gridView || !gridView.model)
            return null;
        let index = gridView.model.index(taskIcon.index, 0);
        while (index && index.valid && index.model && index.model.hasOwnProperty("mapToSource")) {
            index = index.model.mapToSource(index);
        }
        return index;
    }

    function openContextMenu(pos = Qt.point(width/2, height/2)) {
        contextMenu.open(pos)
    }

    onActivated: pos => {
        const index = baseModelIndex();
        if (index && index.valid && index.model)
            index.model.openBackgroundApp(index);
    }

    Menu {
        id: contextMenu
        MenuItem {
            text: i18nc("@action:inmenu", "Quit %1", taskIcon.model?.name ?? "")
            icon: "application-exit"
            onClicked: {
                const index = taskIcon.baseModelIndex();
                if (index && index.valid && index.model)
                    index.model.stopBackgroundApp(index);
            }
        }
    }


}
