#!/bin/sh
# wait-touchpad.sh: event-based gate run before `modprobe radeon` (radeon-after-udev.service drop-in).
# radeon's first ~0.2 s of init overlapping the PS/2 touchpad probe (i8042 -> embedded controller)
# is one of the boot-freeze triggers on this machine. With the cmdline token radeon_after_touchpad,
# wait until the Synaptics input device is registered (probe finished), at most 10 s.
# Without the token, do nothing.
grep -qw radeon_after_touchpad /proc/cmdline || exit 0
i=0
while ! grep -qs "SynPS/2 Synaptics TouchPad" /sys/class/input/input*/name; do
  i=$((i+1)); [ $i -ge 500 ] && { echo "wait-touchpad: timeout after 10 s" > /dev/kmsg; exit 0; }
  sleep 0.02
done
echo "wait-touchpad: touchpad registered after $((i*20)) ms; releasing radeon" > /dev/kmsg
exit 0
