#!/bin/sh
# radeon-lvds-ssfix-guard: run after every kernel/DKMS pacman transaction (and by install.sh).
# Every installed kernel must have the PATCHED radeon module. A kernel with the stock module brings
# back the garbled panel and the boot freezes, so this shouts and tells you how to recover.
bad=""
# full install also patches link PM: then the module must expose defer_linkpm (display-only installs don't)
full=0; ls /usr/src/radeon-lvds-ssfix-*/patches/04-*.py >/dev/null 2>&1 && full=1
for d in /usr/lib/modules/*/; do
  k=$(basename "$d"); [ -e "$d/modules.dep" ] || continue
  f=$(modinfo -k "$k" -F filename radeon 2>/dev/null)
  if [ -n "$f" ] && echo "$f" | grep -q '/updates/' && { [ $full = 0 ] || modinfo -k "$k" -F parm radeon 2>/dev/null | grep -q '^defer_linkpm'; }; then
    echo "radeon-lvds-ssfix guard: OK      $k  ($f)"
  else
    echo "radeon-lvds-ssfix guard: MISSING $k  (module: ${f:-none})"; bad="$bad $k"
  fi
done
[ -z "$bad" ] && exit 0
cat <<MSG

  ##########################################################################################
  ##  radeon-lvds-ssfix: kernel(s)$bad have NO patched radeon module.
  ##  Do NOT reboot into them until fixed: the panel will be garbled and boots may freeze.
  ##  1. Check why the build failed:  dkms status ; ls /var/lib/dkms/radeon-lvds-ssfix/*/log/
  ##     (no network at build time? a patch anchor changed in the new kernel?)
  ##  2. Retry:  sudo dkms install radeon-lvds-ssfix/2.0 -k <kernel> --force
  ##  3. If a patch no longer applies: update this repo (git pull) and re-run scripts/install.sh,
  ##     or boot the pre-update snapshot from the GRUB "Arch Linux snapshots" submenu.
  ##########################################################################################

MSG
exit 1
