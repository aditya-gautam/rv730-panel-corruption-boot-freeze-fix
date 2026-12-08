#!/bin/bash
# Controlled-load cooling characterisation. Stage markers -> /var/lib/thermlog/cooltest-<ts>.log
# Data comes from thermlog.service (1 Hz). Aborts a stage if any core >= 82 C or TZ01 >= 80 C.
L=/var/lib/thermlog/cooltest-$(date +%Y%m%d-%H%M%S).log
CPU=/sys/devices/system/cpu
H=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = coretemp ] && echo $h; done)
maxcore(){ cat $H/temp[2-5]_input | sort -n | tail -1; }
log(){ echo "$(date +%s) $(cut -d" " -f1 /proc/uptime) $*" | tee -a $L; }
GOV=$(cat $CPU/cpu0/cpufreq/scaling_governor); BOOST=$(cat $CPU/cpufreq/boost)
restore(){ pkill -f "openssl speed" ; for c in $CPU/cpu[0-9]*/cpufreq; do echo 2134000 > $c/scaling_max_freq; echo $GOV > $c/scaling_governor; done; echo $BOOST > $CPU/cpufreq/boost; systemctl start thermal-guard; log RESTORED; }
trap restore EXIT
systemctl stop thermal-guard; echo 0 > $CPU/cpufreq/boost
setf(){ for c in $CPU/cpu[0-9]*/cpufreq; do echo performance > $c/scaling_governor; echo $1 > $c/scaling_max_freq; done; }
cstate(){ for s in 0 1 2 3 4 5; do t=0; for c in $CPU/cpu[0-9]*; do t=$((t+$(cat $c/cpuidle/state$s/time))); done; echo -n "$(cat $CPU/cpu0/cpuidle/state$s/name)=$t "; done; }
stage(){ # name nthreads freq minsec maxsec
  setf $3; log "BEGIN $1 n=$2 f=$3"
  for i in $(seq 1 $2); do taskset -c $((i-1)) openssl speed -seconds 900 sha256 >/dev/null 2>&1 & done
  s=$(date +%s); hist=()
  while :; do sleep 2; m=$(maxcore); t=$(( $(date +%s)-s )); hist+=($m)
    tz=$(cat /sys/class/thermal/thermal_zone1/temp)
    if [ $m -ge 82000 ] || [ $tz -ge 80000 ]; then log "ABORT $1 core=$m tz1=$tz t=$t"; pkill -f "openssl speed"; return 1; fi
    n=${#hist[@]}
    if [ $t -ge $4 ] && [ $n -gt 60 ]; then d=$(( ${hist[$((n-1))]} - ${hist[$((n-61))]} )); [ ${d#-} -le 1000 ] && { log "STEADY $1 core=$m tz1=$tz t=$t"; break; }; fi
    [ $t -ge $5 ] && { log "MAXTIME $1 core=$m tz1=$tz t=$t"; break; }
  done
  pkill -f "openssl speed"; log "END $1"; return 0; }
setf 2133000
log "IDLE-CSTATE start $(cstate)"; sleep 120; log "IDLE-CSTATE end $(cstate)"
log "IDLE core=$(maxcore)"
stage L8-1199 8 1199000 240 600 || { sleep 300; }
stage L1-2133 1 2133000 240 600 || exit 0
stage L2-2133 2 2133000 240 600 || exit 0
stage L4-2133 4 2133000 240 600 || exit 0
stage L8-1599 8 1599000 240 600 || exit 0
stage L8-2133 8 2133000 240 600
log "COOLDOWN"; setf 2133000; sleep 480; log "COOLDOWN-END core=$(maxcore)"
log DONE
