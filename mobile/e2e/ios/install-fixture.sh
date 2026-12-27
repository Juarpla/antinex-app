#!/usr/bin/env bash
set -euo pipefail

simulator="${1:?Pass a booted iOS Simulator UUID}"
script_dir="$(cd "$(dirname "$0")" && pwd)"
fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT
fixture_app="$fixture_dir/AntinexH0Fixture.app"
mkdir -p "$fixture_app"

sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
xcrun swiftc -parse-as-library -target "$(uname -m)-apple-ios15.1-simulator" -sdk "$sdk" \
  "$script_dir/ShareFixtureApp.swift" -o "$fixture_app/AntinexH0Fixture"

cat > "$fixture_app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.antinex.h0fixture</string>
  <key>CFBundleExecutable</key><string>AntinexH0Fixture</string>
  <key>CFBundleDisplayName</key><string>Antinex H0 Fixture</string>
  <key>CFBundleName</key><string>AntinexH0Fixture</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
  <key>MinimumOSVersion</key><string>15.1</string>
  <key>UILaunchScreen</key><dict/>
</dict>
</plist>
PLIST

# A local QA voice only. No speech sample ships in the product.
say -v Samantha -o "$fixture_dir/test.aiff" "Today the library opens in the morning. We will meet at the door and walk to the park together."
ffmpeg -v error -i "$fixture_dir/test.aiff" -ac 1 -ar 48000 -c:a libopus -b:a 24k "$fixture_app/voice.ogg"
codesign --force --sign - "$fixture_app"
xcrun simctl install "$simulator" "$fixture_app"
