# Load radeon after udev settle

**Verdict: REFUTED as a sole fix** (normal timing, 2/32 frozen). The unit itself stays in the shipped setup as the hook the later fixes hang on.

## What we thought
The freezes cluster in the early-boot device-probe burst (udev coldplug). If radeon is loaded only after `udevadm settle`, it initialises on a quiet system. The user chose this event-driven ordering over an arbitrary delay.

## What we did
- Initramfs without the `kms` hook and with `MODULES=()` (`mkinitcpio-udevsettle.conf`), so radeon is not in the initramfs.
- `modprobe.blacklist=radeon,amdgpu` on the cmdline stops udev autoloading them; an explicit `modprobe` still works.
- `radeon-after-udev.service` (in this folder): After `systemd-udev-trigger`, `udevadm settle`, then `modprobe radeon`, Before the display manager.
- GRUB entry `grub-entry.cfg`; 30-boot harness; no radeon feature flags.

## Result
30 counted clean boots, but the frozen-boot cross-check found 2 uncounted boots whose journal records stop at the first journald flush: 2/32. A later capture run of the same config (with ramoops) froze 4/34; combined 6/66 ≈ 9%.

## Why it failed / what it taught us
The pstore captures that followed showed the deaths were not in the probe burst but at the moment the ACPI backlight restore started, 1-30 ms after `Initialized radeon`. Ordering radeon later just moved its bring-up; the firmware backlight write followed it. It also taught us that freezes reset themselves (so a stop-on-freeze loop misses them) and that the journal-record cross-check is mandatory.

## Date
2026-10-03.
