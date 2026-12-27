#!/usr/bin/env bash
# Open a window that mirrors the watch and lets you control it with mouse and keyboard.
# Needs Wireless debugging on (watch on the same Wi-Fi). Right-click = back, middle-click = home.
ADBBIN="${ADB:-$HOME/android-platform-tools/platform-tools/adb}"
export ADB_MDNS_OPENSCREEN=1
"$ADBBIN" start-server >/dev/null 2>&1
S="$("$ADBBIN" devices -l | awk '$2=="device" && /model:SM_R895F/{print $1; exit}')"
if [ -z "$S" ]; then
  for _ in 1 2 3 4 5 6; do
    hp="$("$ADBBIN" mdns services 2>/dev/null | awk '/_adb-tls-connect/{print $NF; exit}')"
    [ -n "$hp" ] && "$ADBBIN" connect "$hp" >/dev/null 2>&1 && break
    sleep 1
  done
  S="$("$ADBBIN" devices -l | awk '$2=="device" && /model:SM_R895F/{print $1; exit}')"
fi
[ -n "$S" ] || { echo "Watch not found. Turn on Wireless debugging on the watch (same Wi-Fi) and try again."; exit 2; }
cd "$HOME/scrcpy-app/scrcpy-linux-x86_64-v5.2" || exit 1
ADB="$ADBBIN" exec ./scrcpy -s "$S" --window-title="Galaxy Watch 4 Classic" --no-audio --max-fps=30 --window-width=640 --window-height=640
