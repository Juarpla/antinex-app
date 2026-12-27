#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${1:?Pass an absolute output directory}"
mkdir -p "$out"
src=third_party/fasttext/src
for file in "$src"/*.cc; do
  obj="$out/$(basename "$file" .cc).o"
  if [[ ! -f "$obj" || "$file" -nt "$obj" ]]; then
    "${CXX:-c++}" -O2 -std=c++17 -DNDEBUG -include cstdint -c "$file" -o "$obj"
  fi
done
objects=()
for obj in "$out"/*.o; do
  [[ "$obj" == */main.o ]] || objects+=("$obj")
done
"${CXX:-c++}" -pthread "${objects[@]}" "$out/main.o" -o "$out/fasttext"
if [[ -f ml/text/probe.cc ]]; then
  "${CXX:-c++}" -std=c++17 -O2 -DNDEBUG -include cstdint -pthread shared/text/TextEngine.cc ml/text/probe.cc "${objects[@]}" -o "$out/probe"
fi
