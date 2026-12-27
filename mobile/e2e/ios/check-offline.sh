#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp ../shared/rules/links.json ../shared/models/{antinex.ftz,text.json,aasist-l.onnx,audio.json} "$work/"
(cd .. && ml/text/compile.sh "$work/ft")
objects=()
for obj in "$work"/ft/*.o; do
  case "$obj" in */main.o|*/autotune.o) continue ;; esac
  objects+=("$obj")
done
c++ -O2 -std=c++17 -DNDEBUG -include cstdint -c ../shared/text/TextEngine.cc -o "$work/engine.o"
cmake -S ../shared/audio -B "$work/audio" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > "$work/cmake.log"
cmake --build "$work/audio" -j 5 >> "$work/cmake.log"
lib="$(cd ../third_party/audio/runtimes/osx-arm64/native && pwd)"
build_checks() {
  swiftc -O -import-objc-header ios/Antinex/Bridge/Antinex-Bridging.h \
    ios/Antinex/Engine/{LinkRules,TextClassifier,AudioClassifier}.swift ios/Antinex/Storage/CheckStore.swift \
    ios/SharedImport/ShareInbox.swift "$work/engine.o" "${objects[@]}" \
    "$work/audio/libantinex_audio.a" "$work/audio/opus/libopus.a" "$lib/libonnxruntime.dylib" \
    -Xlinker -rpath -Xlinker "$lib" -lc++ "$@"
}
mkdir -p "$work/Library/Application Support"
swiftc ios/Antinex/Engine/LinkRules.swift e2e/ios/LinkRulesTests.swift -o "$work/rules"
build_checks e2e/ios/CheckStoreTests.swift -o "$work/checks"
export CFFIXED_USER_HOME="$work"
profile='(version 1) (allow default) (deny network*)'
sandbox-exec -p "$profile" "$work/rules"
sandbox-exec -p "$profile" "$work/checks" "$work" write
sandbox-exec -p "$profile" "$work/checks" "$work" read
swiftc ios/Antinex/Storage/VaultDisk.swift e2e/ios/VaultDiskTests.swift -o "$work/vault"
sandbox-exec -p "$profile" "$work/vault" "$work/vault.axv"
build_checks e2e/ios/InboxTests.swift -o "$work/inbox"
sandbox-exec -p "$profile" "$work/inbox" "$work" interrupt
sandbox-exec -p "$profile" "$work/inbox" "$work" recover
build_checks e2e/ios/TextTests.swift -o "$work/text-tests"
sandbox-exec -p "$profile" "$work/text-tests" "$work"

build_checks e2e/ios/AudioTests.swift -o "$work/audio-tests"
say -v Paulina -o "$work/test.aiff" "Hoy la biblioteca abre por la mañana. Nos vamos a encontrar en la puerta para caminar juntos al parque."
ffmpeg -v error -i "$work/test.aiff" -ac 1 -ar 48000 -c:a libopus -b:a 24k "$work/test.ogg"
sandbox-exec -p "$profile" "$work/audio-tests" "$work"
