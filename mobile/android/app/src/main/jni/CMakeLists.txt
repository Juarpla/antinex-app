cmake_minimum_required(VERSION 3.22.1)
project(appmodules)
include(${REACT_ANDROID_DIR}/cmake-utils/ReactNative-application.cmake)

# Keep this library independent of the React Native and Hermes targets.
get_filename_component(ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../.." ABSOLUTE)
file(GLOB FASTTEXT CONFIGURE_DEPENDS "${ROOT}/third_party/fasttext/src/*.cc")
list(FILTER FASTTEXT EXCLUDE REGEX "/(main|autotune)\\.cc$")
add_library(antinex_text SHARED TextJni.cc "${ROOT}/shared/text/TextEngine.cc" ${FASTTEXT})
target_include_directories(antinex_text PRIVATE "${ROOT}/shared/text")
target_compile_options(antinex_text PRIVATE -include cstdint -fexceptions -frtti)
target_compile_features(antinex_text PRIVATE cxx_std_17)
add_subdirectory("${ROOT}/shared/audio" audio)
