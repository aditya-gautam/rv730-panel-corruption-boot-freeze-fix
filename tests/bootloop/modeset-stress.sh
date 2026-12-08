#!/bin/bash
# Boot-loop add-on: force display mode changes INSIDE the post-apply PCIe link storm (the combination
# the first DPM-on runs never tested). Runs only when /var/lib/bootloop/modeset-stress exists. No packages needed:
# VT switch X(vt2)->tty3 (X drops DRM master, fbcon does a modeset), fb blank/unblank (DPMS off/on
# through the drm fb helper -> AtomBIOS encoder/crtc tables), then back to X (second modeset).
B() { awk "/PCIe bwctrl/ {s=0; for(i=2;i<=9;i++) s+=\$i; print s}" /proc/interrupts; }
log() { echo "modeset-stress: $* up=$(cut -d" " -f1 /proc/uptime) bwctrl=$(B)" > /dev/kmsg; }
for i in $(seq 1 120); do journalctl -b -q -k --no-pager -g "deferred link power management now enabled" | grep -q . && break; sleep 0.5; done
d=$(( RANDOM % 6000 )); log "apply seen; delay ${d} ms"; sleep $(awk "BEGIN{print $d/1000}")
log "chvt 3"; chvt 3; sleep 0.7
log "blank"; echo 4 > /sys/class/graphics/fb0/blank; sleep 0.7
log "unblank"; echo 0 > /sys/class/graphics/fb0/blank; sleep 0.7
log "chvt 2"; chvt 2; sleep 1
log "done"
