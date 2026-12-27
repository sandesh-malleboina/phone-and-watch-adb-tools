#!/usr/bin/env bash
# Pair this computer with the watch's wireless debugging, connect, then run the read-only check.
#
# Usage:  pair.sh CODE [PAIRING_PORT]
#   CODE          the 6-digit "Wi-Fi pairing code" on the watch's "Pair new device" screen
#   PAIRING_PORT  only needed if the port cannot be discovered automatically
set -u

ADB="${ADB:-$HOME/android-platform-tools/platform-tools/adb}"
IP="${WATCH_IP:-192.168.0.11}"
CODE="${1:?usage: pair.sh CODE [PAIRING_PORT]}"
PORT="${2:-}"
HERE="$(dirname "$(readlink -f "$0")")"

export ADB_MDNS_OPENSCREEN=1
"$ADB" start-server >/dev/null 2>&1

# Find the pairing port the watch is advertising (it only exists while the pairing screen is open).
if [ -z "$PORT" ]; then
  for _ in 1 2 3 4 5 6 7 8; do
    hp="$("$ADB" mdns services 2>/dev/null | awk '/_adb-tls-pairing/{print $NF; exit}')"
    if [ -n "$hp" ]; then IP="${hp%:*}"; PORT="${hp##*:}"; break; fi
    sleep 1
  done
fi
if [ -z "$PORT" ]; then
  echo "Could not find the pairing port. Keep the 'Pair new device' screen open and run:"
  echo "  pair.sh $CODE PORT     (PORT = the number after the colon on that screen)"
  exit 3
fi

echo "Pairing with $IP:$PORT ..."
out="$("$ADB" pair "$IP:$PORT" "$CODE" 2>&1)"
echo "$out"
if ! echo "$out" | grep -qi 'successfully paired'; then
  echo "Pairing failed - the code has probably expired. Tap 'Pair new device' again and retry with the new code."
  exit 4
fi

# Drop any stale entry, then connect to the debugging port the watch advertises.
"$ADB" disconnect >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8; do
  hp="$("$ADB" mdns services 2>/dev/null | awk '/_adb-tls-connect/{print $NF; exit}')"
  if [ -n "$hp" ] && "$ADB" connect "$hp" 2>&1 | grep -qi 'connected to'; then break; fi
  sleep 1
done
sleep 2
"$ADB" devices -l

if "$ADB" devices -l | awk '$2=="device" && /model:SM_R895F/{f=1} END{exit !f}'; then
  exec "$HERE/watch-check.sh"
else
  echo "Paired, but not connected yet. Tell Claude 'paired' and it will finish the connection."
fi
