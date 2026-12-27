#!/usr/bin/env bash
# Read-only health check of a Wear OS watch (Galaxy Watch 4 Classic) over ADB.
# It only reads: getprop, dumpsys, pm list, settings list, sysfs. Nothing on the watch is changed.
#
# Usage:  watch-check.sh [serial]
#   serial = the IP:port shown by "adb devices" (default: the first connected device)
# Output: a short summary on screen, raw dumps in ./reports/<timestamp>/
set -u

ADB="${ADB:-$HOME/android-platform-tools/platform-tools/adb}"
[ -x "$ADB" ] || { echo "adb not found at $ADB" >&2; exit 1; }

SERIAL="${1:-$("$ADB" devices -l | awk '$2=="device" && /model:SM_R895F/{print $1; exit}')}"
[ -n "$SERIAL" ] || { echo "No connected device. Pair and connect the watch first." >&2; exit 2; }

HERE="$(dirname "$(readlink -f "$0")")"
OUT="$HERE/reports/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"

sh_()  { timeout 90 "$ADB" -s "$SERIAL" shell "$@" 2>&1 </dev/null; }
save() { local name="$1"; shift; sh_ "$@" > "$OUT/$name.txt"; }

echo "Collecting from $SERIAL into $OUT ..."

# --- identity / firmware / lock state
save props            getprop
# --- battery
save battery          dumpsys battery
save batterystats     dumpsys batterystats --charged
save batteryproperties dumpsys batteryproperties
save power_supply     'for d in /sys/class/power_supply/*; do echo "== $d"; for f in uevent status health capacity cycle_count battery_cycle fg_asoc bsoh fg_full_cap fg_fullcapnom fg_fullcaprep charge_full charge_full_design charge_counter energy_full voltage_now voltage_avg current_now current_avg temp batt_temp time_to_full_now; do if [ -e "$d/$f" ]; then echo "-- $f"; cat "$d/$f" 2>&1; fi; done; done'
# --- what is keeping it awake / using CPU
save power            dumpsys power
save deviceidle       dumpsys deviceidle
save cpuinfo          dumpsys cpuinfo
save top              'top -b -n 1 -m 25 2>/dev/null || top -n 1 | head -40'
save uptime           'uptime; cat /proc/uptime'
# --- radios
save telephony        dumpsys telephony.registry
save subscriptions    dumpsys isub
save connectivity     dumpsys connectivity
save wifi             'dumpsys wifi | head -150'
save bluetooth        'dumpsys bluetooth_manager | head -120'
# --- settings
save settings_global  settings list global
save settings_secure  settings list secure
save settings_system  settings list system
# --- packages
save packages_all      pm list packages
save packages_disabled pm list packages -d
save packages_user     pm list packages -3
save packages_system   pm list packages -s
# --- storage / memory
save storage          'df -h /data 2>/dev/null; echo; cat /proc/meminfo | head -8'

p() { grep -m1 "^\[$1\]:" "$OUT/props.txt" | sed 's/^\[[^]]*\]: \[\(.*\)\]$/\1/'; }
row() { printf '  %-26s %s\n' "$1" "${2:-(not reported)}"; }

echo
echo "================ WATCH ================"
row "Model"               "$(p ro.product.model)  [$(p ro.product.name) / $(p ro.product.device)]"
row "Build"               "$(p ro.build.display.id)"
row "Android / SDK"       "$(p ro.build.version.release) / $(p ro.build.version.sdk)"
row "One UI"              "$(p ro.build.version.oneui)"
row "Security patch"      "$(p ro.build.version.security_patch)"
row "Build date"          "$(p ro.build.date)"
row "Bootloader"          "$(p ro.boot.bootloader)"
row "Modem"               "$(p gsm.version.baseband)"
row "CSC / region"        "$(p ro.csc.sales_code) $(p ro.csc.country_code)"
row "Verified boot"       "$(p ro.boot.verifiedbootstate)  flash.locked=$(p ro.boot.flash.locked)  device_state=$(p ro.boot.vbmeta.device_state)"
row "Knox warranty bit"   "$(p ro.boot.warranty_bit)$(p ro.warranty_bit)"
row "OEM unlock"          "supported=$(p ro.oem_unlock_supported) allowed=$(p sys.oem_unlock_allowed)"
row "SIM state / operator" "$(p gsm.sim.state) / $(p gsm.operator.alpha) / $(p gsm.network.type)"

echo
echo "================ BATTERY (dumpsys battery) ================"
sed 's/^/  /' "$OUT/battery.txt"

echo
echo "================ BATTERY CAPACITY / DRAIN (batterystats since last full charge) ================"
grep -E -i 'Estimated battery capacity|learned battery capacity|Capacity:|Time on battery:|Time on battery screen off|Total run time|Discharge:|Screen on discharge|Screen off discharge|Screen doze discharge|Amount discharged|Start clock time|Mobile radio active time|Cellular Sleep time|Cellular Idle time|Cellular Rx time|Cellular Tx time|Wifi Sleep|Wifi kernel active|Screen on:|Device light dozing|Device full dozing' "$OUT/batterystats.txt" | sed 's/^ */  /' | head -40
echo
echo "  -- Estimated power use (top consumers) --"
awk '/Estimated power use/{f=1} f{print "  " $0; n++} n>28{exit}' "$OUT/batterystats.txt"

echo
echo "================ SYSFS BATTERY NODES (often blocked without root) ================"
grep -v -i 'permission denied' "$OUT/power_supply.txt" | sed 's/^/  /' | head -60

echo
echo "================ WAKE LOCKS HELD NOW ================"
awk '/Wake Locks: size=/{f=1} f{print "  " $0; n++} /^$/{if(f)exit} n>20{exit}' "$OUT/power.txt"

echo
echo "================ PACKAGES ================"
row "Total / system / user" "$(wc -l < "$OUT/packages_all.txt") / $(wc -l < "$OUT/packages_system.txt") / $(wc -l < "$OUT/packages_user.txt")"
row "Disabled"            "$(wc -l < "$OUT/packages_disabled.txt")"

echo
echo "Raw dumps: $OUT"
