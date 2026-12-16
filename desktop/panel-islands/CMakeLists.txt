# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.22)
project(SequoiaPanelIslands LANGUAGES CXX)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Quick Qml Widgets)
find_package(PlasmaQuick REQUIRED)
find_package(KF6WindowSystem REQUIRED)
add_library(sequoiapanelislands MODULE panelislands.cpp
    ../glass-material/glassrim.cpp ../glass-material/glassrim.h)
target_compile_features(sequoiapanelislands PRIVATE cxx_std_17)
target_link_libraries(sequoiapanelislands PRIVATE Qt6::Quick Qt6::Qml Qt6::Widgets Plasma::PlasmaQuick Plasma::Plasma KF6::WindowSystem)
