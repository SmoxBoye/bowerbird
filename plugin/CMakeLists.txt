cmake_minimum_required(VERSION 3.20)
project(bowerbird-kiwi LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(PkgConfig REQUIRED)
pkg_check_modules(HYPRLAND REQUIRED IMPORTED_TARGET hyprland)
pkg_check_modules(PIXMAN REQUIRED IMPORTED_TARGET pixman-1)
pkg_check_modules(LIBDRM REQUIRED IMPORTED_TARGET libdrm)
pkg_check_modules(GLESV2 REQUIRED IMPORTED_TARGET glesv2)
pkg_check_modules(EGL REQUIRED IMPORTED_TARGET egl)

add_library(bowerbird-kiwi SHARED
    src/KiwiRenderer.cpp
    src/main.cpp
)

set_target_properties(bowerbird-kiwi PROPERTIES
    PREFIX "lib"
    OUTPUT_NAME "bowerbird-kiwi"
)

target_compile_options(bowerbird-kiwi PRIVATE
    -Wall
    -Wextra
    -Wno-unused-parameter
    -fno-gnu-unique
)

target_link_libraries(bowerbird-kiwi PRIVATE
    PkgConfig::HYPRLAND
    PkgConfig::PIXMAN
    PkgConfig::LIBDRM
    PkgConfig::GLESV2
    PkgConfig::EGL
)

include(GNUInstallDirs)
install(TARGETS bowerbird-kiwi
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
)
