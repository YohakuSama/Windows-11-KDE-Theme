# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.20)
project(windowsmodern-lockscreen-escape LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)

add_library(windowsmodernlockescape MODULE escape-release-guard.cpp)
target_link_libraries(windowsmodernlockescape PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick)
set_target_properties(windowsmodernlockescape PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lib")
install(TARGETS windowsmodernlockescape LIBRARY DESTINATION
    share/plasma/shells/org.kde.windowsmodern.lockscreen/contents/lockscreen/native)
