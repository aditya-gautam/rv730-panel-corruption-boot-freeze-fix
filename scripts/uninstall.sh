#!/bin/bash
# uninstall.sh - remove everything install.sh added and go back to the stock radeon driver.
# WARNING: on this laptop the stock driver means a garbled panel (replacement LCD) and boot freezes.
set -uo pipefail
[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
stamp=$(date +%Y%m%d-%H%M%S)
systemctl disable --now fancurve.service kbd-backlight-keeper.service thermal-guard.service \
  radeon-linkpm-late.service radeon-after-udev.service unbind-broken-battery.service 2>/dev/null
grep -Eo '^[^#[:space:]]+' "$(dirname "$0")/../system/masks/masks.txt" | xargs systemctl unmask
rm -rf /etc/systemd/system/radeon-after-udev.service.d
for u in radeon-after-udev radeon-linkpm-late thermal-guard kbd-backlight-keeper fancurve unbind-broken-battery; do
  rm -f /etc/systemd/system/$u.service; done
rm -f /usr/local/sbin/{wait-touchpad.sh,radeon-linkpm-late.sh,thermal-guard.sh,kbd-backlight-keeper.sh,fancurve.sh,smmcall,radeon-lvds-ssfix-guard}
rm -f /etc/pacman.d/hooks/95-radeon-lvds-ssfix-guard.hook
systemctl daemon-reload
dkms remove radeon-lvds-ssfix/2.0 --all 2>/dev/null; rm -rf /usr/src/radeon-lvds-ssfix-2.0
install -d /root/grub-backups; cp -a /etc/default/grub /root/grub-backups/grub.default.bak-$stamp
for t in modprobe.blacklist=radeon,amdgpu nokaslr acpi_backlight=native radeon.defer_linkpm=1 radeon_after_touchpad mem=17152M; do
  sed -i -E "/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/ ?$t//" /etc/default/grub; done
grub-mkconfig -o /boot/grub/grub.cfg
mkinitcpio -P
echo "removed. Backup of /etc/default/grub: /root/grub-backups/grub.default.bak-$stamp. Reboot to return to stock."
