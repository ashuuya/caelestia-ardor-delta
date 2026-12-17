# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.21)

project(caelestia-ardor-delta VERSION 0.8.0 LANGUAGES CXX)

include(GNUInstallDirs)
find_package(Qt6 6.6 REQUIRED COMPONENTS Core Network DBus)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

add_executable(caelestia-ardor-deltad daemon/main.cpp daemon/Protocol.cpp)
target_compile_definitions(caelestia-ardor-deltad PRIVATE PROJECT_VERSION="${PROJECT_VERSION}")
target_include_directories(caelestia-ardor-deltad PRIVATE daemon)
target_link_libraries(caelestia-ardor-deltad PRIVATE Qt6::Core Qt6::Network)

add_executable(caelestia-ardor-deltactl daemon/ctl.cpp daemon/tray.cpp daemon/Protocol.cpp)
target_include_directories(caelestia-ardor-deltactl PRIVATE daemon)
target_link_libraries(caelestia-ardor-deltactl PRIVATE Qt6::Core Qt6::Network Qt6::DBus)

install(TARGETS caelestia-ardor-deltad caelestia-ardor-deltactl DESTINATION ${CMAKE_INSTALL_BINDIR})

file(GLOB APP_QML CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/*.qml")
configure_file(Version.qml.in ${CMAKE_CURRENT_BINARY_DIR}/Version.qml @ONLY)
install(FILES ${APP_QML} ${CMAKE_CURRENT_BINARY_DIR}/Version.qml README.md LICENSE qmldir i18n-map.js
    DESTINATION share/caelestia-ardor-delta)

install(FILES
    extern/caelestia-palette/qmldir
    extern/caelestia-palette/CaelestiaPalette.qml
    extern/caelestia-palette/PaletteMath.qml
    DESTINATION share/caelestia-ardor-delta/extern/caelestia-palette)

configure_file(bin/caelestia-ardor-delta.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta @ONLY)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta DESTINATION ${CMAKE_INSTALL_BINDIR})

configure_file(data/caelestia-ardor-delta.desktop.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta.desktop @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta.desktop DESTINATION share/applications)

install(FILES data/icons/hicolor/scalable/apps/caelestia-ardor-delta.svg
    DESTINATION share/icons/hicolor/scalable/apps)

configure_file(data/caelestia-ardor-delta-tray.service.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta-tray.service @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta-tray.service data/70-compx-delta.rules
    DESTINATION share/caelestia-ardor-delta)
configure_file(bin/install-system.sh.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta-install-system @ONLY)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/caelestia-ardor-delta-install-system DESTINATION ${CMAKE_INSTALL_BINDIR})
