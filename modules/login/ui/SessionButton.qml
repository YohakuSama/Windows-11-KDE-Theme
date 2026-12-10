/*
    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2022 Aleix Pol Gonzalez <aleixpol@kde.org>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15

import org.kde.plasma.components 3.0 as PlasmaComponents
import org.kde.kirigami 2.20 as Kirigami
import org.kde.plasma.login as PlasmaLogin

import "controlMetrics.js" as ControlMetrics
import "lockMetrics.js" as LockMetrics

StatusIconButton {
    id: root
    objectName: "wmLoginSessionButton"
    icon.name: "preferences-desktop-symbolic"
    focusPolicy: Qt.TabFocus
    popupOpen: menu.opened

    property int currentIndex: PlasmaLogin.GreeterState.sessionIndex

    readonly property int currentSessionType: instantiator.model.data(
        instantiator.model.index(currentIndex, 0), PlasmaLogin.SessionModel.TypeRole)
    readonly property string currentSessionFileName: instantiator.model.data(
        instantiator.model.index(currentIndex, 0), PlasmaLogin.SessionModel.FileNameRole)

    // Count is used as instantiator may not have made items yet
    text: i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Desktop session: %1",
        instantiator.count > currentIndex && instantiator.objectAt(currentIndex)
            ? instantiator.objectAt(currentIndex).text : "")
    visible: menu.count > 1

    onClicked: {
        if (menu.opened) {
            menu.close();
        } else {
            menu.open();
        }
    }

    signal sessionChanged()

    QQC2.Menu {
        id: menu
        objectName: "wmLoginSessionMenu"
        x: root.LayoutMirroring.enabled ? root.width - width : 0
        y: -height - 8
        padding: LockMetrics.powerMenuPadding
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#F2242424"
            border.color: WinStyle.menuBorder
            border.width: 1
            radius: LockMetrics.menuRadius
        }

        Instantiator {
            id: instantiator
            model: PlasmaLogin.SessionModel
            onObjectAdded: (index, object) => menu.insertItem(index, object)
            onObjectRemoved: (index, object) => menu.removeItem(object)
            delegate: QQC2.MenuItem {
                id: sessionItem
                readonly property bool isCurrentSession: model.index === root.currentIndex
                implicitHeight: Math.max(ControlMetrics.menuItemMinimumHeight, contentRow.implicitHeight + 8)
                implicitWidth: Math.max(180, Math.min(280, contentRow.implicitWidth + 20))
                leftPadding: 10
                rightPadding: 10
                topPadding: 4
                bottomPadding: 4
                font.family: WinStyle.fontFamily
                font.pixelSize: LockMetrics.credentialFontSize
                text: model.display

                PlasmaComponents.ToolTip.text: model.comment || ""
                PlasmaComponents.ToolTip.visible: sessionItem.hovered && (model.comment || "").length > 0
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay

                background: Rectangle {
                    radius: ControlMetrics.controlCornerRadius
                    color: sessionItem.down
                        ? "#26FFFFFF"
                        : (sessionItem.highlighted || sessionItem.hovered
                            ? "#20FFFFFF"
                            : (sessionItem.isCurrentSession ? "#14FFFFFF" : "transparent"))
                    border.width: sessionItem.activeFocus ? 1 : 0
                    border.color: "#FFFFFF"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: ControlMetrics.listSelectionPillWidth
                        height: sessionItem.down
                            ? ControlMetrics.listSelectionPillPressedHeight
                            : ControlMetrics.listSelectionPillHeight
                        radius: 1.5
                        color: WinStyle.accentColor
                        visible: sessionItem.isCurrentSession
                    }
                }

                contentItem: RowLayout {
                    id: contentRow
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        text: sessionItem.text
                        font: sessionItem.font
                        color: "#FFFFFF"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        horizontalAlignment: sessionItem.mirrored ? Text.AlignRight : Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                onTriggered: {
                    root.currentIndex = model.index;
                    root.sessionChanged();
                }
            }
        }
    }

    Connections {
        target: PlasmaLogin.GreeterState

        function onSessionIndexChanged() {
            if (root.currentIndex != PlasmaLogin.GreeterState.sessionIndex) {
                root.currentIndex = PlasmaLogin.GreeterState.sessionIndex;
            }
        }
    }

    onCurrentIndexChanged: {
        PlasmaLogin.GreeterState.sessionIndex = root.currentIndex;
    }
}
