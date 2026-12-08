# Limit C-states (intel_idle.max_cstate=1)

**Verdict: REFUTED** (normal timing, 4/5 frozen; n is small but a cure would give about 0).

## What we thought
The early-boot wedge looked like a Nehalem (i7-940XM, 2009) firmware C-state bug: the boot log shows `Monitor-Mwait will be used to enter C-1/C-2/C-3 state`, and the flag had been proposed for months but never actually booted.

## What we did
- Kernel cmdline: `loglevel=4 intel_idle.max_cstate=1` on the "config C" initramfs (kms hook removed, radeon autoloaded by udev; see `../no-kms-hook-config-c/`), Arch `linux` 7.0.10, no radeon flags.
- Rapid warm reboots, greeter-in-journal as the oracle.
- An archived variant entry also added `processor.max_cstate=1`; whether that variant was booted is not recorded.

## Result
4 of 5 boots froze (deaths at 5.3, 22.4, 4.4 and 9.5 s; one reached the greeter at 194 s). Config C without the flag froze about 50% under the same conditions the night before.

## Why it failed / what it taught us
Deep C-states are not the cause. The C-state configuration was also identical on Arch and Ubuntu, so it could never have explained the difference between them. The real triggers turned out to be device and firmware activity overlapping radeon's display bring-up.

## Date
2026-07-11.
