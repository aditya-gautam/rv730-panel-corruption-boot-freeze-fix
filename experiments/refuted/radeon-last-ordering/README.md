# Load radeon last

**Verdict: REFUTED** (fast timing, 1/7 frozen, fail-fast).

## What we thought
If radeon only loads after every other boot service has started, nothing else can collide with its display bring-up.

## What we did
- `radeon-last.service` (in this folder): waits for `multi-user.target` and `udevadm settle`, then `modprobe radeon`, before the display manager. Active only with the cmdline token `radeon_last`.
- The normal `radeon-after-udev.service` steps aside on those boots (drop-in `not-when-radeon-last.conf`).
- GRUB entry `grub-entry.cfg`: native backlight, fast timing (`mem=17152M`), radeon blacklisted for autoload, `radeon_last`.
- 30-boot harness with fail-fast.

## Result
6 clean boots, then 1 freeze (1/7). The loop stopped on the freeze.

## Why it failed / what it taught us
Several triggers are started by radeon itself or come after it, so "last" cannot separate them: the backlight restore follows radeon registering its backlight device, and DPM link churn starts 0.15-0.24 ms after `dpm initialized`. A December analysis of the flight-recorder traces estimated that a true "last" (after network bring-up and upowerd's first Dell SMBIOS SMM calls) would add about 6.4-7.2 s to the greeter and would still overlap the periodic ACPI SCI, Wi-Fi, disk and USB interrupts. The shipped fix separates each trigger instead (native backlight, deferred link PM, touchpad gate).

## Date
2026-10-04 (test); 2026-12-02 (trace analysis).
