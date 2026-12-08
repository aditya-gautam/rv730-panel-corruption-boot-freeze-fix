# Drop the kms hook from the initramfs ("config C")

**Verdict: REFUTED** (normal timing, 12/22 frozen in the retained journal).

## What we thought
Arch's mkinitcpio `kms` hook pulls every DRM driver (radeon and amdgpu) into the initramfs, so radeon loads before the root switch, inside the first coldplug. Ubuntu leaves graphics drivers out of its initramfs. Removing the hook would make radeon load from the real root.

## What we did
- An initramfs without the `kms` hook, radeon autoloaded by udev after the root switch (`initramfs-linux-cfgC.img`; its config file is not preserved).
- Cmdline `loglevel=4`, no radeon flags, Arch `linux` 7.0.10.

## Result
12 of 22 boots froze. An earlier, smaller estimate gave about 9% success with kms removed, the same as the no-flags baseline.

## Why it failed / what it taught us
Where radeon is loaded from does not matter by itself; what matters is what is running at the same instant. The same model was tried again in October with a classic udev initramfs (`../ubuntu-like-classic-initramfs/`) and also froze.

## Date
2026-07.
