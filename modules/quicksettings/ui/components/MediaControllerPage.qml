// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.components as PlasmaComponents3
import "../lib" as Lib

Lib.Page {
    id: page
    title: i18n("Media")
    contentFillsHeight: false

    Mpris.Mpris2Model { id: playerModel }

    MediaCard {
        id: card
        embedded: true
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        playerModel: playerModel
        player: playerModel.currentPlayer
        visible: hasSession
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        Layout.topMargin: 12
        text: i18n("No media playing")
        textFormat: Text.PlainText
        opacity: 0.75
        horizontalAlignment: Text.AlignHCenter
        visible: !card.hasSession
    }
}
