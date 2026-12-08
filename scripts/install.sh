#!/bin/bash
# install.sh - install the full Dell Studio XPS 1645 fix on Arch Linux. Idempotent: safe to re-run.
#
#   sudo ./scripts/install.sh [--display-only] [--with-fancurve] [--with-battery-unbind] [--no-grub]
#
#   --display-only         ONLY the garbled-panel fix (spread-spectrum patch); no boot changes at all
#   --with-fancurve        also enable the optional Linux-side fan curve (system/sbin/fancurve.sh)
#   --with-battery-unbind  also enable unbind-broken-battery.service (only while the battery gauge is dead)
#   --no-grub              do not touch /etc/default/grub (set the cmdline yourself, system/grub/cmdline.txt)
#
# What it does (each step is explained in docs/install.md, which is also the by-hand procedure):
#   1. packages: dkms, base-devel, python, curl, headers for every installed kernel
#   2. DKMS: radeon-lvds-ssfix 2.0 into /usr/src, built and installed for every installed kernel
#   3. scripts -> /usr/local/sbin, units -> /etc/systemd/system, enable, masks
#   4. initramfs: radeon must not be in it (no kms hook)
#   5. GRUB kernel cmdline (backup first, in /root/grub-backups)
#   6. pacman hook: warn loudly if a kernel update leaves a kernel without the patched module
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
VER=2.0; PKG=radeon-lvds-ssfix
FAN=0; BAT=0; GRUB=1; DISPLAY_ONLY=0
for a in "$@"; do case "$a" in
  --display-only) DISPLAY_ONLY=1 ;; --with-fancurve) FAN=1 ;; --with-battery-unbind) BAT=1 ;; --no-grub) GRUB=0 ;;
  *) echo "unknown option $a" >&2; exit 2 ;; esac; done
[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
[ -f /etc/arch-release ] || echo "WARNING: written for Arch Linux; other distributions need the steps adapted by hand" >&2
say() { printf '\n==> %s\n' "$*"; }
stamp=$(date +%Y%m%d-%H%M%S)

say "1/6 packages"
heads=""
for k in linux linux-lts linux-zen linux-hardened; do pacman -Q "$k" >/dev/null 2>&1 && heads="$heads $k-headers"; done
pacman -S --needed --noconfirm dkms base-devel python curl $heads

say "2/6 DKMS $PKG $VER"
for old in $(dkms status "$PKG" 2>/dev/null | sed -E 's|^[^/]+/([^,:]+).*|\1|' | sort -u); do
  [ "$old" = "$VER" ] || { echo "removing old $PKG/$old"; dkms remove "$PKG/$old" --all || true; }
done
install -d /usr/src/$PKG-$VER/patches
install -m 644 "$REPO/dkms/dkms.conf" /usr/src/$PKG-$VER/
install -m 755 "$REPO/dkms/prepare-source.sh" /usr/src/$PKG-$VER/
if [ $DISPLAY_ONLY = 1 ]; then
  install -m 755 "$REPO"/dkms/patches/01-*.py /usr/src/$PKG-$VER/patches/   # spread-spectrum patch only
else
  install -m 755 "$REPO"/dkms/patches/*.py /usr/src/$PKG-$VER/patches/
fi
dkms status "$PKG/$VER" | grep -q . || dkms add "$PKG/$VER"
for d in /usr/lib/modules/*/build; do
  k=$(basename "$(dirname "$d")")
  echo "building for $k (fetches the radeon source from kernel.org, about 1-2 min)"
  dkms install "$PKG/$VER" -k "$k" --force
done

if [ $DISPLAY_ONLY = 1 ]; then
  install -m 755 "$REPO/scripts/kernel-update-guard.sh" /usr/local/sbin/radeon-lvds-ssfix-guard
  install -d /etc/pacman.d/hooks; install -m 644 "$REPO/scripts/95-radeon-lvds-ssfix-guard.hook" /etc/pacman.d/hooks/
  say "done (display-only). Reboot; the panel should be clean. Nothing else was changed."; exit 0
fi

say "3/6 scripts, units, masks"
for f in wait-touchpad.sh radeon-linkpm-late.sh thermal-guard.sh kbd-backlight-keeper.sh fancurve.sh; do
  install -m 755 "$REPO/system/sbin/$f" /usr/local/sbin/
done
if [ $FAN = 1 ]; then gcc -O1 -o /usr/local/sbin/smmcall "$REPO/system/sbin/smmcall.c"; fi
install -d /etc/systemd/system/radeon-after-udev.service.d
install -m 644 "$REPO"/system/systemd/*.service /etc/systemd/system/
install -m 644 "$REPO"/system/systemd/radeon-after-udev.service.d/*.conf /etc/systemd/system/radeon-after-udev.service.d/
systemctl daemon-reload
systemctl enable radeon-after-udev.service radeon-linkpm-late.service thermal-guard.service kbd-backlight-keeper.service
[ $BAT = 1 ] && systemctl enable unbind-broken-battery.service
[ $FAN = 1 ] && systemctl enable fancurve.service
grep -Eo '^[^#[:space:]]+' "$REPO/system/masks/masks.txt" | xargs systemctl mask

say "4/6 initramfs (radeon must not be in it)"
if grep -Eq '^HOOKS=.*\bkms\b' /etc/mkinitcpio.conf; then
  cp -a /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bak-$stamp
  sed -i -E '/^HOOKS=/ s/ kms\b//' /etc/mkinitcpio.conf
  echo "removed the kms hook (backup: /etc/mkinitcpio.conf.bak-$stamp)"
fi
if grep -Eq '^MODULES=.*\bradeon\b' /etc/mkinitcpio.conf; then
  echo "WARNING: radeon is in MODULES= of /etc/mkinitcpio.conf; remove it (docs/install.md step 4)" >&2
fi
mkinitcpio -P

if [ $GRUB = 1 ]; then
  say "5/6 GRUB kernel cmdline"
  want=$(grep -v '^#' "$REPO/system/grub/cmdline.txt" | grep . | tail -1)
  install -d /root/grub-backups; cp -a /etc/default/grub /root/grub-backups/grub.default.bak-$stamp
  cur=$(sed -n -E 's/^GRUB_CMDLINE_LINUX_DEFAULT="(.*)"/\1/p' /etc/default/grub)
  new="$cur"; for t in $want; do case " $new " in *" $t "*) ;; *) new="$new $t" ;; esac; done
  new=$(echo "$new" | sed -E 's/^ +//; s/ +/ /g; s/ radeon\.dpm=0//')
  sed -i -E "s|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"$new\"|" /etc/default/grub
  echo "GRUB_CMDLINE_LINUX_DEFAULT=\"$new\"   (backup: /root/grub-backups/grub.default.bak-$stamp)"
  grub-mkconfig -o /boot/grub/grub.cfg
else
  say "5/6 GRUB skipped (--no-grub): set the cmdline from system/grub/cmdline.txt yourself"
fi

say "6/6 kernel-update guard (pacman hook)"
install -m 755 "$REPO/scripts/kernel-update-guard.sh" /usr/local/sbin/radeon-lvds-ssfix-guard
install -d /etc/pacman.d/hooks
install -m 644 "$REPO/scripts/95-radeon-lvds-ssfix-guard.hook" /etc/pacman.d/hooks/
/usr/local/sbin/radeon-lvds-ssfix-guard

say "done. Reboot, then run: sudo $REPO/scripts/verify.sh"
