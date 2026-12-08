#!/bin/bash
# Safety guard for fan-control experiments. If any CPU core >= 72 C or the GPU >= 78 C (or on exit),
# restore: dell_smm pwm1=255 and EC bytes 0x60=0x41, 0x63=0xff (the baseline). Logs to /var/lib/thermlog/fanguard.log
L=/var/lib/thermlog/fanguard.log; mkdir -p /var/lib/thermlog
H=$(grep -l dell_smm /sys/class/hwmon/*/name | xargs dirname)
C=$(grep -l coretemp /sys/class/hwmon/*/name | xargs dirname)
R=$(grep -l radeon /sys/class/hwmon/*/name | xargs dirname)
EC=/sys/kernel/debug/ec/ec0/io
wb(){ printf "\\x$(printf %02x $2)" | dd of=$EC bs=1 seek=$1 conv=notrunc status=none; }
restore(){ echo 255 > $H/pwm1 2>/dev/null; wb $((0x60)) $((0x41)); wb $((0x63)) $((0xff)); echo "$(date +%T) RESTORED baseline ($1)" >> $L; }
trap "restore exit; exit 0" TERM INT
echo "$(date +%T) guard start" >> $L
while :; do
  c=$(cat $C/temp*_input | sort -n | tail -1); g=$(cat $R/temp1_input)
  if [ $c -ge 72000 ] || [ $g -ge 78000 ]; then restore "temp core=$c gpu=$g"; exit 0; fi
  sleep 1
done
