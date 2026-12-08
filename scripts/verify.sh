#!/bin/bash
# verify.sh - check that every part of the fix is in place and actually took effect this boot.
#   sudo ./scripts/verify.sh        (run after a reboot, once you are at the desktop)
# Prints PASS/FAIL per item; exit code = number of FAILs.
fails=0
ok()  { printf '  PASS  %s\n' "$*"; }
bad() { printf '  FAIL  %s\n' "$*"; fails=$((fails+1)); }
chk() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else bad "$1"; fi; }
k=$(uname -r); P=/sys/module/radeon/parameters
echo "kernel $k"
echo "[kernel cmdline]"
for t in modprobe.blacklist=radeon,amdgpu acpi_backlight=native radeon.defer_linkpm=1 radeon_after_touchpad mem=17152M; do
  chk "cmdline has $t" "grep -qw -- '$t' /proc/cmdline"
done
chk "cmdline does NOT have radeon.dpm=0" "! grep -qw radeon.dpm=0 /proc/cmdline"
chk "KASLR on (no nokaslr)" "! grep -qw nokaslr /proc/cmdline"
echo "[driver]"
chk "DKMS radeon-lvds-ssfix 2.0 installed for $k" "dkms status radeon-lvds-ssfix/2.0 -k $k | grep -q installed"
chk "loaded radeon is the patched one (updates/dkms)" "modinfo -F filename radeon | grep -q /updates/"
chk "radeon loaded" "lsmod | grep -q '^radeon '"
chk "amdgpu NOT loaded" "! lsmod | grep -q '^amdgpu '"
chk "defer_linkpm=Y" "[ \"\$(cat $P/defer_linkpm)\" = Y ]"
chk "DPM on (radeon.dpm not 0)" "[ \"\$(cat $P/dpm)\" != 0 ]"
echo "[this boot's sequence]"
chk "touchpad gate released radeon" "journalctl -b -k -q --no-pager | grep -q 'wait-touchpad: touchpad registered'"
chk "radeon loaded after udev settle (radeon-after-udev ran)" "systemctl is-active -q radeon-after-udev.service"
chk "deferred link PM applied after the login screen" "journalctl -b -k -q --no-pager | grep -q 'deferred link power management now enabled'"
chk "native backlight radeon_bl0 present" "[ -e /sys/class/backlight/radeon_bl0 ]"
chk "firmware backlight acpi_video0 absent" "[ ! -e /sys/class/backlight/acpi_video0 ]"
chk "RAM above 17152 MiB (BIOS-uncached strip) not in use" "e=\$(grep 'System RAM' /proc/iomem | tail -1 | cut -d- -f2 | cut -d' ' -f1); [ \$((16#\$e)) -lt \$((0x430000000)) ]"
echo "[services]"
for u in thermal-guard kbd-backlight-keeper; do chk "$u active" "systemctl is-active -q $u"; done
for u in systemd-backlight@backlight:radeon_bl0.service sleep.target suspend.target; do chk "$u masked" "[ \"\$(systemctl is-enabled $u 2>/dev/null)\" = masked ]"; done
chk "kernel-update guard hook installed" "[ -f /etc/pacman.d/hooks/95-radeon-lvds-ssfix-guard.hook ]"
chk "every installed kernel has the patched module" "/usr/local/sbin/radeon-lvds-ssfix-guard"
echo "[errors this boot]"
chk "no GPU ring/fence/lockup errors" "! journalctl -b -k -q --no-pager | grep -Ei 'ring .* (test|timeout).*fail|GPU lockup|fence.*timeout|radeon.*error'"
chk "no PCIe AER errors" "! journalctl -b -k -q --no-pager | grep -qi 'AER:'"
echo
[ $fails -eq 0 ] && echo "ALL PASS" || echo "$fails FAIL(s) - see docs/install.md 'Checking it worked'"
exit $fails
