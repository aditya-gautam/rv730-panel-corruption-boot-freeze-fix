#!/bin/bash
# fancurve: Linux-side fan curve for the Studio XPS 1645. Its EC runs the fan at max because the EC's
# external temperature sensors read 0. Dell SMM: 0x34a3 = BIOS fan control OFF (manual), 0x35a3 = back to BIOS,
# 0x01a3 ebx=(state<<8) sets fan 0. States: 0 = off, 1 = ~3000 rpm, 2 = ~4850 rpm (full).
# Input: hottest of the CPU cores and the GPU, smoothed over ~10 s so single-core bursts do not flap the fan.
# Curve: 0->1 at 50 C, 1->0 at 42 C, 1->2 at 68 C, 2->1 at 60 C.
# Failsafe: any exit -> full. An instant reading >= 78 C, or a failed sensor read -> full.
S="taskset -c 0 /usr/local/sbin/smmcall"
C=$(grep -l coretemp /sys/class/hwmon/*/name | xargs dirname)
R=$(grep -l radeon /sys/class/hwmon/*/name 2>/dev/null | xargs dirname)
F=$(grep -l dell_smm /sys/class/hwmon/*/name | xargs dirname)
set_state() { $S 0x01a3 $(printf 0x%x $(( $1 << 8 ))) >/dev/null; cur=$1; }
full() { set_state 2; logger -t fancurve "exit: fan set to full"; exit 0; }
trap full EXIT TERM INT
$S 0x34a3 0 >/dev/null || { logger -t fancurve "manual mode rejected by BIOS"; exit 1; }
cur=-1; set_state 1; ema=0
logger -t fancurve "manual fan control on (state 1)"
while :; do
  c=$(cat $C/temp*_input 2>/dev/null | sort -n | tail -1)
  g=$(cat $R/temp1_input 2>/dev/null || echo 0)
  if [ -z "$c" ]; then want=2; raw=0; t=0
  else
    raw=$(( (c > g ? c : g) / 1000 ))
    [ $ema -eq 0 ] && ema=$(( raw * 10 ))
    ema=$(( (ema * 8 + raw * 10 * 2) / 10 )); t=$(( ema / 10 ))
    if [ $raw -ge 78 ]; then want=2
    elif [ $cur -eq 2 ]; then if [ $t -le 60 ]; then want=1; else want=2; fi
    elif [ $cur -eq 1 ]; then if [ $t -ge 68 ]; then want=2; elif [ $t -le 42 ]; then want=0; else want=1; fi
    else if [ $t -ge 50 ]; then want=1; else want=0; fi
    fi
  fi
  if [ $want -ne $cur ]; then set_state $want; logger -t fancurve "t=${t}C (raw ${raw}C) -> state $want"; fi
  # the BIOS may take control back (AC events etc.): re-assert manual mode if the fan is at full unasked
  if [ $cur -lt 2 ] && [ "$(cat $F/fan1_input)" -gt 4300 ]; then $S 0x34a3 0 >/dev/null; set_state $cur; fi
  sleep 2
done
