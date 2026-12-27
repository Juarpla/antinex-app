#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
out="$PWD/third_party/audio"
for sdk in iphonesimulator iphoneos; do
  arch=arm64
  if [ "$sdk" = iphonesimulator ]; then arch='arm64;x86_64'; fi
  dir="$out/$sdk"
  cmake -S shared/audio -B "$dir" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET=15.1
  cmake --build "$dir" -j 6
  xcrun libtool -static -o "$dir/libAudio.a" "$dir/libantinex_audio.a" "$dir/opus/libopus.a"
done
rm -rf "$out/AntinexAudio.xcframework"
xcodebuild -create-xcframework -library "$out/iphoneos/libAudio.a" -library "$out/iphonesimulator/libAudio.a" -output "$out/AntinexAudio.xcframework"
