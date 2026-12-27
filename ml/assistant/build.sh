#!/bin/bash
# Build native CPU-only inference outside the RN/Gradle dependency graph.
set -eu
cd "$(dirname "$0")/../.."
out="$PWD/third_party/assistant"
runtime="$out/llama.cpp-b8980"
if [ ! -d "$runtime" ]; then
  archive="$out/llama.tar.gz"
  if [ ! -f "$archive" ]; then
    curl -fsSL --retry 3 'https://codeload.github.com/ggml-org/llama.cpp/tar.gz/refs/tags/b8980' -o "$archive"
  fi
  echo "7f021e7da3bce86b077696b15c5d4f10df527dd9823ad9528e722ad80ee43e17  $archive" | shasum -a 256 -c -
  tar -xzf "$archive" -C "$out"
fi
build() {
  dir="$out/$1"
  shift
  cmake -S shared/assistant -B "$dir" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 "$@"
  cmake --build "$dir" --target "${TARGET:-antinex_assistant}" -j "${JOBS:-6}"
}
case "$1" in
  host)
    TARGET="${TARGET:-check_assistant}" build host ;;
  android)
    for abi in ${ABIS:-arm64-v8a x86_64}; do
      build "$abi" -DCMAKE_TOOLCHAIN_FILE="$ANDROID_HOME/ndk/28.2.13676358/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_shared -DGGML_CPU_ARM_ARCH=armv8-a
      if [ -z "${TARGET:-}" ]; then
        mkdir -p "$out/jni/$abi"
        cp "$dir/libantinex_assistant.so" "$out/jni/$abi/"
      fi
    done ;;
  apple)
    for slice in sim-arm64 device-arm64 sim-x86_64; do
      sdk=iphonesimulator
      if [[ $slice = device* ]]; then sdk=iphoneos; fi
      build "$slice" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_ARCHITECTURES="${slice#*-}" -DCMAKE_OSX_DEPLOYMENT_TARGET=15.1
      if [ -z "${TARGET:-}" ]; then
        xcrun libtool -static -o "$dir/libAssistant.a" "$dir/libantinex_assistant.a" "$dir/runtime/src/libllama.a" "$dir/runtime/ggml/src/"*.a
      fi
    done
    if [ -z "${TARGET:-}" ]; then
      xcrun lipo -create "$out/sim-arm64/libAssistant.a" "$out/sim-x86_64/libAssistant.a" -output "$out/libAssistant.a"
      stage="$(mktemp -d)"
      xcodebuild -create-xcframework -library "$out/device-arm64/libAssistant.a" -library "$out/libAssistant.a" -output "$stage/AntinexAssistant.xcframework"
      ditto "$stage/AntinexAssistant.xcframework" "$out/AntinexAssistant.xcframework"
    fi ;;
  *) echo "usage: $0 host|android|apple" >&2; exit 2 ;;
esac
