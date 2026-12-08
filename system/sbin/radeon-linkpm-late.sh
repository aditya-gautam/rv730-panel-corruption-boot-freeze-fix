#!/bin/sh
# radeon-linkpm-late.sh: apply the GPU PCIe link power management that radeon.defer_linkpm=1 held
# back during boot, once the login screen's display server has connected (its modesets are done).
# Event-based: waits for SDDM's "Message received from greeter: Connect" in this boot's journal,
# at most 90 s. With another display manager, change the wait (docs/install.md).
P=/sys/module/radeon/parameters
[ -w "$P/linkpm_now" ] || exit 0                       # module without the defer-linkpm patch
[ "$(cat $P/defer_linkpm 2>/dev/null)" = "Y" ] || exit 0 # not deferred: nothing to do
i=0
until journalctl -b -u sddm -q --no-pager -g 'Message received from greeter: Connect' -n 1 2>/dev/null | grep -q .; do
  i=$((i+1)); [ $i -ge 180 ] && { echo "radeon-linkpm-late: greeter not seen in 90 s, applying anyway" > /dev/kmsg; break; }
  sleep 0.5
done
sleep 2
echo 1 > "$P/linkpm_now" && echo "radeon-linkpm-late: link power management applied ($(cat $P/linkpm_now))" > /dev/kmsg
