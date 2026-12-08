#!/bin/sh
# thermal-guard: temperature-driven CPU frequency cap (i7-940XM, no RAPL, acpi-cpufreq).
# Bursts keep full turbo; sustained heat steps the cap down one frequency step every PERIOD s at
# or above HOT; cooling at or below COOL steps it back up. Never reduces the core count.
# Why: the BIOS ACPI trip points are unusable (TZ01 passive 95 C is above critical 85 C), so the
# kernel's passive cooling never engages and the machine hard-powers-off at ~85 C instead.
STEPS="1199000 1333000 1466000 1599000 1733000 1866000 1999000 2133000 TURBO"
HOT=${HOT:-78} COOL=${COOL:-70} PERIOD=${PERIOD:-5}
BOOST=/sys/devices/system/cpu/cpufreq/boost
temp() {  # hottest of ACPI TZ01 (the zone with the 85C critical trip) and the cores
  t=$(( $(cat /sys/class/thermal/thermal_zone1/temp) / 1000 ))
  for c in /sys/devices/platform/coretemp.0/hwmon/hwmon*/temp*_input; do
    [ -r "$c" ] || continue; v=$(( $(cat "$c") / 1000 )); [ "$v" -gt "$t" ] && t=$v
  done; echo "$t"; }
apply() {
  if [ "$1" = TURBO ]; then f=2134000; b=1; else f=$1; b=0; fi
  echo "$b" > "$BOOST" 2>/dev/null
  for m in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do echo "$f" > "$m"; done; }
down() { p=""; for s in $STEPS; do [ "$s" = "$1" ] && { echo "${p:-$1}"; return; }; p=$s; done; echo "$1"; }
up()   { f=0; for s in $STEPS; do [ $f = 1 ] && { echo "$s"; return; }; [ "$s" = "$1" ] && f=1; done; echo "$1"; }
cur=TURBO; apply "$cur"
trap 'apply TURBO; exit 0' TERM INT
while :; do
  t=$(temp)
  if [ "$t" -ge "$HOT" ]; then n=$(down "$cur"); elif [ "$t" -le "$COOL" ]; then n=$(up "$cur"); else n=$cur; fi
  [ "$n" != "$cur" ] && { apply "$n"; echo "temp=${t}C cap $cur -> $n"; cur=$n; }
  sleep "$PERIOD"
done
