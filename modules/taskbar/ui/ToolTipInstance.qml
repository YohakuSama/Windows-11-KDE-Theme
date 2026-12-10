/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>
    SPDX-FileCopyrightText: 2020-2024 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kwindowsystem
import org.kde.plasma.private.mpris as Mpris
import "controlMetrics.js" as ControlMetrics

Item {
    id: root

    required property ToolTipDelegate hostDelegate
    readonly property ToolTipDelegate toolTipDelegate: hostDelegate
    readonly property Item tasksRoot: hostDelegate.tasksRoot
    readonly property var tasksModel: hostDelegate.tasksModel
    readonly property var backend: hostDelegate.backend
    readonly property var virtualDesktopInfo: hostDelegate.virtualDesktopInfo
    readonly property var activityInfo: hostDelegate.activityInfo

    required property var model
    required property int index
    required property /*QModelIndex*/ var submodelIndex
    required property int appPid
    required property string display
    required property bool isMinimized
    required property bool isOnAllVirtualDesktops
    required property /*list<var>*/ var virtualDesktops
    required property list<string> activities
    required property rect windowGeometry

    property bool hasTrackInATitle: false
    property int orientation: ListView.Vertical

    readonly property bool thumbnailMode: toolTipDelegate.isWin && Plasmoid.configuration.showToolTips

    // Thumbnail mode, as on Windows 11: every preview has the same height and
    // the window's own shape, so a card is as wide as its thumbnail (up to
    // 16:9), and the hover highlight has the same padding on all four sides.
    readonly property int cardPadding: root.thumbnailMode ? toolTipDelegate.cardPadding : 0
    readonly property real thumbnailAspect: {
        const stream = (pipeWireLoader.item as Item)?.streamSize;   // the real picture, once it plays
        if (stream && stream.width > 0 && stream.height > 0) {
            return stream.width / stream.height;
        }
        if (windowGeometry.width > 0 && windowGeometry.height > 0) {
            return windowGeometry.width / windowGeometry.height;
        }
        return 16 / 9;
    }
    readonly property int thumbnailWidth: Math.round(Math.max(toolTipDelegate.thumbnailMinimumWidth,
        Math.min(toolTipDelegate.thumbnailMaximumWidth, toolTipDelegate.thumbnailHeight * thumbnailAspect)))

    implicitWidth: root.thumbnailMode
        ? thumbnailWidth + 2 * cardPadding
        : contentColumn.implicitWidth
    implicitHeight: contentColumn.implicitHeight + 2 * cardPadding

    ListView.onPooled: width = height = 0
    ListView.onReused: width = height = undefined

    readonly property string title: {
        if (!toolTipDelegate.isWin) {
            return toolTipDelegate.genericName;
        }

        let text = display;
        if (toolTipDelegate.isGroup && text === "") {
            return "";
        }

        if (!text.match(/\s+(—|-|–)/)) {
            return text;
        }

        text = `${(text.match(/.*(?=\s+(—|-|–))/) || [""])[0]}${(text.match(/<\d+>/) || [""]).pop()}`;

        if (text === "") {
            text = "—";
        }
        return text;
    }

    // Chromium keeps a "Stopped" MPRIS player after any tab played audio, with
    // no track title and its own logo as album art. "".includes() is true for
    // every title, so that logo covered every Chromium thumbnail. Require a
    // real track on a player that is not stopped (fix from the lofcz fork).
    readonly property bool titleIncludesTrack: {
        const player = toolTipDelegate.playerData;
        const track = player?.track ?? "";
        return !!player && player.playbackStatus !== Mpris.PlaybackStatus.Stopped
            && track.length > 0 && title.includes(track);
    }

    // Tile-wide hover tracker — passive (no button grabbing), so the existing
    // ToolTipWindowMouseArea clicks/hover pass through untouched. Drives the
    // close button visibility so the X only shows when hovering this tile.
    HoverHandler { id: tileHover }

    // The preview under the pointer is lit as a whole card, title included,
    // as on Windows 11 (it used to be a box around the thumbnail only, cut
    // off below the title). Declared before contentColumn: stays behind it.
    Rectangle {
        anchors.fill: parent
        radius: ControlMetrics.cardSurfaceRadius
        visible: root.thumbnailMode && tileHover.hovered
        color: Qt.alpha(Kirigami.Theme.textColor,
            ((hoverHandler.item as MouseArea)?.containsPress || (headerHoverHandler.item as MouseArea)?.containsPress)
                ? 0.09 : 0.06)
    }

    // Make the title clickable in both thumbnail and text-only tooltips. These overlay
    // the header but live outside contentColumn: anchoring items that a
    // layout manages is undefined behaviour (Qt warns on every tooltip).
    // Declared before contentColumn so they stack below the header's buttons.
    Loader {
        id: headerHoverHandler
        active: (root.index !== -1) && (root.thumbnailMode || !Plasmoid.configuration.showToolTips)
        x: contentColumn.x + headerItem.x
        y: contentColumn.y + headerItem.y
        width: headerItem.width
        height: headerItem.height
        sourceComponent: ToolTipWindowMouseArea {
            rootTask: toolTipDelegate.parentTask
            modelIndex: root.submodelIndex
            winId: thumbnailSourceItem.winId
        }
    }

    PlasmaExtras.Highlight {
        id: headerHoverHighlight
        x: headerHoverHandler.x
        y: headerHoverHandler.y
        width: headerHoverHandler.width
        height: headerHoverHandler.height
        visible: !root.thumbnailMode && ((headerHoverHandler.item as MouseArea)?.containsMouse ?? false)
        pressed: (headerHoverHandler.item as MouseArea)?.containsPress ?? false
        hovered: true
    }

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        anchors.margins: root.cardPadding
        spacing: Kirigami.Units.smallSpacing

        // ── Header: title spans full width, icon/close buttons positioned inside it ──
        RowLayout {
            id: headerItem
            Layout.fillWidth: true
            Layout.maximumWidth: toolTipDelegate.tooltipInstanceMaximumWidth
            Layout.alignment: Qt.AlignVCenter
            Layout.margins: root.thumbnailMode ? 0 : Kirigami.Units.gridUnit / 2
            Layout.minimumHeight: root.thumbnailMode ? toolTipDelegate.closeButtonSize : 0
            spacing: root.thumbnailMode ? Kirigami.Units.smallSpacing : 0

            // App icon — shown in thumbnail mode
            Kirigami.Icon {
                id: appIcon
                source: toolTipDelegate.icon
                roundToIconSize: false
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter
                visible: root.thumbnailMode
            }

            // Full-width text wrapper: title spans the whole available width,
            // icon and close button are anchored on top of it.
            Item {
                id: textWrapper
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: textColumn.implicitHeight

                ColumnLayout {
                    id: textColumn
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        rightMargin: (closeButton.visible ? closeButton.width : (countBadge.visible ? countBadge.width : 0))
                                    + ((closeButton.visible || countBadge.visible) ? 4 : 0)
                    }
                    spacing: 0

                    // app name — hidden in thumbnail mode
                    PlasmaComponents3.Label {
                        id: appNameHeading
                        maximumLineCount: 1
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: toolTipDelegate.appName
                        color: Kirigami.Theme.textColor
                        opacity: root.index === 0 ? 1 : 0
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize
                        visible: (text.length !== 0)
                            && (root.orientation === ListView.Horizontal || root.index === 0)
                            && !root.thumbnailMode
                        textFormat: Text.PlainText
                    }
                    // window title
                    PlasmaComponents3.Label {
                        id: winTitle
                        Layout.fillWidth: true
                        Layout.topMargin: root.thumbnailMode ? 0 : Kirigami.Units.smallSpacing
                        Layout.bottomMargin: root.thumbnailMode ? 0 : Kirigami.Units.smallSpacing
                        Layout.preferredHeight: root.thumbnailMode
                            ? implicitHeight
                            : (root.orientation === ListView.Horizontal && lineCount === 1
                                ? implicitHeight * 2
                                : implicitHeight)
                        maximumLineCount: root.thumbnailMode ? 1 : 2
                        wrapMode: root.thumbnailMode ? Text.NoWrap : Text.Wrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: LayoutMirroring.enabled ? Text.AlignRight : Text.AlignLeft
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize
                        property bool somethingVisible: (thumbnailSourceItem.visible ||
                            appNameHeading.visible || subtext.visible)
                        text: (!root.thumbnailMode && root.title === appNameHeading.text && somethingVisible)
                              ? "" : root.title
                        color: Kirigami.Theme.textColor
                        font.weight: toolTipDelegate.isGroup && Boolean(toolTipDelegate.parentTask?.model?.IsActive) && root.index == tasksModel.activeTask.row
                            ? Font.DemiBold : Kirigami.Theme.defaultFont.weight
                        visible: root.orientation === ListView.Horizontal || text.length !== 0
                        textFormat: Text.PlainText
                    }
                    // subtext
                    PlasmaComponents3.Label {
                        id: subtext
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.orientation === ListView.Horizontal && lineCount === 1
                            ? implicitHeight * 2
                            : implicitHeight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        text: toolTipDelegate.isWin ? root.generateSubText() : ""
                        color: Kirigami.Theme.textColor
                        opacity: 0.7
                        visible: !root.thumbnailMode && text.length !== 0 && text !== appNameHeading.text
                        textFormat: Text.PlainText
                    }
                }

                // Count badge — only in non-thumbnail mode
                Item {
                    id: countBadge
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: Kirigami.Units.iconSizes.smallMedium
                    height: Kirigami.Units.iconSizes.smallMedium
                    visible: !root.thumbnailMode && root.index === 0 && toolTipDelegate.smartLauncherCountVisible

                    Kirigami.Badge {
                        anchors.centerIn: parent
                        text: toolTipDelegate.smartLauncherCount > 99 ? "99+" : toolTipDelegate.smartLauncherCount.toLocaleString(Qt.locale(), 'f', 0)
                    }
                }

                // Separate the click target from the painted X. Keep the
                // header and title width fixed when the close affordance
                // fades in, so nothing shifts under the mouse.
                Item {
                    id: closeButton
                    objectName: "wmTaskPreviewClose"
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: toolTipDelegate.closeButtonSize
                    height: width
                    visible: root.thumbnailMode
                    opacity: tileHover.hovered ? 1 : 0
                    enabled: visible && tileHover.hovered
                    property bool hovered: closeMouseArea.containsMouse
                    property bool pressed: closeMouseArea.containsPress

                    function closeWindow() {
                        if (!enabled || thumbnailSourceItem.winId === undefined) return;
                        root.tasksRoot.cancelHighlightWindows();
                        root.tasksModel.requestClose(root.submodelIndex);
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: i18nc("@info:tooltip Close this window", "Close window")
                    Accessible.onPressAction: closeWindow()

                    Behavior on opacity {
                        NumberAnimation { duration: Math.min(83, Kirigami.Units.shortDuration); easing.type: Easing.OutQuad }
                    }

                    Rectangle {
                        objectName: "wmTaskPreviewCloseBackground"
                        anchors.fill: parent
                        radius: ControlMetrics.controlCornerRadius
                        color: closeButton.pressed ? "#9E1B1B"
                            : closeButton.hovered ? "#C42B1C" : "transparent"
                        Behavior on color { ColorAnimation { duration: Math.min(83, Kirigami.Units.shortDuration) } }
                    }

                    Kirigami.Icon {
                        objectName: "wmTaskPreviewCloseGlyph"
                        anchors.centerIn: parent
                        width: toolTipDelegate.closeGlyphCanvas
                        height: width
                        // Reuse the same alpha-bound normalizer as task
                        // icons; do not assume all close SVGs fill their em.
                        source: backend.normalizedPanelIcon("window-close")
                        roundToIconSize: false
                        isMask: true
                        active: false
                        color: closeButton.hovered || closeButton.pressed
                            ? "#FFFFFF" : Kirigami.Theme.textColor
                    }

                    MouseArea {
                        id: closeMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.ArrowCursor
                        onClicked: closeButton.closeWindow()
                    }
                }
            }
        }

        // ── Thumbnail container ──
        Item {
            id: thumbnailSourceItem

            readonly property real thumbnailImplicitWidth: {
                if (!root.thumbnailMode) return 0
                return toolTipDelegate.tooltipInstanceMaximumWidth
            }

            // Window-shaped. All previews share one height (a group's row
            // stays even); a window wider than 16:9 is letterboxed.
            Layout.preferredWidth: root.thumbnailWidth
            Layout.preferredHeight: toolTipDelegate.thumbnailHeight
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 0

            clip: true
            visible: root.thumbnailMode

            readonly property /*undefined|WId where WId = int|string*/ var winId:
                toolTipDelegate.isWin ? toolTipDelegate.windows[root.index] : undefined

             Loader {
                id: pipeWireLoader
                anchors.fill: hoverHandler
                anchors.margins: 0

                active: Plasmoid.configuration.showToolTips
                    && !root.toolTipDelegate.isLauncher
                    && !albumArtImage.visible
                    && root.index !== -1
                asynchronous: true

                function syncSource(): void {
                    if (!active) {
                        source = "";
                        return;
                    }
                    if (item === null && status !== Loader.Loading) {
                        setSource("PipeWireThumbnail.qml", {
                            winId: Qt.binding(() => thumbnailSourceItem.winId),
                        });
                    }
                }

                onActiveChanged: syncSource()
                Component.onCompleted: syncSource()
            }

            Loader {
                active: Plasmoid.configuration.showToolTips
                    && albumArtImage.visible
                    && albumArtImage.status === Image.Ready
                    && root.index !== -1
                asynchronous: true
                visible: active
                anchors.centerIn: hoverHandler

                sourceComponent: ShaderEffect {
                    id: albumArtBackground
                    readonly property Image source: albumArtImage

                    readonly property real scaleFactor: Math.max(hoverHandler.width / source.paintedWidth, hoverHandler.height / source.paintedHeight)
                    width: Math.round(source.paintedWidth * scaleFactor)
                    height: Math.round(source.paintedHeight * scaleFactor)
                    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                    opacity: 0.25
                    layer.effect: GE.FastBlur {
                        source: albumArtBackground
                        anchors.fill: source
                        radius: 30
                    }
                }
            }

            Image {
                id: albumArtImage
                readonly property bool available: status === Image.Ready
                    && !!toolTipDelegate.playerData
                    && toolTipDelegate.playerData.playbackStatus !== Mpris.PlaybackStatus.Stopped
                    && (toolTipDelegate.playerData.track ?? "").length > 0
                    && (!(toolTipDelegate.isGroup || backend.applicationCategories(toolTipDelegate.launcherUrl).includes("WebBrowser")) || root.titleIncludesTrack)

                anchors.fill: hoverHandler
                anchors.margins: 1
                sourceSize: Qt.size(Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                                    Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))

                asynchronous: true
                retainWhileLoading: true
                source: toolTipDelegate.playerData?.artUrl ?? ""
                fillMode: Image.PreserveAspectFit
                visible: available
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Math.min(Kirigami.Units.iconSizes.large, parent.width, parent.height)
                height: width
                roundToIconSize: false
                source: toolTipDelegate.icon
                visible: root.thumbnailMode && !albumArtImage.visible && !(pipeWireLoader.item?.hasThumbnail ?? false)
            }

            Loader {
                id: hoverHandler
                active: root.index !== -1
                anchors.fill: parent
                sourceComponent: ToolTipWindowMouseArea {
                    rootTask: toolTipDelegate.parentTask
                    modelIndex: root.submodelIndex
                    winId: thumbnailSourceItem.winId
                }
            }
        }

        RowLayout {
            id: mediaControlsRow
            readonly property bool hasMprisControls: !!root.toolTipDelegate.playerData
                && root.toolTipDelegate.playerData.playbackStatus !== Mpris.PlaybackStatus.Stopped
                && (root.toolTipDelegate.playerData.canControl ?? false)
            readonly property bool hasAudioMuteControl: !!root.toolTipDelegate.parentTask
                && (root.toolTipDelegate.parentTask.playingAudio || root.toolTipDelegate.parentTask.muted)
            visible: Plasmoid.configuration.tooltipControls
                && root.index === 0
                && (hasMprisControls || hasAudioMuteControl)
            Layout.fillWidth: true
            Layout.maximumWidth: root.thumbnailMode ? root.thumbnailWidth : root.toolTipDelegate.tooltipInstanceMaximumWidth
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            PlayerController {
                Layout.fillWidth: true
                visible: mediaControlsRow.hasMprisControls
                playerData: root.toolTipDelegate.playerData
            }

            Item {
                Layout.fillWidth: true
                visible: !mediaControlsRow.hasMprisControls
            }

            PlasmaComponents3.ToolButton {
                visible: mediaControlsRow.hasAudioMuteControl
                readonly property bool taskMuted: root.toolTipDelegate.parentTask?.muted ?? false
                icon.name: taskMuted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                display: PlasmaComponents3.AbstractButton.IconOnly
                Accessible.name: taskMuted ? i18nc("@action:button", "Unmute") : i18nc("@action:button", "Mute")
                onClicked: root.toolTipDelegate.parentTask?.toggleMuted()
            }
        }
    }

    function generateSubText(): string {
        const subTextEntries = [];

        if (!Plasmoid.configuration.showOnlyCurrentDesktop && virtualDesktopInfo.numberOfDesktops > 1) {
            if (!isOnAllVirtualDesktops && virtualDesktops.length > 0) {
                const virtualDesktopNameList = virtualDesktops.map(virtualDesktop => {
                    const index = virtualDesktopInfo.desktopIds.indexOf(virtualDesktop);
                    return virtualDesktopInfo.desktopNames[index];
                });

                subTextEntries.push(i18nc("Comma-separated list of desktops", "On %1",
                    virtualDesktopNameList.join(", ")));
            } else if (isOnAllVirtualDesktops) {
                subTextEntries.push(i18nc("Comma-separated list of desktops", "Pinned to all desktops"));
            }
        }

        if (activities.length === 0 && activityInfo.numberOfRunningActivities > 1) {
            subTextEntries.push(i18nc("Which virtual desktop a window is currently on",
                "Available on all activities"));
        } else if (activities.length > 0) {
            const activityNames = activities
                .filter(activity => activity !== activityInfo.currentActivity)
                .map(activity => activityInfo.activityName(activity))
                .filter(activityName => activityName !== "");

            if (Plasmoid.configuration.showOnlyCurrentActivity) {
                if (activityNames.length > 0) {
                    subTextEntries.push(i18nc("Activities a window is currently on (apart from the current one)",
                        "Also available on %1", activityNames.join(", ")));
                }
            } else if (activityNames.length > 0) {
                subTextEntries.push(i18nc("Which activities a window is currently on",
                    "Available on %1", activityNames.join(", ")));
            }
        }

        return subTextEntries.join("\n");
    }
}
