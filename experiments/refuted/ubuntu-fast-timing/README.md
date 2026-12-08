# Ubuntu as the "immune" reference, at fast timing

**Verdict: REFUTED** (fast timing, 5 frozen and 1 ok; all hard hangs). Stopped by user decision.

## What we thought
Stock Ubuntu 26.04 (kernel 7.0.0-31-generic) passed 30/30 in October and never froze in our hands, so it served as the identical-hardware control. But it had only been tested at normal timing (`quiet splash`, no `mem=`, no `nokaslr`). Against Arch at the same normal timing (2/32) its 0/30 gives p = 0.49, which proves nothing.

## What we did
- Stock Ubuntu with only the display (spread-spectrum) patch, `grub-entry.cfg`: stock cmdline + `mem=17152M nokaslr`.
- Ubuntu boot-loop harness; freezes counted afterwards from journal boots with no harness line.
- Capture: `kmsgcap` (an O_DSYNC `/dev/kmsg` writer with a 250 ms heartbeat) for one run.

## Result
6 boots: 1 ok, 5 frozen. All were hard hangs: no self-reset, caps lock dead, power button needed, and the machine got hot while hung. In one captured death (~15.2-15.5 s) the last messages were fbdev setup right after `Initialized radeon` (14.08 s), with the DPM link storm running (bwctrl count 101 → 119) and the firmware backlight restore due at ~15 s. On the first boot: touchpad 5.27 s (initramfs), radeon 12.37 s, firmware backlight restore 14.95 s.

## Why it failed / what it taught us
Ubuntu's October 30/30 came from its slow timing plus a lucky load order (touchpad driver in the initramfs, radeon much later), not from immunity. At fast timing it hits the same triggers the Arch fix removes (firmware backlight and DPM link management). Ubuntu was dropped from the reinstall plan.

## Date
2026-12-02.
