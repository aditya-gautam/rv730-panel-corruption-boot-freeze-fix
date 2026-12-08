#!/bin/bash
# 1 Hz thermal/EC logger. Read-only. Output: /var/lib/thermlog/<boot-start>.csv
mkdir -p /var/lib/thermlog
modprobe ec_sys 2>/dev/null
F=/var/lib/thermlog/$(date +%Y%m%d-%H%M%S).csv
echo "t,uptime,c0,c1,c2,c3,tz0,tz1,gpu_radeon,fan_rpm,ec_otpc,ec_vgat,ec_chpt,ec_cput,ec_syst,ec_dts1,ec_dts2,ec_flags60,ec_flvl,ec_fanraw,freq0,load1" > "$F"
H=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = coretemp ] && echo $h; done)
while :; do
  R=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = radeon ] && cat $h/temp1_input; done 2>/dev/null)
  FAN=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = dell_smm ] && cat $h/fan1_input; done 2>/dev/null)
  E=$(od -An -tu1 -j 0x55 -N 0x15 /sys/kernel/debug/ec/ec0/io 2>/dev/null)
  set -- $E
  echo "$(date +%s),$(cut -d" " -f1 /proc/uptime),$(cat $H/temp2_input),$(cat $H/temp3_input),$(cat $H/temp4_input),$(cat $H/temp5_input),$(cat /sys/class/thermal/thermal_zone0/temp),$(cat /sys/class/thermal/thermal_zone1/temp),$R,$FAN,$1,$2,$3,$4,$5,$6,$7,${12},${15},$((${20}*256+${21})),$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq),$(cut -d" " -f1 /proc/loadavg)" >> "$F"
  sleep 1
done
