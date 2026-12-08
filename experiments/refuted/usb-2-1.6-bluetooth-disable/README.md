# Disable the internal USB device on port 2-1.6 (Broadcom Bluetooth)

**Verdict: REFUTED** (normal timing, controlled A/B: 7/14 frozen with Bluetooth on, 7/14 with it off).

## What we thought
The first direct capture of a freeze (pstore console, warm reset) ended in a USB reset storm on internal hub port 2-1.6: `device descriptor read/64, error -110`, then `cannot reset (err = -32)` about 12 times. 31 of 53 recorded freezes carried a USB-error signature. 2-1.6 is the internal Broadcom Bluetooth module (BCM2046B1 hub, 0a5c:4500), which does not enumerate on healthy boots.

## What we did
- Arm B: vanilla stock kernel, no radeon flags, radeon early, Bluetooth on; cmdline `loglevel=3 quiet huntloop` (the token arms the boot counter).
- Arm A: identical, with Bluetooth disabled in the BIOS setup, confirmed absent from the USB bus. `rfkill` is not enough, because the device still enumerates.
- 14 boots per arm, frozen = journal boots minus counted successes.

## Result
7/14 in both arms. With Bluetooth gone, the Arm A freezes showed no USB errors at all and the same early-systemd signature.

## Why it failed / what it taught us
The storm was a bystander in a crowded probe window, not the cause. It does cost boot time when it happens (it once made udev settle wait about 18 s) and appeared in about 1 of 3 Bluetooth-present boots in October. A later freeze on the fresh install had no Bluetooth on the bus at all.

## Date
2026-07-12.
