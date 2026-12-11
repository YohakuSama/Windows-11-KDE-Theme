/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
         name: i18n("General")
         icon: "configure-symbolic"
         source: "ConfigGeneral.qml"
    }
    ConfigCategory {
         name: i18n("Colors")
         icon: "preferences-desktop-color-symbolic"
         source: "ConfigColors.qml"
    }
}
