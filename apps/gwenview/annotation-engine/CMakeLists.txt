# Private static kImageAnnotator 0.7.0 with per-item erasure support.
# Keep the engine in the private Gwenview library; no system library is replaced.
add_subdirectory(src)
add_library(gwenview_annotation STATIC
    ${KIMAGEANNOTATOR_SRCS}
    include/kImageAnnotator/KImageAnnotator.h
    resources/kImageAnnotator_resources.qrc
    src/common/helper/DesktopEnvironmentChecker.cpp)
set_target_properties(gwenview_annotation PROPERTIES AUTOMOC ON AUTORCC ON CXX_STANDARD 17
    POSITION_INDEPENDENT_CODE ON CXX_VISIBILITY_PRESET default VISIBILITY_INLINES_HIDDEN OFF)
target_include_directories(gwenview_annotation PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include" "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(gwenview_annotation PUBLIC Qt6::Widgets Qt6::Svg PRIVATE kColorPicker::kColorPicker-Qt6)
if(UNIX AND NOT APPLE)
    find_package(X11 REQUIRED)
    target_link_libraries(gwenview_annotation PRIVATE X11::X11)
endif()
target_compile_definitions(gwenview_annotation PRIVATE KIMAGEANNOTATOR_LIB
    KIMAGEANNOTATOR_LANG_INSTALL_DIR="${CMAKE_INSTALL_FULL_DATAROOTDIR}/kImageAnnotator/translations")
add_library(kImageAnnotator::kImageAnnotator ALIAS gwenview_annotation)
