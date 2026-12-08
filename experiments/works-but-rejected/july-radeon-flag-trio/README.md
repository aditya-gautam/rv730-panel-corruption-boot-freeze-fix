# The July radeon flags (aspm=0, dpm=0, pcie_gen2=0)

**Verdict: REJECTED.** The flags reduce freezes at normal timing but switch off GPU link power saving, PCIe Gen2 and (for the trio) DPM, and were never validated at fast timing.

## What we thought
The freeze looked like a race in radeon's PCIe link handling, so switching off each link feature should disarm it.

## What we did
Kernel cmdline flags on Arch `linux` 7.0.10, radeon loaded early, reboot loops with "greeter in the journal" as the oracle (normal timing; the uncached strip and KASLR crawl were not yet known):
- `radeon.aspm=0`
- `radeon.aspm=0 radeon.dpm=0`
- `radeon.aspm=0 radeon.dpm=0 radeon.pcie_gen2=0`
- "STABLE" (the daily from July to October): `radeon.aspm=0 radeon.pcie_gen2=0`, DPM on (`grub-cmdline.txt`).

## Result
| Flags | Boots reaching the greeter |
| --- | --- |
| none | about 9% (2/22, plus 0 of about 4) |
| aspm=0 | 30/48 (62.5%) |
| aspm=0 dpm=0 | 39/47 (83%) |
| aspm=0 dpm=0 pcie_gen2=0 | 51/51 (light initramfs; p ≈ 4e-5 vs 83%) |
| aspm=0 pcie_gen2=0 (STABLE) | 54/54 in the retained journal (retrospective, not a controlled loop) |
| pcie_gen2=0 alone | froze (count not recorded) |

## Why it was rejected / what it taught us
The pattern was right (GPU link management is one of the triggers) but the remedy costs features, and `pcie_gen2=0` alone does not stop DPM's dynamic link changes (November T3 at fast timing: 10/40). The other triggers (firmware backlight restore, touchpad-probe window) were still present. The shipped fix keeps every feature on and defers only DPM's link power management until after the greeter.

## Date
2026-06 to 2026-07 (runs); daily until 2026-10-03.
