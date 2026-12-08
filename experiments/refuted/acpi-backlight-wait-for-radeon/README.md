# ACPI backlight restore waits for radeon

**Verdict: REFUTED at fast timing** (normal timing 60/60 clean; fast timing 12/24 frozen). Superseded by `acpi_backlight=native`.

## What we thought
pstore captures showed the platform wedging just as `systemd-backlight@backlight:acpi_video0.service` started, 1-30 ms after `[drm] Initialized radeon`. The ACPI `_BCM` method behind that unit takes the EC mutex and fires a software SMI. On Ubuntu the restore starts a median 1.77 s after radeon init (n=30); on Arch a median 0.031 s (n=102). Making the restore wait for radeon should remove the collision.

## What we did
- Drop-in `after-radeon.conf` (in this folder) for `systemd-backlight@backlight:acpi_video0.service`: an `ExecStartPre` loop that waits while `radeon-after-udev.service` is still activating. A static `After=` is impossible: systemd-backlight@ is `DefaultDependencies=no` and Before `sysinit.target`, so it would be an ordering cycle.
- Gotcha: systemd expands `$VAR` inside `Exec=` lines, so shell variables need `$$`.
- Base config: `../udev-settle-ordering/`. Harness required backlight start > radeon done on every boot.

## Result
- Normal timing: 30/30 (the drop-in actually waited 100-600 ms on 22/30 boots), then 30/30 again with the DP HPD fix: 60/60.
- Fast timing (`mem=17152M`, diag kernel): 12 clean, 12 frozen. In 4/5 captures the restore was released at the same instant SDDM started X, so the brightness write collided with the display-manager start instead.

## Why it failed / what it taught us
The drop-in only moved the firmware write to the next busy moment. The firmware backlight path has to be removed, not re-timed: `acpi_backlight=native` (radeon's own backlight register, no SMI) cut fast-timing freezes from 22/52 to 4/34 (p = 0.0035).

## Date
2026-10-03 to 2026-10-04.
