/*
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import Qt5Compat.GraphicalEffects

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.mpris as Mpris
import "controlMetrics.js" as ControlMetrics

Item {
    id: controlsRoot
    objectName: "wmLockMediaControls"
    signal interactionStarted()
    property bool highContrast: false

    visible: instantiator.count > 0
    width: 340
    implicitWidth: 340
    implicitHeight: mediaStack.implicitHeight

    component MediaTransportButton: QQC2.ToolButton {
        id: btn
        property string primaryRole: ""
        property string fallbackRole: ""
        implicitWidth: 32
        implicitHeight: 32
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        Layout.alignment: Qt.AlignVCenter
        padding: 0
        flat: true
        focusPolicy: Qt.TabFocus
        display: QQC2.AbstractButton.IconOnly
        Accessible.name: text

        readonly property bool activeFill: controlsRoot.highContrast && (btn.hovered || btn.down)

        background: Rectangle {
            radius: ControlMetrics.controlCornerRadius
            color: {
                if (!btn.enabled)
                    return "transparent";
                if (controlsRoot.highContrast)
                    return (btn.hovered || btn.down) ? "#1AEBFF" : "#000000";
                if (btn.down)
                    return "#33FFFFFF";
                if (btn.hovered)
                    return "#20FFFFFF";
                return "transparent";
            }
            border.width: controlsRoot.highContrast ? 1 : (btn.activeFocus ? 1 : 0)
            border.color: "#FFFFFF"
            Behavior on color {
                enabled: Kirigami.Units.shortDuration > 0
                ColorAnimation { duration: ControlMetrics.microInteractionDuration }
            }
        }

        contentItem: Item {
            NativeGlyph {
                anchors.centerIn: parent
                width: 16
                height: 16
                roleName: btn.primaryRole
                fallbackRoleName: btn.fallbackRole
                foreground: btn.activeFill ? "#000000" : "#FFFFFF"
                opacity: btn.enabled ? 1.0 : 0.38
            }
        }

        PlasmaComponents3.ToolTip.text: btn.text
        PlasmaComponents3.ToolTip.visible: btn.hovered && btn.text.length > 0
        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    Column {
        id: mediaStack
        width: parent.width
        spacing: 8

        Repeater {
            id: instantiator
            model: Mpris.MultiplexerModel { }

            Rectangle {
                id: mediaCard
                objectName: "wmLockMediaCard"
                width: 340
                height: 68
                radius: ControlMetrics.overlayCornerRadius
                color: controlsRoot.highContrast ? "#000000" : "#D9202020"
                border.width: controlsRoot.highContrast ? 2 : 1
                border.color: controlsRoot.highContrast ? "#FFFFFF" : "#3F3F3F"
                enabled: model.canControl

                RowLayout {
                    id: controlsRow
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 12

                    Rectangle {
                        id: artworkFrame
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        Layout.alignment: Qt.AlignVCenter
                        radius: 4
                        color: controlsRoot.highContrast ? "#1AFFFFFF" : "#18FFFFFF"

                        NativeGlyph {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            roleName: "wm-start-music-symbolic"
                            foreground: controlsRoot.highContrast ? "#FFFFFF" : "#C5C5C5"
                            visible: albumArt.status !== Image.Ready
                        }

                        Image {
                            id: albumArt
                            objectName: "wmLockMediaAlbumArt"
                            anchors.fill: parent
                            readonly property real dpr: Math.max(1,
                                Window.window ? Window.window.devicePixelRatio : Screen.devicePixelRatio)
                            source: model.artUrl || ""
                            sourceSize: Qt.size(Math.max(1, Math.ceil(44 * dpr)),
                                                Math.max(1, Math.ceil(44 * dpr)))
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                            layer.enabled: visible
                                && GraphicsInfo.api !== GraphicsInfo.Software
                                && (Window.window ? Window.window.visible : true)
                            layer.effect: OpacityMask {
                                maskSource: Rectangle {
                                    width: albumArt.width
                                    height: albumArt.height
                                    radius: 4
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            objectName: "wmLockMediaTitle"
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: "#FFFFFF"
                            maximumLineCount: 1
                            text: model.track && model.track.length > 0
                                ? model.track
                                : (model.playbackStatus > Mpris.PlaybackStatus.Stopped
                                    ? i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "No title")
                                    : i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "No media playing"))
                            textFormat: Text.PlainText
                            wrapMode: Text.NoWrap
                        }

                        Text {
                            objectName: "wmLockMediaArtist"
                            Layout.fillWidth: true
                            visible: text.length > 0
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 12
                            font.weight: Font.Normal
                            color: controlsRoot.highContrast ? "#FFFFFF" : "#C5C5C5"
                            text: model.artist || model.identity || ""
                            textFormat: Text.PlainText
                            maximumLineCount: 1
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        MediaTransportButton {
                            objectName: "wmLockMediaPrevious"
                            visible: model.canGoPrevious || model.canGoNext
                            enabled: model.canGoPrevious
                            primaryRole: LayoutMirroring.enabled ? "wm-media-next-symbolic" : "wm-media-previous-symbolic"
                            fallbackRole: LayoutMirroring.enabled ? "media-skip-forward-symbolic" : "media-skip-backward-symbolic"
                            text: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button Accessible only", "Previous track")
                            onClicked: {
                                controlsRoot.interactionStarted();
                                model.container.Previous();
                            }
                        }

                        MediaTransportButton {
                            objectName: "wmLockMediaPlayPause"
                            primaryRole: model.playbackStatus === Mpris.PlaybackStatus.Playing
                                ? "wm-media-pause-symbolic" : "wm-media-play-symbolic"
                            fallbackRole: model.playbackStatus === Mpris.PlaybackStatus.Playing
                                ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                            text: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button Accessible only", "Play or Pause media")
                            onClicked: {
                                controlsRoot.interactionStarted();
                                model.container.PlayPause();
                            }
                        }

                        MediaTransportButton {
                            objectName: "wmLockMediaNext"
                            visible: model.canGoPrevious || model.canGoNext
                            enabled: model.canGoNext
                            primaryRole: LayoutMirroring.enabled ? "wm-media-previous-symbolic" : "wm-media-next-symbolic"
                            fallbackRole: LayoutMirroring.enabled ? "media-skip-backward-symbolic" : "media-skip-forward-symbolic"
                            text: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button Accessible only", "Next track")
                            onClicked: {
                                controlsRoot.interactionStarted();
                                model.container.Next();
                            }
                        }
                    }
                }
            }
        }
    }
}
