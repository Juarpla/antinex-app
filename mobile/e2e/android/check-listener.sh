#!/usr/bin/env bash
set -euo pipefail

device="${1:?Pass a dedicated Android emulator serial}"
apk="${2:?Pass the Antinex debug APK}"
package=com.antinex
listener="$package/.ingress.ShieldNotificationListener"
adb_cmd=(adb -s "$device")

[[ "$device" == emulator-* ]] || { echo "Use a dedicated emulator." >&2; exit 2; }
if "${adb_cmd[@]}" shell pm path "$package" | grep -q '^package:'; then
  echo "Use an emulator without Antinex installed so the native process starts cold." >&2
  exit 2
fi

"${adb_cmd[@]}" install "$apk" >/dev/null
trap '"${adb_cmd[@]}" shell cmd notification disallow_listener "$listener" >/dev/null 2>&1 || true' EXIT
"${adb_cmd[@]}" shell cmd notification allow_listener "$listener" >/dev/null

wait_for_log() {
  local marker="$1" pid trace
  for _ in {1..25}; do
    pid="$("${adb_cmd[@]}" shell pidof -s "$package" | tr -d '\r' || true)"
    if [[ -n "$pid" ]]; then
      trace="$("${adb_cmd[@]}" logcat -d --pid="$pid" -s AntinexH0:I)"
      if grep -q "$marker" <<< "$trace"; then
        printf '%s\n' "$trace"
        return
      fi
    fi
    sleep 1
  done
  echo "Could not observe $marker." >&2
  return 1
}

wait_for_log listener_connected >/dev/null
"${adb_cmd[@]}" shell cmd notification post -t 'Antinex H0 fixture' antinex_h0 'A synthetic notification' >/dev/null
trace="$(wait_for_log notification_received)"
printf '%s\n' "$trace"

if grep -Eq 'rn_bootstrap|rn_host_created' <<< "$trace"; then
  echo "The notification path initialized React Native." >&2
  exit 1
fi

"${adb_cmd[@]}" shell am start -n "$package/.MainActivity" >/dev/null
wait_for_log rn_host_created
