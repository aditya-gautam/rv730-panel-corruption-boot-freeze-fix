# Remove Plymouth

**Verdict: REFUTED** (fast timing: 7/37 frozen without Plymouth vs 4/23 with it).

## What we thought
Plymouth was installed right after the first passing backlight fix test, and every failing run after that had it. Plymouth opens the new radeon DRM device and modesets while radeon's fbdev client does its first modeset, so it was the prime suspect for the residual freezes with the native backlight.

## What we did
- Plymouth uninstalled; initramfs = the udev-settle image (no plymouth hook, no ramoops).
- GRUB entry `grub-entry.cfg`: `loglevel=3 quiet modprobe.blacklist=radeon,amdgpu mem=17152M acpi_backlight=native` (fast timing, native backlight).
- Reference run with Plymouth: same plus `splash`, the plymouth hook and a ramoops crash recorder.
- 30 counted boots; journal records checked (38 = 30 + 7 + 1).

## Result
30 clean + 7 frozen (19%), against 19 clean + 4 frozen (17%) with Plymouth. One glitched-screen boot was seen.

## Why it failed / what it taught us
Plymouth is not the residual cause. The remaining freezes were radeon's own display bring-up at fast timing, later traced to the empty DP port's AUX barrage (fixed in the DKMS patch), DPM link management and the touchpad-probe window. Plymouth is still not used in the shipped setup.

## Date
2026-10-04.
