/*
 * SPDX-FileCopyrightText: 2026 Jeysef
 * SPDX-FileCopyrightText: Oliver Beard
 * SPDX-FileCopyrightText: David Edmundson
 *
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15 as QQC2

import org.kde.kirigami 2.20 as Kirigami
import org.kde.breeze.components as BreezeComponents
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator

import org.kde.plasma.login as PlasmaLogin
import "lockMetrics.js" as LockMetrics

Item {
    id: root
    anchors.fill: parent

    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software

    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
    Kirigami.Theme.inherit: false

    property string notificationMessage
    property bool loginSucceeded: false
    property string welcomeName: ""
    property url welcomeImage: ""
    property real welcomeAvatarTop: -1

    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }

    BreezeComponents.RejectPasswordAnimation {
        id: rejectPasswordAnimation
        target: mainStack
    }

    // Plasma Login 6.8: the event filter is a QML type (it was a context
    // property, greeterEventFilter, up to 6.6).
    PlasmaLogin.GreeterEventFilter {
        window: root.Window.window

        onKeyPressed: {
            // callLater, as otherwise 'enter' key press would arrive after waking
            // and the uiVisible check would pass and a login attempt would be made
            Qt.callLater(() => PlasmaLogin.GreeterState.activateWindow(loginScreenRoot.Window.window));
        }

        onEscapeKeyPressed: {
            PlasmaLogin.GreeterState.timeoutWindow(loginScreenRoot.Window.window);
            PlasmaLogin.GreeterState.clearPasswords();
        }
    }

    // ── Background dimming overlay ──
    // The greeter window is transparent (set in main.cpp). PLM's wallpaper
    // plugin renders behind it and is blurred via BlurScreenBridge when the UI
    // is visible. We only add a Win11-style dark dimming overlay on top.
    Rectangle {
        anchors.fill: parent
        color: WinStyle.dimOverlayColor
        opacity: loginScreenRoot.uiVisible ? WinStyle.dimOverlayOpacity : 0.0
        z: -1

        Behavior on opacity {
            enabled: Kirigami.Units.shortDuration > 0
            NumberAnimation {
                duration: 250
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0, 1, 1, 1]
            }
        }
    }

    MouseArea {
        id: loginScreenRoot
        anchors.fill: parent
        hoverEnabled: true

        property bool uiVisible: PlasmaLogin.GreeterState.activeWindow === Window.window

        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor

        onPressed: PlasmaLogin.GreeterState.activateWindow(Window.window);
        onPositionChanged: PlasmaLogin.GreeterState.activateWindow(Window.window);

        // ── Clock ──
        WinClock {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: parent.height * LockMetrics.clockTopRatio
            uiVisible: loginScreenRoot.uiVisible
        }

        // ── Main login stack ──
        QQC2.StackView {
            id: mainStack
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Math.min(parent.height * 0.10,
                Math.max(0, (parent.height - mainStack.height) / 2 - 16))

            width: Math.min(parent.width * 0.9, 480)
            height: Math.min(parent.height * 0.8, 600)

            focus: true
            hoverEnabled: true
            enabled: !root.loginSucceeded

            readonly property bool credentialActive: loginScreenRoot.uiVisible && !root.loginSucceeded
            property real credentialOffsetY: credentialActive ? 0 : 24
            transform: Translate { y: mainStack.credentialOffsetY }
            visible: opacity > 0.001
            opacity: credentialActive ? 1 : 0
            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
            Behavior on credentialOffsetY {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }

            Connections {
                target: PlasmaLogin.GreeterState

                function onLoginStateChanged() {
                    switch (PlasmaLogin.GreeterState.loginState) {
                        case PlasmaLogin.GreeterState.LoginState.UserList:
                            if (mainStack.depth !== 2) {
                                return; /* already showing user list */
                            }
                            mainStack.pop();
                            return;
                        case PlasmaLogin.GreeterState.LoginState.UserPrompt:
                            if (mainStack.depth !== 1) {
                                return; /* already showing user prompt */
                            }
                            mainStack.push(userPromptComponent);
                            return;
                    }
                }
            }

            initialItem: Login {
                id: userListComponent
                userListModel: PlasmaLogin.UserModel
                loginScreenUiVisible: loginScreenRoot.uiVisible

                customErrorMessage: {
                    const parts = [];
                    if (capsLockState.locked) {
                        parts.push(i18nd("plasma_login", "Caps Lock is on"));
                    }
                    if (root.notificationMessage) {
                        parts.push(root.notificationMessage);
                    }
                    return parts.join(" \u2022 ");
                }

                onLoginRequest: (username, password) => root.handleLoginRequest(username, password)
            }

            readonly property real zoomFactor: 1.5

            popEnter: Transition {
                ScaleAnimator { from: mainStack.zoomFactor; to: 1; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
                OpacityAnimator { from: 0; to: 1; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
            }
            popExit: Transition {
                ScaleAnimator { from: 1; to: 1 / mainStack.zoomFactor; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
                OpacityAnimator { from: 1; to: 0; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
            }
            pushEnter: Transition {
                ScaleAnimator { from: 1 / mainStack.zoomFactor; to: 1; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
                OpacityAnimator { from: 0; to: 1; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
            }
            pushExit: Transition {
                ScaleAnimator { from: 1; to: mainStack.zoomFactor; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
                OpacityAnimator { from: 1; to: 0; duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic }
            }
        }

        Component {
            id: userPromptComponent

            Login {
                showUsernamePrompt: true
                loginScreenUiVisible: loginScreenRoot.uiVisible

                customErrorMessage: {
                    const parts = [];
                    if (capsLockState.locked) {
                        parts.push(i18nd("plasma_login", "Caps Lock is on"));
                    }
                    if (root.notificationMessage) {
                        parts.push(root.notificationMessage);
                    }
                    return parts.join(" \u2022 ");
                }

                userListModel: ListModel {
                    ListElement { realName: ""; icon: "" }
                    Component.onCompleted: {
                        setProperty(0, "realName", i18nd("plasma_login", "Type in Username and Password"));
                        setProperty(0, "icon", Qt.resolvedUrl("faces/.face.icon").toString());
                    }
                }

                onLoginRequest: (username, password) => root.handleLoginRequest(username, password)
            }
        }

        // Show only after the real authenticator reports success. The
        // backend owns session startup and is never delayed by this view.
        SignInWelcome {
            anchors.fill: mainStack
            visible: root.loginSucceeded && loginScreenRoot.uiVisible
            avatarTop: root.welcomeAvatarTop
            accountName: root.welcomeName
            accountImage: root.welcomeImage
            message: i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Welcome")
        }

        // ── Bottom-left user switcher ──
        WinUserSwitcher {
            id: userListSwitcher
            anchors {
                left: parent.left
                bottom: footer.top
                leftMargin: Kirigami.Units.largeSpacing * 2
                bottomMargin: Kirigami.Units.largeSpacing
            }
            model: PlasmaLogin.UserModel
            uiVisible: loginScreenRoot.uiVisible && !root.loginSucceeded
            width: Math.max(0, Math.min(180, parent.width - 2 * anchors.leftMargin))
            maximumHeight: Math.max(0, Math.min(parent.height * 0.25, footer.y - anchors.bottomMargin))
        }

        // The idle clock screen retains live network and battery status (26H2 LockApp).
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: LockMetrics.footerMargin
            spacing: LockMetrics.footerSpacing
            visible: !loginScreenRoot.uiVisible && !root.loginSucceeded

            Loader {
                active: !loginScreenRoot.uiVisible && !root.loginSucceeded
                visible: active && status === Loader.Ready
                anchors.verticalCenter: parent.verticalCenter
                source: "NetworkStatusIcon.qml"
            }

            Loader {
                active: !loginScreenRoot.uiVisible && !root.loginSucceeded
                visible: active && status === Loader.Ready && item && item.available
                anchors.verticalCenter: parent.verticalCenter
                source: "BatteryStatusIcon.qml"
            }
        }

        // ── Footer ──
        RowLayout {
            id: footer
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: LockMetrics.footerMargin
            spacing: LockMetrics.footerSpacing
            enabled: loginScreenRoot.uiVisible && !root.loginSucceeded
            visible: opacity > 0.001
            opacity: loginScreenRoot.uiVisible && !root.loginSucceeded ? 1 : 0

            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }

            KeyboardButton { id: keyboardButton }

            SessionButton {
                id: sessionButton
                onSessionChanged: mainStack.currentItem?.focusFirstVisibleFormControl();
                Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true }

            // Live network state (gated to active prompt so it isn't loaded twice alongside idle Row).
            Loader {
                active: loginScreenRoot.uiVisible && !root.loginSucceeded
                source: "NetworkStatusIcon.qml"
                visible: active && status === Loader.Ready
                Layout.alignment: Qt.AlignVCenter
            }

            Loader {
                id: virtualKeyboardLoader
                active: loginScreenRoot.uiVisible && !root.loginSucceeded
                source: "VirtualKeyboardButton.qml"
                visible: active && status === Loader.Ready && item && item.available
                Layout.alignment: Qt.AlignVCenter
            }
            Connections {
                target: virtualKeyboardLoader.item
                ignoreUnknownSignals: true
                // Keep typing going to the password box, not the button.
                function onClicked() {
                    mainStack.currentItem?.focusFirstVisibleFormControl();
                }
            }

            Loader {
                active: loginScreenRoot.uiVisible && !root.loginSucceeded
                source: "BatteryStatusIcon.qml"
                visible: active && status === Loader.Ready && item && item.available
                Layout.alignment: Qt.AlignVCenter
            }

            WinFooterButton {
                id: powerButton
                iconName: "system-shutdown-symbolic"
                popupOpen: powerMenu.opened
                text: i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Power")
                onClicked: {
                    if (powerMenu.opened)
                        powerMenu.close();
                    else
                        powerMenu.open();
                }

                WinPowerMenu {
                    id: powerMenu
                    x: powerButton.LayoutMirroring.enabled ? 0 : parent.width - width
                    y: -height - 8
                }
            }
        }
    }

    // The session comes from GreeterState.sessionIndex (set by SessionButton).
    function handleLoginRequest(username, password) {
        root.notificationMessage = "";
        root.welcomeName = mainStack.currentItem?.accountName || username;
        root.welcomeImage = mainStack.currentItem?.accountImage || "";
        const current = mainStack.currentItem;
        root.welcomeAvatarTop = current && typeof current.avatarTopIn === "function"
            ? current.avatarTopIn(mainStack) : -1;
        PlasmaLogin.GreeterState.handleLoginRequest(username, password);
    }

    Connections {
        target: PlasmaLogin.Authenticator

        // e.g. pam_u2f asking to touch the security key. It stays until the
        // next attempt; only failures time out.
        function onInformationMessage(message) {
            notificationResetTimer.stop();
            notificationMessage = message;
        }

        function onLoginFailed() {
            notificationMessage = i18nd("plasma_login", "Login Failed");
            notificationResetTimer.start();
            root.loginSucceeded = false;
            rejectPasswordAnimation.start();
        }

        function onLoginSucceeded() {
            root.loginSucceeded = true;
        }
    }

    Timer {
        id: notificationResetTimer
        interval: 3000
        onTriggered: notificationMessage = ""
    }

}
