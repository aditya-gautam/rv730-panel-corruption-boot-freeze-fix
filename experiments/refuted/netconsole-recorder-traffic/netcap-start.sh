#!/bin/sh
# netcap (Dell side). Stream the kernel log to the capture host over the direct cable.
# Run by netcap.service, only when 'netcap' is on the kernel cmdline.
#
# Normal path (arch-netcap entry): netconsole is already live from the INITRAMFS via
#   netconsole.netconsole=+6665@<dell-ip>/eth0,...  (tg3 + netconsole in initramfs-linux-lts-netcap.img)
# so the link negotiates long before radeon. On those boots the NIC keeps the name eth0 (an UP
# interface cannot be renamed); NM 'maclink' matches by MAC so that is fine.
# Fallback path: if no target is live yet, create one on whichever interface has the tg3 MAC.
set -e
DELL_HW=<dell-nic-mac>
LOCAL_IP=<dell-ip>
MAC_IP=<capture-ip>
MAC_HW=<capture-mac>
[ -r /etc/netcap.conf ] && . /etc/netcap.conf   # optional overrides

modprobe netconsole
mountpoint -q /sys/kernel/config || mount -t configfs none /sys/kernel/config
live=0
# cmdline (initramfs) targets do not show up in configfs on 6.18 - detect via the registered console
grep -q '^netcon' /proc/consoles && live=1
if [ "$live" = 0 ]; then
	IF=$(for d in /sys/class/net/*; do [ "$(cat "$d/address")" = "$DELL_HW" ] && basename "$d"; done | head -1)
	T=/sys/kernel/config/netconsole/mac
	[ -d "$T" ] || mkdir "$T"
	echo "$IF"       > "$T/dev_name"
	echo "$LOCAL_IP" > "$T/local_ip"
	echo "$MAC_IP"   > "$T/remote_ip"
	echo "$MAC_HW"   > "$T/remote_mac"
	echo 6665        > "$T/local_port"
	echo 6666        > "$T/remote_port"
	echo 1           > "$T/extended"
	echo 1           > "$T/enabled"
	how="late:$IF"
else
	how="early"
fi
# Console loglevel gates what netconsole sends. Something later in boot drops it to 1 (emerg only);
# panics/oopses/lockups still get through (console_verbose). Optional 'netcap.loglevel=N' on the
# cmdline sets it for this boot. The marker briefly raises it to 3 so a KERN_CRIT line passes.
LVL=$(sed -n 's/.*netcap\.loglevel=\([0-9]*\).*/\1/p' /proc/cmdline)
OLD=$(cut -f1 /proc/sys/kernel/printk)
echo 3 > /proc/sys/kernel/printk
echo "<2>netcap: started ($how) boot_id=$(cat /proc/sys/kernel/random/boot_id) uptime=$(cut -d' ' -f1 /proc/uptime) printk_was=$OLD cmdline=$(cat /proc/cmdline)" > /dev/kmsg
echo "${LVL:-$OLD}" > /proc/sys/kernel/printk
