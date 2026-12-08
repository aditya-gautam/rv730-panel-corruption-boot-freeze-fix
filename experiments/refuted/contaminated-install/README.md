# "Our own hacks caused it" (contaminated install)

**Verdict: REFUTED** (the fresh install froze on its third boot, normal timing; later rates confirmed it).

## What we thought
By late July every specific suspect (Gen2, C-states, Bluetooth/USB, thermal, tg3/ite_cir) had been refuted, all on one install that had two months of custom initramfs variants, deferred-load services, an out-of-tree radeon and heavy GRUB surgery. A clean vanilla baseline had never been measured, so the freezes might be self-inflicted.

## What we did
- Clean reinstall on 2026-09-13: Arch (`linux-lts` 6.18.51 and `linux` 7.2.4) and Ubuntu 26.04 as btrfs subvolumes on the same partition, with only the display patch (DKMS).
- Persistent journald, no radeon flags, no deferred-load service.

## Result
The third boot of the brand-new install froze: its journal stopped at about 23.1 s, as `Coldplug All udev Devices` started, with radeon already up for 17 s and no USB reset storm. A second wedge the same evening happened before journald started and left no record at all. In October the stock fresh install froze in about half of the boots (3-6 of about 8 one afternoon).

## Why it failed / what it taught us
The fault is in the platform and the stock boot, not in our changes. It also exposed that a pre-journald wedge leaves no evidence, which led to the boot-record arithmetic (boots commanded minus records found), the frozen-boot detector and the RAM and netconsole recorders.

## Date
2026-07-26 (decision); 2026-09-13 (reinstall and first freeze).
