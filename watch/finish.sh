#!/usr/bin/env bash
# Run this when you are done with the control window.
# It switches Wireless debugging OFF on the watch (while on, it keeps Wi-Fi awake and drains the battery)
# and closes the mirror window. This cuts the ADB link: to reconnect later, turn Wireless debugging
# back on in the watch's Developer options and start mirror.sh (the pairing is remembered).
ADB="${ADB:-$HOME/android-platform-tools/platform-tools/adb}"
S="$("$ADB" devices -l | awk '$2=="device" && /model:SM_R895F/{print $1; exit}')"
if [ -n "$S" ]; then
  "$ADB" -s "$S" shell input keyevent 3 >/dev/null 2>&1
  "$ADB" -s "$S" shell settings put global adb_wifi_enabled 0 && echo "Wireless debugging switched off on the watch."
else
  echo "Watch is not connected; nothing to switch off from here."
fi
pkill -x scrcpy 2>/dev/null && echo "Mirror window closed."
exit 0
