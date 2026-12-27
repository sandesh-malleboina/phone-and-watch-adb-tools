#!/usr/bin/env bash
# Speed / battery tuning for the Galaxy Watch 4 Classic over ADB. Everything here is reversible.
#
#   tune.sh apply   disable the packages in tune/disable-list.txt, set animations to 0.5x
#   tune.sh undo    re-enable every package this script disabled, animations back to 1.0x
#   tune.sh status  show which listed packages are currently disabled
#
# It never touches the active watch face, and it refuses anything not in the list.
set -u

ADB="${ADB:-$HOME/android-platform-tools/platform-tools/adb}"
HERE="$(dirname "$(readlink -f "$0")")"
LIST="$HERE/tune/disable-list.txt"
DONE="$HERE/tune/disabled-by-tune.txt"     # what this script actually switched off
LOG="$HERE/tune/tune.log"

S="${SERIAL:-$("$ADB" devices -l | awk '$2=="device" && /model:SM_R895F/{print $1; exit}')}"
[ -n "$S" ] || { echo "No connected watch." >&2; exit 2; }
sh_() { timeout 60 "$ADB" -s "$S" shell "$@" 2>&1 </dev/null; }
pkgs() { sed -E 's/#.*//; s/\|.*//; s/[[:space:]]//g' "$LIST" | grep -E '^[A-Za-z0-9_.]+$'; }
say() { echo "$*"; echo "$(date '+%F %T') $*" >> "$LOG"; }

case "${1:-}" in
  apply)
    face="$(sh_ 'dumpsys wallpaper 2>/dev/null | grep -m1 -o "com.samsung.android.watch.watchface.[a-z]*"' | tr -d '\r')"
    enabled="$(sh_ pm list packages -e | tr -d '\r' | sed 's/^package://')"
    touch "$DONE"
    for p in $(pkgs); do
      if [ -n "$face" ] && [ "$p" = "$face" ]; then say "skip  $p (active watch face)"; continue; fi
      if ! echo "$enabled" | grep -qx "$p"; then say "skip  $p (not installed or already disabled)"; continue; fi
      sh_ am force-stop "$p" >/dev/null
      out="$(sh_ pm disable-user --user 0 "$p" | tr -d '\r')"
      if echo "$out" | grep -q 'new state: disabled-user'; then
        grep -qx "$p" "$DONE" || echo "$p" >> "$DONE"; say "off   $p"
      else
        say "FAIL  $p : $out"
      fi
    done
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do sh_ settings put global "$k" 0.5; done
    say "animations set to 0.5x"
    ;;
  undo)
    [ -s "$DONE" ] || { echo "Nothing recorded as disabled by this script."; }
    for p in $(cat "$DONE" 2>/dev/null); do
      out="$(sh_ pm enable "$p" | tr -d '\r')"; say "on    $p : $out"
    done
    : > "$DONE"
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do sh_ settings put global "$k" 1.0; done
    say "animations back to 1.0x"
    ;;
  status)
    dis="$(sh_ pm list packages -d | tr -d '\r' | sed 's/^package://')"
    for p in $(pkgs); do if echo "$dis" | grep -qx "$p"; then echo "disabled  $p"; else echo "enabled   $p"; fi; done
    echo "animation scales: $(sh_ 'settings get global window_animation_scale; settings get global transition_animation_scale; settings get global animator_duration_scale' | tr -d '\r' | tr '\n' ' ')"
    ;;
  *) echo "usage: tune.sh apply|undo|status" >&2; exit 1 ;;
esac
