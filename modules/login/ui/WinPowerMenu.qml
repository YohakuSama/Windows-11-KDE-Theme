/*
 * SPDX-FileCopyrightText: 2026 Jeysef
 * SPDX-FileCopyrightText: 2026 Windows Modern contributors
 *
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls 2.15 as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.login as PlasmaLogin
import "lockMetrics.js" as LockMetrics
import "lockText.js" as LockText

QQC2.Menu {
    id: root

    width: WinStyle.powerMenuWidth
    padding: LockMetrics.powerMenuPadding
    y: -height - 8
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

    background: Rectangle {
        color: "#F2242424"
        border.color: WinStyle.menuBorder
        border.width: 1
        radius: LockMetrics.menuRadius
    }

    FluentPowerMenuItem {
        width: root.availableWidth
        text: LockText.tr("Sleep", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Sleep"), Qt.uiLanguage, Qt.locale().name)
        icon.name: "system-suspend"
        onTriggered: PlasmaLogin.SessionManagement.suspend()
        actionAvailable: PlasmaLogin.SessionManagement.canSuspend
    }

    FluentPowerMenuItem {
        width: root.availableWidth
        text: LockText.tr("Hibernate", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Hibernate"), Qt.uiLanguage, Qt.locale().name)
        icon.name: "system-suspend-hibernate"
        onTriggered: {
            if (typeof PlasmaLogin.SessionManagement.hibernate === "function")
                PlasmaLogin.SessionManagement.hibernate();
        }
        actionAvailable: Boolean(PlasmaLogin.SessionManagement.canHibernate)
    }

    FluentPowerMenuItem {
        width: root.availableWidth
        text: LockText.tr("Shut down", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Shut down"), Qt.uiLanguage, Qt.locale().name)
        icon.name: "system-shutdown"
        onTriggered: PlasmaLogin.SessionManagement.requestShutdown(PlasmaLogin.SessionManagement.ConfirmationMode.Skip)
        actionAvailable: PlasmaLogin.SessionManagement.canShutdown
    }

    FluentPowerMenuItem {
        width: root.availableWidth
        text: LockText.tr("Restart", i18nd("plasma_shell_org.kde.windowsmodern.lockscreen", "Restart"), Qt.uiLanguage, Qt.locale().name)
        icon.name: "system-reboot"
        onTriggered: PlasmaLogin.SessionManagement.requestReboot(PlasmaLogin.SessionManagement.ConfirmationMode.Skip)
        actionAvailable: PlasmaLogin.SessionManagement.canReboot
    }
}
