# SPDX-FileCopyrightText: 2021-2025 Matin Lotfaliei <matinlotfali@gmail.com>
# SPDX-FileCopyrightText: 2026 Windows Modern contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Compositor-level Windows 11 26H2 window rounded corners, border stroke, and
# elevation shadow plugin for KWin 6. Adapted from KDE-Rounded-Corners
# (https://github.com/matinlotfali/KDE-Rounded-Corners) under GPL-3.0-or-later.

cmake_minimum_required(VERSION 3.24)
project(kwin_effect_windowsmodern_corners LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)
list(APPEND CMAKE_AUTOMOC_MACRO_NAMES
    "KWIN_EFFECT_FACTORY"
    "KWIN_EFFECT_FACTORY_ENABLED"
    "KWIN_EFFECT_FACTORY_SUPPORTED"
    "KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED"
)

find_package(ECM 6.0.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${CMAKE_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets DBus Qml Quick)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons WindowSystem)
find_package(KWin 6.6.0 REQUIRED)
find_package(epoxy REQUIRED)

kcoreaddons_add_plugin(kwin_effect_windowsmodern_corners
    SOURCES
        plugin.cpp
        cornerseffect.cpp
        cornerseffect.h
        cornersshader.cpp
        cornersshader.h
    INSTALL_NAMESPACE "kwin/effects/plugins"
)

target_link_libraries(kwin_effect_windowsmodern_corners
    PRIVATE
        KWin::kwin
        KF6::ConfigCore
        KF6::CoreAddons
        KF6::WindowSystem
        Qt6::Core
        Qt6::Gui
        Qt6::Widgets
        Qt6::DBus
        Qt6::Qml
        Qt6::Quick
        epoxy::epoxy
)
