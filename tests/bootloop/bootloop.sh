#!/bin/sh
# Boot-loop harness: count clean boots to the SDDM greeter, verify the test condition actually held,
# then reboot. Disarm: touch /var/lib/bootloop/STOP. Setup and arming: tests/bootloop/README.md.
# $D/home_entry holds the GRUB entry to restore when the run ends (e.g. the daily entry's id).
D=/var/lib/bootloop
[ -f $D/enabled ] || exit 0
[ -f $D/STOP ] && exit 0
# greeter UI actually loaded and connected to sddm (process existing is not enough: it starts
# seconds before anything is drawn)
greeter_up() { journalctl -b -u sddm -q --no-pager -g 'Message received from greeter: Connect' -n 1 2>/dev/null | grep -q .; }
i=0
until greeter_up; do i=$((i+1)); [ $i -ge 300 ] && break; sleep 1; done
if greeter_up; then greeter=yes; else greeter=no; fi
greeter_t=$(cut -d" " -f1 /proc/uptime)
sleep "$(cat $D/dwell 2>/dev/null || echo 5)"
MINUP=$(cat $D/minup 2>/dev/null || echo 60)
while [ "$(cut -d. -f1 /proc/uptime)" -lt "$MINUP" ]; do sleep 1; done
[ -f $D/STOP ] && exit 0
# --- every prior boot must be counted or reported FROZEN (freezes here can self-reset) ---
/usr/local/sbin/bootloop-checkfrozen.py >/dev/null 2>&1 || echo "$(date -Is) WARN checkfrozen failed" >> $D/log
# fail-fast only when $D/failfast exists (capture runs keep going to collect several freezes)
if [ -f $D/failfast ] && grep -q "^FROZEN" $D/log; then
  grub-editenv /boot/grub/grubenv set saved_entry="$(cat $D/home_entry)"
  rm -f $D/enabled; touch $D/STOP
  echo "$(date -Is) FAILFAST: freeze detected, loop stopped, grub default restored" >> $D/log
  sync; exit 0
fi
# --- archive pstore records; they belong to the PREVIOUS boot (journal index -1) ---
mkdir -p $D/captures
prev=$(journalctl --list-boots --no-pager | awk '$1 == "-1" {print $2}')
for f in /var/lib/systemd/pstore/*; do
  [ -f "$f" ] || continue
  mkdir -p "$D/captures/$prev"
  mv "$f" "$D/captures/$prev/" && echo "$(date -Is) CAPTURE of_boot=$prev file=$(basename "$f") lines=$(wc -l < "$D/captures/$prev/$(basename "$f")")" >> $D/log
done
# --- verify the condition under test (times in seconds since boot) ---
us() { systemctl show "$1" -p "$2" --value; }
RU=radeon-after-udev.service; grep -qw radeon_last /proc/cmdline && RU=radeon-last.service
trig_done=$(us systemd-udev-trigger.service ActiveEnterTimestampMonotonic)
modprobe_start=$(us $RU ExecMainStartTimestampMonotonic)
radeon_taint=$(dmesg 2>/dev/null | grep -m1 "radeon: loading out-of-tree" | sed -E "s/^\[ *([0-9.]+)\].*/\1/")
gen2=$(dmesg 2>/dev/null | grep -m1 "enabling PCIE gen 2" | sed -E "s/^\[ *([0-9.]+)\].*/\1/")
radeon=$(lsmod | grep -c "^radeon ")
amdgpu=$(lsmod | grep -c "^amdgpu ")
bl_start=$(us "systemd-backlight@backlight:acpi_video0.service" ExecMainStartTimestampMonotonic)
radeon_done=$(us $RU ActiveEnterTimestampMonotonic)
ply_quit=$(us plymouth-quit.service ActiveEnterTimestampMonotonic)
valid=yes
# backlight restore must start only after radeon finished loading (the fix under test)
if [ -e /sys/class/backlight/acpi_video0 ]; then
  # firmware (ACPI) backlight present: its restore must start only after radeon finished loading
  [ -n "$bl_start" ] && [ -n "$radeon_done" ] && [ "$radeon_done" -gt 0 ] && [ "$bl_start" -gt "$radeon_done" ] || valid=no
  bltype=acpi
else
  # native-backlight test: the firmware path must be absent and radeon's own backlight present
  [ -e /sys/class/backlight/radeon_bl0 ] || valid=no
  bltype=native
fi
[ "$radeon" = 1 ] || valid=no
[ "$amdgpu" = 0 ] || valid=no
[ -n "$modprobe_start" ] && [ "$modprobe_start" -gt "$trig_done" ] || valid=no
line="boot=$(cat /proc/sys/kernel/random/boot_id) greeter=$greeter greeter_t=$greeter_t trig_done=$(awk "BEGIN{print $trig_done/1e6}") radeon_modprobe=$(awk "BEGIN{print ${modprobe_start:-0}/1e6}") radeon_taint=$radeon_taint gen2=$gen2 radeon_done=$(awk "BEGIN{print ${radeon_done:-0}/1e6}") bl_start=$(awk "BEGIN{print ${bl_start:-0}/1e6}") ply_quit=$(awk "BEGIN{print ${ply_quit:-0}/1e6}") radeon=$radeon amdgpu=$amdgpu bl=$bltype kernel=$(uname -r)"
if [ "$valid" != yes ]; then
  echo "$(date -Is) INVALID (test condition not met, loop stopped) $line" >> $D/log
  touch $D/STOP; sync; exit 0
fi
n=$(( $(cat $D/count 2>/dev/null || echo 0) + 1 )); echo $n > $D/count
echo "$(date -Is) n=$n $line" >> $D/log
sync
if [ $n -ge "$(cat $D/cap)" ]; then
  rm -f $D/enabled
  grub-editenv /boot/grub/grubenv set saved_entry="$(cat $D/home_entry)"
  /usr/local/sbin/bootloop-checkfrozen.py >/dev/null 2>&1
  echo "$(date -Is) DONE: grub default set back to $(cat $D/home_entry)" >> $D/log
  sync
fi
systemctl reboot
