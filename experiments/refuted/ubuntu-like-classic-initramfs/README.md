# Ubuntu-like boot (classic base+udev initramfs)

**Verdict: REFUTED** (normal timing, 3 freezes in a row; the user counted 3-6 failed boots).

## What we thought
Ubuntu never froze in our tests, and its boot is structurally different: its initramfs runs a shell script with one udev coldplug and no GPU driver (`walk_graphics=no` in initramfs-tools on x86_64), while Arch's stock initramfs runs systemd as PID 1 with two coldplug passes and loads radeon early through the `kms` hook. Copying Ubuntu's model might copy its immunity.

## What we did
- `mkinitcpio.conf` in this folder: classic `base udev` hooks, no `kms` hook, `MODULES=()`, so radeon loads from the real root via udev, as on Ubuntu.
- amdgpu blacklisted (see `../amdgpu-blacklist/`).
- Regenerated the initramfs for both kernels and made it the default; no radeon flags.
- (An earlier test entry `arch-classic-udev` used the classic hooks but kept radeon early via `MODULES=(radeon)` + `kms`; it was never loop-tested.)

## Result
The first boot was fine (root device unit 1.6 s instead of 17-33 s). The next three boots each produced a ~2 s journal record ending at the journald flush, with `radeon: loading out-of-tree module` 30-140 ms before the end. The display glitch returned on one failed boot. The stable config was restored the same afternoon.

## Why it failed / what it taught us
The init model is not what protects Ubuntu. Blacklisting amdgpu (our own deviation from Ubuntu) also removed the delay that amdgpu's load put in front of radeon, so radeon landed right inside the probe burst. Later work showed Ubuntu's real advantage is ordering (touchpad driver in the initramfs, radeon much later) plus a later backlight restore, and that Ubuntu also freezes at fast timing.

## Date
2026-10-03.
