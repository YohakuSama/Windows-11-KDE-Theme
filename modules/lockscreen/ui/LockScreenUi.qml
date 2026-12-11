import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.workspace.components as PW
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.sessions
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.breeze.components

import "dateformat.js" as DateFormat
import "lockText.js" as LockText
import "lockMetrics.js" as LockMetrics

Item {
    id: lockScreenUi

    required property Item lockScreenHost
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    property bool highContrastMode: false
    property bool largeTextMode: false
    readonly property real lockTextScale: largeTextMode ? 1.18 : 1.0

    function handleMessage(msg) {
        if (!msg) {
            return;
        }
        if (!lockScreenHost.notification) {
            lockScreenHost.notification += msg;
        } else if (lockScreenHost.notification.includes(msg)) {
            lockScreenHost.notificationRepeated();
        } else {
            lockScreenHost.notification += "\n" + msg
        }
        lockScreenRoot.uiVisible = true;
    }

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    // ── Authenticator connections ──
    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) return;
            const msg = LockText.tr("Unlocking failed", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Unlocking failed"), Qt.uiLanguage, Qt.locale().name);
            lockScreenUi.handleMessage(msg);
            lockScreenUi.lockScreenHost.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            rejectPasswordAnimation.start();
        }
        function onSucceeded() {
            authenticator.stopAuthenticating();
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                mainStack.replace(null, Qt.resolvedUrl("NoPasswordUnlock.qml"),
                    { userListModel: users }, StackView.Immediate);
                mainStack.forceActiveFocus();
            }
        }
        function onInfoMessageChanged() {
            lockScreenUi.handleMessage(authenticator.infoMessage);
        }
        function onErrorMessageChanged() {
            lockScreenUi.handleMessage(authenticator.errorMessage);
        }
        function onPromptChanged(msg) {
            lockScreenUi.handleMessage(authenticator.prompt);
        }
        function onPromptForSecretChanged(msg) {
            if (mainBlock) {
                mainBlock.showPassword = false;
                if (lockScreenRoot.loginUiActive)
                    mainBlock.mainPasswordBox.forceActiveFocus();
            }
        }
    }

    SessionManagement {
        id: sessionManagement
    }

    Connections {
        target: sessionManagement
        function onAboutToSuspend() { lockScreenUi.lockScreenHost.clearPassword(); }
    }

    Connections {
        target: lockScreenUi.lockScreenHost
        function onClearPassword() {
            if (mainBlock) mainBlock.clearPassword();
        }
        function onNotificationRepeated() {
            if (mainBlock) mainBlock.pulseError();
        }
    }

    RejectPasswordAnimation {
        id: rejectPasswordAnimation
        target: mainBlock
    }

    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }

    // ── Launch animation ──
    PropertyAnimation {
        id: launchAnimation
        target: lockScreenRoot
        property: "opacity"
        from: 0
        to: 1
        duration: Kirigami.Units.shortDuration > 0 ? 250 : 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0, 0, 0, 1, 1, 1]
    }

    Component.onCompleted: launchAnimation.start();

    // ── Interaction layer ──
    MouseArea {
        id: lockScreenRoot
        anchors.fill: parent
        hoverEnabled: true

        property bool uiVisible: false
        readonly property bool anyFooterFlyoutOpen: (networkFlyoutLoader.item !== null && networkFlyoutLoader.item.opened)
            || (accessibilityFlyoutLoader.item !== null && accessibilityFlyoutLoader.item.opened)
            || powerMenu.opened
        property bool blockUI: anyFooterFlyoutOpen || (containsMouse && (mainStack.depth > 1 || (mainBlock?.mainPasswordBox.text.length ?? 0) > 0))

        function closeFooterFlyouts(exceptRole) {
            if (exceptRole !== "network" && networkFlyoutLoader.item && networkFlyoutLoader.item.opened)
                networkFlyoutLoader.item.close();
            if (exceptRole !== "accessibility" && accessibilityFlyoutLoader.item && accessibilityFlyoutLoader.item.opened)
                accessibilityFlyoutLoader.item.close();
            if (exceptRole !== "power" && powerMenu.opened)
                powerMenu.close();
        }
        function restoreCredentialFocus() {
            if (!loginUiActive || anyFooterFlyoutOpen)
                return;
            if (mainBlock && mainStack.currentItem === mainBlock)
                mainBlock.mainPasswordBox.forceActiveFocus();
            else
                mainStack.currentItem?.forceActiveFocus();
        }
        function returnToLockScreen() {
            // loginUiActive also depends on the password length.
            lockScreenUi.lockScreenHost.clearPassword();
            uiVisible = false;
            fadeoutTimer.stop();
            forceActiveFocus();
        }
        // The login UI is shown when woken or while a password is typed.
        // Enter is accepted exactly then (MainBlock.lockScreenUiVisible):
        // accepting it only while uiVisible dropped it silently when the
        // user typed without moving the mouse, or the pointer left.
        property bool loginUiActive: uiVisible || (mainBlock?.mainPasswordBox.text.length ?? 0) > 0
        // Typing straight away (keys go to the password field, not to
        // Keys.onPressed below) wakes the UI like the mouse does, which also
        // starts authenticating.
        onLoginUiActiveChanged: {
            if (loginUiActive) { uiVisible = true }
        }

        // The locale's long date without the year ("Wednesday, November 11",
        // "středa 11. listopadu"), as the Windows lock screen and the panel
        // clock show it. dateformat.js is a copy of the digital clock's.
        function dateLine(d: date): string {
            return Qt.locale().toString(d, DateFormat.longDateWithoutYear(Qt.locale().dateFormat(Locale.LongFormat)));
        }
        cursorShape: Qt.ArrowCursor
        drag.filterChildren: true

        onEntered: {
            uiVisible = true;
            fadeoutTimer.restart();
        }
        onPressed: (mouse) => {
            var item = lockScreenRoot.childAt(mouse.x, mouse.y);
            while (item && item !== lockScreenRoot) {
                if (item === statusIcons || item === mediaControlsLoader) {
                    return;
                }
                item = item.parent;
            }
            uiVisible = true;
        }
        onUiVisibleChanged: {
            if (!uiVisible) {
                fadeoutTimer.stop();
                if (!loginUiActive)
                    forceActiveFocus();
                return;
            }
            Window.window?.requestActivate();
            if (blockUI) { fadeoutTimer.stop() }
            else { fadeoutTimer.restart() }
            authenticator.startAuthenticating();
            Qt.callLater(restoreCredentialFocus);
        }
        onBlockUIChanged: {
            if (blockUI) { fadeoutTimer.stop(); uiVisible = true }
            else if (uiVisible) { fadeoutTimer.restart() }
            else { fadeoutTimer.stop() }
        }
        // Heartbeat, as in stock Plasma: kscreenlocker drops a start request
        // while its PAM worker is still starting ("Worker not ready yet"),
        // and nothing else retries; PAM would then never ask for the
        // password and Enter would do nothing.
        Timer {
            interval: 1000
            running: !authenticator.unlocked && lockScreenRoot.loginUiActive
            repeat: true
            onTriggered: authenticator.startAuthenticating()
        }
        // Hide the prompt on a screen the pointer has left for another one
        // (stock 6.8; replaces onExited, which also fired on one screen).
        // ScreenMonitor.qml needs kscreenlocker 6.8; on older versions the
        // Loader fails quietly and the prompt stays shown on every screen.
        Loader {
            id: screenMonitor
            source: "ScreenMonitor.qml"
        }
        Connections {
            target: screenMonitor.item
            ignoreUnknownSignals: true
            function onLeftScreen() {
                if (!lockScreenRoot.anyFooterFlyoutOpen) { lockScreenRoot.uiVisible = false }
            }
        }
        // kscreenlocker 6.8 consumes Escape KeyRelease at application level
        // and calls DPMS Off. Isolate the private adapter in a Loader so
        // an incompatible library cannot prevent the lock UI loading.
        Loader {
            source: "LockEscapeGuard.qml"
        }
        Keys.onEscapePressed: event => {
            event.accepted = true;
            if (lockScreenRoot.anyFooterFlyoutOpen) {
                lockScreenRoot.closeFooterFlyouts("");
                Qt.callLater(lockScreenRoot.restoreCredentialFocus);
                return;
            }
            if (loginUiActive)
                returnToLockScreen();
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                return;
            }
            uiVisible = true;
            event.accepted = false;
        }

        Timer {
            id: fadeoutTimer
            interval: 60000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    if (mainBlock) mainBlock.mainPasswordBox.showPassword = false;
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer { id: notificationRemoveTimer; interval: 3000; onTriggered: lockScreenUi.lockScreenHost.notification = "" }

        // ── Wallpaper blur layer (Windows 11 26H2 250ms wake curve) ──
        FastBlur {
            id: wallpaperFader
            anchors.fill: parent
            source: wallpaper
            radius: 64
            visible: !lockScreenUi.softwareRendering && opacity > 0.001
            opacity: !lockScreenUi.softwareRendering && lockScreenRoot.loginUiActive ? 1.0 : 0.0

            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
        }

        // ── Dark overlay (Win11 lock dimming / High-contrast solid black backdrop) ──
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: lockScreenUi.highContrastMode
                ? (lockScreenRoot.loginUiActive ? 0.92 : 0.72)
                : (lockScreenRoot.loginUiActive ? LockMetrics.credentialDimOpacity : 0.0)

            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }
        }

        // ── Center clock (Windows 11 26H2 upward slide + fade wake motion) ──
        Item {
            id: clockContainer
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * LockMetrics.clockTopRatio
            width: childrenRect.width
            height: childrenRect.height

            property real wakeOffsetY: lockScreenRoot.loginUiActive ? -120 : 0
            transform: Translate { y: clockContainer.wakeOffsetY }
            opacity: lockScreenRoot.loginUiActive ? 0.0 : 1.0
            visible: opacity > 0.001
            onVisibleChanged: if (visible) lockScreenUi.refreshClock()

            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: lockScreenRoot.loginUiActive ? 167 : 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: lockScreenRoot.loginUiActive
                        ? [1, 0, 1, 1, 1, 1]
                        : [0, 0, 0, 1, 1, 1]
                }
            }
            Behavior on wakeOffsetY {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: lockScreenRoot.loginUiActive ? 167 : 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: lockScreenRoot.loginUiActive
                        ? [1, 0, 1, 1, 1, 1]
                        : [0, 0, 0, 1, 1, 1]
                }
            }

            DropShadow {
                id: clockShadow
                anchors.fill: windowsClock
                source: windowsClock
                visible: !lockScreenUi.softwareRendering
                radius: 7
                verticalOffset: 0.8
                samples: 15
                spread: 0.2
                color: Qt.rgba(0, 0, 0, 0.7)
            }

            Column {
                id: windowsClock
                property Item shadow: clockShadow
                spacing: Kirigami.Units.smallSpacing * LockMetrics.clockLineSpacingFactor

                Text {
                    id: timeText
                    text: Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
                    textFormat: Text.PlainText
                    font.family: Kirigami.Theme.defaultFont.family
                    font.weight: Font.DemiBold
                    font.pixelSize: LockMetrics.clockTimePixelSize
                    color: "#FFFFFF"
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    antialiasing: true
                }
                Text {
                    id: dateText
                    text: lockScreenRoot.dateLine(new Date())
                    textFormat: Text.PlainText
                    font.family: Kirigami.Theme.defaultFont.family
                    font.weight: Font.Normal
                    font.pixelSize: LockMetrics.clockDatePixelSize
                    color: "#E0E0E0"
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    antialiasing: true
                }
            }
        }

        // ── Optional Media Controls (Idle only, below clock) ──
        Loader {
            id: mediaControlsLoader
            anchors.top: clockContainer.bottom
            anchors.topMargin: Kirigami.Units.largeSpacing * 2
            anchors.horizontalCenter: parent.horizontalCenter
            source: "MediaControls.qml"
            active: config.showMediaControls
            opacity: lockScreenRoot.loginUiActive ? 0.0 : 1.0
            visible: opacity > 0.001
            enabled: !lockScreenRoot.loginUiActive
            transform: Translate { y: clockContainer.wakeOffsetY * 0.5 }
            onLoaded: {
                item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
            }
            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: lockScreenRoot.loginUiActive ? 167 : 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: lockScreenRoot.loginUiActive
                        ? [1, 0, 1, 1, 1, 1]
                        : [0, 0, 0, 1, 1, 1]
                }
            }
        }
        Connections {
            target: mediaControlsLoader.item
            ignoreUnknownSignals: true
            function onInteractionStarted() {
                fadeoutTimer.running = false;
            }
        }

        // ── Status icons (bottom-right, icon-only, idle only) ──
        Row {
            id: statusIcons
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: LockMetrics.footerMargin
            spacing: LockMetrics.footerSpacing
            visible: !lockScreenRoot.loginUiActive

            // Only the live network indicator on the idle lock view.
            StatusIcons {}
        }

        // Full-height geometry gives the Windows account form an explicit
        // reference to the screen, independent of Breeze's lower-half prompts.
        StackView {
            id: mainStack
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: Math.min(parent.width * 0.9, 480)
            height: parent.height
            focus: true
            property real credentialOffsetY: lockScreenRoot.loginUiActive ? 0 : 24
            transform: Translate { y: mainStack.credentialOffsetY }
            visible: opacity > 0.001
            opacity: lockScreenRoot.loginUiActive ? 1.0 : 0.0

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

            initialItem: MainBlock {
                id: mainBlock
                lockScreenUiVisible: lockScreenRoot.loginUiActive
                highContrast: lockScreenUi.highContrastMode
                textScale: lockScreenUi.lockTextScale
                StackView.onStatusChanged: {
                    if (StackView.status === StackView.Activating) {
                        mainPasswordBox.clear(); mainPasswordBox.focus = true; lockScreenUi.lockScreenHost.notification = "";
                    }
                }
                userListModel: users
                customErrorMessage: {
                    const parts = [];
                    if (capsLockState.locked) parts.push(LockText.tr("Caps Lock is on", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Caps Lock is on"), Qt.uiLanguage, Qt.locale().name));
                    if (lockScreenUi.lockScreenHost.notification) parts.push(lockScreenUi.lockScreenHost.notification);
                    return parts.join(" \u2022 ");
                }
                onPasswordResult: password => { authenticator.respond(password) }
            }
        }

        // ── User list model ──
        ListModel {
            id: users
            Component.onCompleted: {
                users.append({
                    name: kscreenlocker_userName,
                    realName: kscreenlocker_userName,
                    icon: kscreenlocker_userImage !== ""
                        ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/")
                        : "",
                })
            }
        }

        // ── Bottom-left user switcher (real available sessions) ──
        ListView {
            id: userListSwitcher
            anchors {
                left: parent.left
                bottom: footer.top
                leftMargin: Kirigami.Units.largeSpacing
                bottomMargin: Kirigami.Units.smallSpacing
            }
            width: 200
            height: contentHeight
            model: users
            clip: true
            visible: count > 1 && lockScreenRoot.uiVisible

            delegate: Item {
                width: userListSwitcher.width
                height: 32 // Match the height of your avatar/text
                opacity: ListView.isCurrentItem ? 1.0 : 0.7

                Row {
                    anchors.fill: parent
                    spacing: Kirigami.Units.smallSpacing
                    layoutDirection: LayoutMirroring.enabled ? Qt.RightToLeft : Qt.LeftToRight

                    AccountAvatar {
                        width: 32
                        height: 32
                        size: 32
                        source: model.icon
                    }

                    Text {
                        width: Math.max(0, parent.width - 32 - parent.spacing)
                        text: model.realName || model.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: LockMetrics.credentialFontSize
                        color: "#FFFFFF"
                        verticalAlignment: Text.AlignVCenter
                        height: 32
                    }
                }

                // MouseArea sits on top of the Row to catch clicks
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        userListSwitcher.currentIndex = index
                        sessionManagement.switchUser()
                    }
                }
            }
        }

        // ── Footer: network, accessibility and power only ──
        RowLayout {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: LockMetrics.footerMargin }
            spacing: LockMetrics.footerSpacing
            enabled: lockScreenRoot.loginUiActive
            opacity: lockScreenRoot.loginUiActive ? 1.0 : 0.0
            visible: opacity > 0.001
            onEnabledChanged: if (!enabled) lockScreenRoot.closeFooterFlyouts("")
            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0, 0, 0, 1, 1, 1]
                }
            }

            Item { Layout.fillWidth: true }

            Item {
                id: footerNetworkSlot
                visible: footerNetwork.status !== Loader.Error
                Layout.preferredWidth: LockMetrics.statusButtonExtent
                Layout.preferredHeight: LockMetrics.statusButtonExtent
                Layout.alignment: Qt.AlignVCenter

                Loader {
                    id: footerNetwork
                    anchors.fill: parent
                    source: "NetworkStatusIcon.qml"
                    onLoaded: {
                        item.lockScreenPresentation = true;
                        item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
                        item.popupOpen = Qt.binding(() => networkFlyoutLoader.item !== null && networkFlyoutLoader.item.opened);
                    }
                }
                Connections {
                    target: footerNetwork.item
                    ignoreUnknownSignals: true
                    function onNetworkRequested() {
                        const flyout = networkFlyoutLoader.item;
                        if (!flyout) return;
                        if (flyout.opened) {
                            flyout.close();
                            lockScreenRoot.restoreCredentialFocus();
                        } else {
                            lockScreenRoot.closeFooterFlyouts("network");
                            flyout.open();
                        }
                    }
                }
                Loader {
                    id: networkFlyoutLoader
                    active: footerNetwork.status === Loader.Ready
                    source: "LockNetworkFlyout.qml"
                    onLoaded: {
                        item.parent = footerNetworkSlot;
                        item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
                        item.textScale = Qt.binding(() => lockScreenUi.lockTextScale);
                        item.x = Qt.binding(() => footerNetworkSlot.LayoutMirroring.enabled ? 0 : footerNetworkSlot.width - item.width);
                        item.y = Qt.binding(() => -item.implicitHeight - 8);
                    }
                }
                Connections {
                    target: networkFlyoutLoader.item
                    ignoreUnknownSignals: true
                    function onClosed() {
                        if (!lockScreenRoot.anyFooterFlyoutOpen)
                            lockScreenRoot.restoreCredentialFocus();
                    }
                }
            }
            StatusIconButton {
                visible: footerNetwork.status === Loader.Error
                Layout.preferredWidth: LockMetrics.statusButtonExtent
                Layout.preferredHeight: LockMetrics.statusButtonExtent
                highContrast: lockScreenUi.highContrastMode
                icon.name: "network-unavailable-symbolic"
                text: LockText.tr("Network", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Network"), Qt.uiLanguage, Qt.locale().name)
                enabled: false
            }

            Loader {
                id: footerBattery
                source: "BatteryStatusIcon.qml"
                visible: status === Loader.Ready && item && item.available
                Layout.preferredWidth: LockMetrics.statusButtonExtent
                Layout.preferredHeight: LockMetrics.statusButtonExtent
                Layout.alignment: Qt.AlignVCenter
                onLoaded: {
                    item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
                }
            }

            Item {
                id: footerAccessibilitySlot
                Layout.preferredWidth: LockMetrics.statusButtonExtent
                Layout.preferredHeight: LockMetrics.statusButtonExtent
                Layout.alignment: Qt.AlignVCenter

                Loader {
                    id: footerAccessibility
                    anchors.fill: parent
                    visible: status !== Loader.Error
                    source: "VirtualKeyboardButton.qml"
                    onLoaded: {
                        item.lockScreenPresentation = true;
                        item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
                        item.popupOpen = Qt.binding(() => accessibilityFlyoutLoader.item !== null && accessibilityFlyoutLoader.item.opened);
                    }
                }
                StatusIconButton {
                    anchors.fill: parent
                    visible: footerAccessibility.status === Loader.Error
                    focusPolicy: Qt.TabFocus
                    highContrast: lockScreenUi.highContrastMode
                    popupOpen: accessibilityFlyoutLoader.item !== null && accessibilityFlyoutLoader.item.opened
                    icon.name: "preferences-desktop-accessibility-symbolic"
                    text: LockText.tr("Accessibility", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Accessibility"), Qt.uiLanguage, Qt.locale().name)
                    onClicked: footerAccessibilitySlot.toggleAccessibilityFlyout()
                }
                function toggleAccessibilityFlyout() {
                    const flyout = accessibilityFlyoutLoader.item;
                    if (!flyout) return;
                    if (flyout.opened) {
                        flyout.close();
                        lockScreenRoot.restoreCredentialFocus();
                    } else {
                        lockScreenRoot.closeFooterFlyouts("accessibility");
                        flyout.open();
                    }
                }
                Connections {
                    target: footerAccessibility.item
                    ignoreUnknownSignals: true
                    function onAccessibilityRequested() {
                        footerAccessibilitySlot.toggleAccessibilityFlyout();
                    }
                }
                Loader {
                    id: accessibilityFlyoutLoader
                    source: "LockAccessibilityFlyout.qml"
                    onLoaded: {
                        item.parent = footerAccessibilitySlot;
                        item.highContrast = Qt.binding(() => lockScreenUi.highContrastMode);
                        item.largeText = Qt.binding(() => lockScreenUi.largeTextMode);
                        item.x = Qt.binding(() => footerAccessibilitySlot.LayoutMirroring.enabled ? 0 : footerAccessibilitySlot.width - item.width);
                        item.y = Qt.binding(() => -item.implicitHeight - 8);
                    }
                }
                Connections {
                    target: accessibilityFlyoutLoader.item
                    ignoreUnknownSignals: true
                    function onToggleHighContrastRequested() {
                        lockScreenUi.highContrastMode = !lockScreenUi.highContrastMode;
                    }
                    function onToggleLargeTextRequested() {
                        lockScreenUi.largeTextMode = !lockScreenUi.largeTextMode;
                    }
                    function onClosed() {
                        if (!lockScreenRoot.anyFooterFlyoutOpen)
                            lockScreenRoot.restoreCredentialFocus();
                    }
                }
            }

            Menu {
                id: powerMenu
                parent: powerButton
                popupType: Popup.Item
                x: powerButton.LayoutMirroring.enabled ? 0 : powerButton.width - width
                y: -height - 8
                width: LockMetrics.lockScreenPowerMenuWidth
                padding: LockMetrics.powerMenuPadding
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                onClosed: {
                    if (!lockScreenRoot.anyFooterFlyoutOpen)
                        lockScreenRoot.restoreCredentialFocus();
                }

                background: Rectangle {
                    color: lockScreenUi.highContrastMode ? "#000000" : "#F2242424"
                    border.color: lockScreenUi.highContrastMode ? "#FFFFFF" : "#3F3F3F"
                    border.width: lockScreenUi.highContrastMode ? 2 : 1
                    radius: LockMetrics.menuRadius
                }

                FluentPowerMenuItem {
                    width: powerMenu.availableWidth
                    text: LockText.tr("Sleep", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Sleep"), Qt.uiLanguage, Qt.locale().name)
                    icon.name: "system-suspend"
                    onTriggered: lockScreenUi.lockScreenHost.suspendToRam()
                    actionAvailable: lockScreenUi.lockScreenHost.suspendToRamSupported
                }
                FluentPowerMenuItem {
                    width: powerMenu.availableWidth
                    visible: lockScreenUi.lockScreenHost.suspendToDiskSupported
                    text: LockText.tr("Hibernate", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Hibernate"), Qt.uiLanguage, Qt.locale().name)
                    icon.name: "system-suspend-hibernate"
                    onTriggered: lockScreenUi.lockScreenHost.suspendToDisk()
                    actionAvailable: lockScreenUi.lockScreenHost.suspendToDiskSupported
                }
                FluentPowerMenuItem {
                    width: powerMenu.availableWidth
                    text: LockText.tr("Shut down", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Shut down"), Qt.uiLanguage, Qt.locale().name)
                    icon.name: "system-shutdown"
                    actionAvailable: sessionManagement.canShutdown
                    onTriggered: sessionManagement.requestShutdown()
                }
                FluentPowerMenuItem {
                    width: powerMenu.availableWidth
                    text: LockText.tr("Restart", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Restart"), Qt.uiLanguage, Qt.locale().name)
                    icon.name: "system-reboot"
                    actionAvailable: sessionManagement.canReboot
                    onTriggered: sessionManagement.requestReboot()
                }
            }
            StatusIconButton {
                id: powerButton
                Layout.preferredWidth: LockMetrics.statusButtonExtent
                Layout.preferredHeight: LockMetrics.statusButtonExtent
                Layout.alignment: Qt.AlignVCenter
                focusPolicy: Qt.TabFocus
                highContrast: lockScreenUi.highContrastMode
                popupOpen: powerMenu.opened
                icon.name: "system-shutdown-symbolic"
                text: LockText.tr("Power", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Power"), Qt.uiLanguage, Qt.locale().name)
                enabled: lockScreenUi.lockScreenHost.suspendToRamSupported
                    || lockScreenUi.lockScreenHost.suspendToDiskSupported
                    || sessionManagement.canShutdown
                    || sessionManagement.canReboot
                onClicked: {
                    if (powerMenu.opened) {
                        powerMenu.close();
                        lockScreenRoot.restoreCredentialFocus();
                    } else {
                        lockScreenRoot.closeFooterFlyouts("power");
                        powerMenu.open();
                    }
                }
            }
        }
    }

    function refreshClock() {
        const d = new Date();
        timeText.text = Qt.formatTime(d, Qt.locale().timeFormat(Locale.ShortFormat));
        dateText.text = lockScreenRoot.dateLine(d);
    }

    // ── Clock update timer ──
    Timer {
        interval: 1000
        running: clockContainer.visible
        repeat: true
        onTriggered: lockScreenUi.refreshClock()
    }
}
