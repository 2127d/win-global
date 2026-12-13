cmake_minimum_required(VERSION 3.24)
project(SequoiaComponents LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Widgets Quick Qml)
set(component_output "${CMAKE_BINARY_DIR}/bin/qml/org/sequoia/components")
add_library(sequoiacomponentsplugin MODULE plugin.cpp IslandRim.h ActionIcon.h RoundedPreview.h DesktopState.h native/glass-material/glassrim.cpp native/glass-material/glassrim.h)
target_link_libraries(sequoiacomponentsplugin PRIVATE Qt6::Widgets Qt6::Quick Qt6::Qml)
set_target_properties(sequoiacomponentsplugin PROPERTIES PREFIX "lib" LIBRARY_OUTPUT_DIRECTORY "${component_output}" CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN YES)
file(GLOB component_files CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/qml/*.qml" "${CMAKE_CURRENT_SOURCE_DIR}/qml/*.js" "${CMAKE_CURRENT_SOURCE_DIR}/qml/qmldir")
foreach(source IN LISTS component_files)
    get_filename_component(name "${source}" NAME)
    configure_file("${source}" "${component_output}/${name}" COPYONLY)
endforeach()
find_program(COMPONENT_QSB NAMES qsb HINTS /usr/lib64/qt6/bin /usr/lib/qt6/bin REQUIRED)
add_custom_command(OUTPUT "${component_output}/surface.frag.qsb"
    COMMAND "${COMPONENT_QSB}" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "${component_output}/surface.frag.qsb" "${CMAKE_CURRENT_SOURCE_DIR}/qml/surface.frag"
    DEPENDS qml/surface.frag VERBATIM)
add_custom_command(OUTPUT "${component_output}/frosted.frag.qsb"
    COMMAND "${COMPONENT_QSB}" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "${component_output}/frosted.frag.qsb" "${CMAKE_CURRENT_SOURCE_DIR}/qml/frosted.frag"
    DEPENDS qml/frosted.frag VERBATIM)
add_custom_target(sequoia_component_shaders ALL DEPENDS "${component_output}/surface.frag.qsb" "${component_output}/frosted.frag.qsb")
add_dependencies(sequoiacomponentsplugin sequoia_component_shaders)

find_package(Qt6 REQUIRED COMPONENTS QuickControls2 Test)
add_executable(sequoia-component-catalog catalog/main.cpp)
target_link_libraries(sequoia-component-catalog PRIVATE Qt6::Widgets Qt6::Quick Qt6::Qml Qt6::QuickControls2 Qt6::Test)
set_target_properties(sequoia-component-catalog PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
add_dependencies(sequoia-component-catalog sequoiacomponentsplugin)
