# Hardware watchdog to recover Ubuntu's hard hangs

**Verdict: REFUTED** (fast timing; the hang was not reset).

## What we thought
On Arch, frozen boots reset themselves after about 20-45 s; on Ubuntu at fast timing they hung until the power button. Ubuntu blacklists `iTCO_wdt` while Arch loads it, so the chipset TCO watchdog armed by systemd might be what resets Arch, and enabling it on Ubuntu would at least make its freezes recoverable for unattended loops.

## What we did
- Un-blacklisted `iTCO_wdt` on Ubuntu.
- Set systemd's runtime watchdog: `[Manager]` `RuntimeWatchdogSec=30s` (snippet in `system.conf.snippet`). The exact file used is not recorded.
- Booted the fast-timing Ubuntu entry (`../ubuntu-fast-timing/`).

## Result
The next frozen boot stayed hung; the watchdog did not reset it. Both changes were reverted.

## Why it failed / what it taught us
A platform-wide stall that stops all CPUs and the timer interrupts can also stop whatever services the TCO path, so the watchdog never fires (INFERRED). It also matches the Arch data: iTCO was stopped at boot with a clean boot status on a freeze that powered off, and `hardlockup_panic=1` is not a valid boot parameter on that kernel, so Arch's self-reset was never a kernel panic either. What resets Arch remains NOT DETERMINED.

## Date
2026-12-02.
