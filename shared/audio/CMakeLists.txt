cmake_minimum_required(VERSION 3.22.1)
project(AntinexAudio LANGUAGES C CXX)
get_filename_component(DEPS "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/audio" ABSOLUTE)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(OPUS_DISABLE_INTRINSICS ON CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF)
set(BUILD_TESTING OFF)
add_subdirectory("${DEPS}/opus-1.5.2" opus EXCLUDE_FROM_ALL)
set(OGG "${DEPS}/libogg-1.3.5")
set(FILE "${DEPS}/opusfile-0.12")
set(VAD "${DEPS}/py-webrtcvad-2.0.10/cbits")
file(GLOB VOICE "${VAD}/webrtc/common_audio/vad/*.c" "${VAD}/webrtc/common_audio/signal_processing/*.c")
file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/ogg")
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/ogg/config_types.h" "#include <stdint.h>
typedef int16_t ogg_int16_t;
typedef uint16_t ogg_uint16_t;
typedef int32_t ogg_int32_t;
typedef uint32_t ogg_uint32_t;
typedef int64_t ogg_int64_t;
typedef uint64_t ogg_uint64_t;
")
if(ANDROID)
  add_library(antinex_audio SHARED AudioJni.cc)
  add_library(antinex_ort SHARED IMPORTED)
  set_target_properties(antinex_ort PROPERTIES IMPORTED_LOCATION "${DEPS}/jni/${ANDROID_ABI}/libonnxruntime.so")
  target_compile_definitions(antinex_audio PRIVATE $<$<CONFIG:Debug>:ANTINEX_AUDIO_TIMING>)
  target_link_libraries(antinex_audio PRIVATE antinex_ort log)
else()
  add_library(antinex_audio STATIC)
endif()
target_sources(antinex_audio PRIVATE AudioEngine.cc ${VOICE}
  "${OGG}/src/bitwise.c" "${OGG}/src/framing.c"
  "${FILE}/src/info.c" "${FILE}/src/internal.c" "${FILE}/src/opusfile.c" "${FILE}/src/stream.c")
target_compile_definitions(antinex_audio PRIVATE WEBRTC_POSIX OP_HAVE_LRINTF OP_DISABLE_HTTP)
target_compile_features(antinex_audio PRIVATE cxx_std_17)
target_compile_options(antinex_audio PRIVATE $<$<COMPILE_LANGUAGE:CXX>:-fexceptions;-frtti>)
target_include_directories(antinex_audio PRIVATE "${CMAKE_CURRENT_BINARY_DIR}" "${VAD}"
  "${DEPS}/build/native/include" "${FILE}/include" "${OGG}/include" "${DEPS}/opus-1.5.2/include")
target_link_libraries(antinex_audio PRIVATE opus)
if(NOT ANDROID AND NOT IOS)
  set(LIB "${DEPS}/runtimes/osx-arm64/native")
  file(CREATE_LINK "libonnxruntime.dylib" "${LIB}/libonnxruntime.1.23.2.dylib" SYMBOLIC)
  add_executable(bench ../../ml/audio/bench.cc)
  target_include_directories(bench PRIVATE .)
  target_link_libraries(bench PRIVATE antinex_audio "${LIB}/libonnxruntime.dylib")
  set_target_properties(bench PROPERTIES BUILD_RPATH "${LIB}" CXX_STANDARD 17)
endif()
