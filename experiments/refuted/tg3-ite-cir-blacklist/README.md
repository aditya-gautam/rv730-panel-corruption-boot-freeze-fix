# Blacklist tg3 and ite_cir

**Verdict: REFUTED** (normal timing, 9/20 frozen vs about 50% baseline).

## What we thought
A scan of 211 retained boots showed the radeon-independent wedges dying in a tight 11-13 s window, in a burst of concurrent early probes. The ethernet driver (tg3) and the IR receiver (ite_cir, with its RC6 keymap) dominated that tail. Removing them might break the race.

## What we did
- Vanilla substrate: stock Arch `linux` 7.0.10, radeon early via the patched module, no radeon flags.
- Cmdline adds `modprobe.blacklist=tg3,ite_cir` (other tokens of that entry are not recorded).
- Armed reboot loop with 60 s cooling dwells and per-boot coretemp logging; journal reconstruction as the oracle.
- Verified every boot: both modules absent, radeon loaded.

## Result
20 boots: 11 reached the greeter, 9 froze (45%). Freezes clustered at 25-29 s. Two further boots hard-froze and needed a power-cycle. Temperatures 64-81 °C, with freezes on cool early boots too.

## Why it failed / what it taught us
The devices in the freeze tail were bystanders. Together with the C-state, Bluetooth and thermal results, this exhausted the "one bad device" ideas and led to the clean reinstall, which froze as well.

## Date
2026-07-26.
