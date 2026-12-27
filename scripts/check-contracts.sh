#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
api=${1:-backend}
for f in opinion.ts review.json; do
  cmp "shared/contracts/$f" "$api/contracts/$f"
done
echo 'OK · Antinex API v1'
