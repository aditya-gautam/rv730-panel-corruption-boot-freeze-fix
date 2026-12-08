#!/bin/bash
# kbd-backlight-keeper: keep the Dell keyboard (and touchpad-strip) backlight on.
# The firmware switches it off together with the LCD (screen blank / lock) and does not switch it
# back on when the screen wakes, while sysfs still reads the old level, so nothing in Linux notices.
# Timeout: this BIOS accepts only 1m/5m/15m; any other value (including 0s) falls back to 0s,
# which turned the light off. 15m is the longest it accepts.
# Re-apply triggers (polled once a second; each trigger re-applies at +2 s and +8 s; at most once per 10 s):
#   - the panel brightness changed (KDE fades it down on blank and back up on wake)
#   - keyboard/touchpad activity (i8042 IRQs) after >= 60 s with none (covers the 15m timeout too)
# Each write is a Dell SMBIOS (SMM) call, so nothing is written during boot.
L=/sys/class/leds/dell::kbd_backlight
B=/sys/class/backlight/radeon_bl0/actual_brightness
LEVEL=$(cat $L/max_brightness)
sleep 20                                    # well clear of the post-greeter link-PM burst
apply() { echo 15m > $L/stop_timeout; echo 1 > $L/brightness; echo $LEVEL > $L/brightness; last=$SECONDS; }
i8042() { awk '/i8042/ {s=0; for (i=2; i<=9; i++) s+=$i; t+=s} END {print t+0}' /proc/interrupts; }
apply; logger -t kbd-backlight "on (level $LEVEL, 15m timeout)"
pb=$(cat $B); pi=$(i8042); idle=0
while sleep 1; do
  b=$(cat $B); i=$(i8042)
  if [ "$i" != "$pi" ]; then active=1; else active=0; idle=$((idle+1)); fi
  why=""
  [ "$b" != "$pb" ] && [ "$b" -gt 0 ] && why="panel brightness $pb->$b"
  [ $active = 1 ] && [ $idle -ge 60 ] && why="input after ${idle}s idle"
  # apply twice: the screen takes a few seconds to come fully back, and a write made while it is
  # still waking is ignored by the firmware (seen 2026-12-06)
  if [ -n "$why" ] && [ $((SECONDS-last)) -ge 10 ]; then sleep 2; apply; sleep 6; apply; logger -t kbd-backlight "re-applied twice ($why)"; fi
  [ $active = 1 ] && idle=0
  pb=$b; pi=$i
done
