// SPDX-License-Identifier: GPL-3.0-or-later
// One live MPRIS session, shared by the Quick Settings card and media page.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.mpris as Mpris
import "../js/colorType.js" as ColorType
import "../js/mediaSource.js" as MediaSource
import "../js/trayMetrics.js" as TrayMetrics
import "../js/controlMetrics.js" as ControlMetrics

Rectangle {
    id: card
    objectName: "wmMediaCard"
    property var player: null
    property var playerModel: null
    property real uiScale: 1
    property bool acrylic: false
    property bool embedded: false
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool hasSession: !!player && (playing ||
        player.playbackStatus === Mpris.PlaybackStatus.Paused || String(player.track || "").length > 0)
    readonly property string trackName: player ? String(player.track || "") : ""
    readonly property string artistName: player ? String(player.artist || "") : ""
    readonly property var sourceInfo: MediaSource.describe(player ? player.identity : "",
        player ? player.desktopEntry : "", player ? player.iconName : "")
    readonly property string applicationName: sourceInfo.name
    readonly property string applicationIcon: sourceInfo.icon
    readonly property bool canRaisePlayer: !!player && !!player.canRaise
    readonly property bool dark: ColorType.isDark(Kirigami.Theme.backgroundColor)
    readonly property color foreground: Kirigami.Theme.textColor
    // ControlCenter styles use the native Acrylic fallback for opaque cards.
    readonly property color surfaceColor: acrylic
        ? ColorType.cardFill(dark, true) : ColorType.popupSurface(dark)
    readonly property color outlineColor: ColorType.cardBorder(dark)

    Instantiator {
        id: playerTracker
        active: card.playerModel !== null
        model: card.playerModel
        delegate: QtObject {
            required property int index
            required property bool isMultiplexer
            required property var container
        }
    }

    readonly property var playerRows: {
        const rows = [];
        for (let i = 0; i < playerTracker.count; ++i) {
            const entry = playerTracker.objectAt(i);
            if (entry && !entry.isMultiplexer && entry.container)
                rows.push({ modelIndex: entry.index, container: entry.container });
        }
        return rows;
    }
    readonly property bool multiplePlayers: playerRows.length > 1
    readonly property int activePlayerSlot: {
        if (!player || playerRows.length === 0)
            return 0;
        for (let i = 0; i < playerRows.length; ++i) {
            const candidate = playerRows[i].container;
            if (candidate === player
                || (playerModel && Number(playerModel.currentIndex) === playerRows[i].modelIndex)
                || (candidate.identity === player.identity && candidate.desktopEntry === player.desktopEntry)) {
                return i;
            }
        }
        return 0;
    }

    implicitWidth: Math.round(TrayMetrics.quickPanelWidth * uiScale)
    implicitHeight: Math.round(TrayMetrics.mediaCardHeight * uiScale)
    radius: embedded ? 0 : Math.round(ControlMetrics.cardSurfaceRadius * uiScale)
    color: embedded ? "transparent" : surfaceColor
    border.width: embedded ? 0 : 1
    border.color: outlineColor

    function raisePlayer() {
        if (player && player.canRaise)
            player.Raise();
    }

    function stepPlayer(delta) {
        if (!playerModel || playerRows.length <= 1)
            return;
        const nextSlot = (activePlayerSlot + delta + playerRows.length) % playerRows.length;
        playerModel.currentIndex = playerRows[nextSlot].modelIndex;
    }

    function previous() {
        if (player && player.canGoPrevious) player.Previous();
    }
    function next() {
        if (player && player.canGoNext) player.Next();
    }
    function togglePlayback() {
        if (!player) return;
        if (playing && player.canPause) player.Pause();
        else if (!playing && player.canPlay) player.Play();
    }

    component Transport: QQC2.ToolButton {
        id: control
        required property string kind
        readonly property string nativeRole: kind === "previous" ? "wm-media-previous-symbolic"
            : kind === "next" ? "wm-media-next-symbolic"
            : kind === "pause" ? "wm-media-pause-symbolic" : "wm-media-play-symbolic"
        implicitWidth: Math.max(1, Math.round(TrayMetrics.mediaButtonExtent * card.uiScale))
        implicitHeight: implicitWidth
        padding: 0
        // The 26H2 Previous/Next template references IconRepeatButtonStyle.
        // Use the XAML RepeatButton defaults; no shell-specific delay or
        // interval has been decoded. Play/Pause must never auto-repeat.
        autoRepeat: kind === "previous" || kind === "next"
        autoRepeatDelay: 250
        autoRepeatInterval: 250
        display: QQC2.AbstractButton.IconOnly
        background: Rectangle {
            radius: ControlMetrics.controlCornerRadius
            color: Qt.rgba(card.foreground.r, card.foreground.g, card.foreground.b,
                           control.down ? 0.12 : control.hovered || control.activeFocus ? 0.07 : 0)
        }
        contentItem: Item {
            NativeGlyph {
                objectName: "wmMediaTransportGlyph"
                anchors.centerIn: parent
                width: Math.max(1, Math.round(TrayMetrics.mediaGlyphExtent * card.uiScale))
                height: width
                opacity: control.enabled ? 1 : 0.32
                roleName: control.nativeRole
                foreground: card.foreground
            }
        }
    }

    component SessionNavButton: QQC2.ToolButton {
        id: navControl
        required property bool forward
        implicitWidth: Math.max(20, Math.round(24 * card.uiScale))
        implicitHeight: implicitWidth
        padding: 0
        display: QQC2.AbstractButton.IconOnly
        background: Rectangle {
            radius: ControlMetrics.controlCornerRadius
            color: Qt.rgba(card.foreground.r, card.foreground.g, card.foreground.b,
                           navControl.down ? 0.12 : navControl.hovered || navControl.activeFocus ? 0.07 : 0)
        }
        contentItem: Item {
            NativeGlyph {
                anchors.centerIn: parent
                width: Math.max(11, Math.round(14 * card.uiScale))
                height: width
                roleName: (navControl.forward !== navControl.mirrored)
                    ? "go-next-symbolic" : "go-previous-symbolic"
                foreground: card.foreground
                opacity: 0.85
            }
        }
        PlasmaComponents3.ToolTip {
            text: navControl.text
            visible: navControl.hovered
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.round(TrayMetrics.quickContentInset * card.uiScale)
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: Math.round(14 * card.uiScale)
        anchors.bottomMargin: Math.round(14 * card.uiScale)
        spacing: Math.round(8 * card.uiScale)

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(24 * card.uiScale)
            spacing: Math.round(4 * card.uiScale)

            Item {
                id: sourceHeaderButton
                objectName: "wmMediaSourceHeader"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(24 * card.uiScale)
                activeFocusOnTab: card.canRaisePlayer
                Accessible.role: card.canRaisePlayer ? Accessible.Button : Accessible.StaticText
                Accessible.name: card.applicationName
                Accessible.onPressAction: if (card.canRaisePlayer) card.raisePlayer()
                Keys.onReturnPressed: event => { if (card.canRaisePlayer && !event.isAutoRepeat) card.raisePlayer(); }
                Keys.onEnterPressed: event => { if (card.canRaisePlayer && !event.isAutoRepeat) card.raisePlayer(); }
                Keys.onSpacePressed: event => { if (card.canRaisePlayer && !event.isAutoRepeat) card.raisePlayer(); }

                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.leftMargin: -Math.round(4 * card.uiScale)
                    width: Math.min(parent.width + Math.round(8 * card.uiScale),
                        sourceHeaderRow.implicitWidth + Math.round(10 * card.uiScale))
                    radius: ControlMetrics.controlCornerRadius
                    visible: card.canRaisePlayer
                    color: Qt.rgba(card.foreground.r, card.foreground.g, card.foreground.b,
                        sourceMouse.containsPress ? 0.11
                            : (sourceMouse.containsMouse || sourceHeaderButton.activeFocus) ? 0.065 : 0)
                }

                RowLayout {
                    id: sourceHeaderRow
                    anchors.fill: parent
                    spacing: Math.round(8 * card.uiScale)

                    Kirigami.Icon {
                        objectName: "wmMediaSourceIcon"
                        Layout.preferredWidth: Math.round(18 * card.uiScale)
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.alignment: Qt.AlignVCenter
                        source: card.applicationIcon
                        fallback: card.sourceInfo.fallback
                        roundToIconSize: false
                        animated: false
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: card.foreground
                        objectName: "wmMediaSourceName"
                        text: card.applicationName
                        textFormat: Text.PlainText
                        font.pixelSize: Math.round(12 * card.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: sourceMouse
                    anchors.fill: parent
                    enabled: card.canRaisePlayer
                    hoverEnabled: card.canRaisePlayer
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: card.raisePlayer()
                }
            }

            RowLayout {
                visible: card.multiplePlayers
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * card.uiScale)

                SessionNavButton {
                    objectName: "wmMediaPrevPlayer"
                    forward: false
                    text: i18n("Previous media player")
                    Accessible.name: text
                    onClicked: card.stepPlayer(-1)
                }

                SessionNavButton {
                    objectName: "wmMediaNextPlayer"
                    forward: true
                    text: i18n("Next media player")
                    Accessible.name: text
                    onClicked: card.stepPlayer(1)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Math.round(12 * card.uiScale)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(3 * card.uiScale)
                Text {
                    Layout.fillWidth: true
                    color: card.foreground
                    text: card.trackName || i18n("Unknown track")
                    textFormat: Text.PlainText
                    font.pixelSize: Math.round(14 * card.uiScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: card.artistName.length > 0
                    color: card.foreground
                    text: card.artistName
                    textFormat: Text.PlainText
                    font.pixelSize: Math.round(12 * card.uiScale)
                    elide: Text.ElideRight
                }
            }
            Rectangle {
                id: artwork
                Layout.preferredWidth: Math.round(60 * card.uiScale)
                Layout.preferredHeight: Layout.preferredWidth
                radius: 4
                color: Qt.rgba(card.foreground.r, card.foreground.g, card.foreground.b, 0.08)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Math.round(26 * card.uiScale)
                    height: width
                    source: "audio-x-generic-symbolic"
                    visible: albumImage.status !== Image.Ready
                    isMask: true
                    color: card.foreground
                    opacity: 0.6
                }
                Image {
                    id: albumImage
                    objectName: "wmMediaAlbumArt"
                    anchors.fill: parent
                    anchors.margins: 1
                    readonly property real dpr: Math.max(1, Number(card.Window.window?.devicePixelRatio) || 1)
                    readonly property int targetExtent: Math.max(1,
                        Math.ceil(Math.max(width, height, Math.round(58 * card.uiScale)) * dpr))
                    source: card.player ? card.player.artUrl || "" : ""
                    sourceSize: Qt.size(targetExtent, targetExtent)
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    layer.enabled: visible && GraphicsInfo.api !== GraphicsInfo.Software
                        && card.Window.window !== null && card.Window.window.visible
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: albumImage.width
                            height: albumImage.height
                            radius: Math.max(0, artwork.radius - 1)
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            layoutDirection: Qt.LeftToRight
            spacing: 0
            Transport {
                objectName: "wmMediaPrevious"
                kind: "previous"
                text: i18n("Previous track")
                Accessible.name: text
                enabled: !!card.player && card.player.canGoPrevious
                onClicked: card.previous()
            }
            Transport {
                objectName: "wmMediaPlayPause"
                Layout.leftMargin: Math.round(TrayMetrics.mediaPlayPauseMargin * card.uiScale)
                Layout.rightMargin: Layout.leftMargin
                kind: card.playing ? "pause" : "play"
                text: card.playing ? i18n("Pause") : i18n("Play")
                Accessible.name: text
                enabled: !!card.player && (card.playing ? card.player.canPause : card.player.canPlay)
                onClicked: card.togglePlayback()
            }
            Transport {
                objectName: "wmMediaNext"
                kind: "next"
                text: i18n("Next track")
                Accessible.name: text
                enabled: !!card.player && card.player.canGoNext
                onClicked: card.next()
            }
        }
    }
}
