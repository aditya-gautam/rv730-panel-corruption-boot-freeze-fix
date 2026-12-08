# Turn off the PCIe Gen2 retrain (radeon.pcie_gen2=0), with or without radeon.aspm=0

**Verdict: REFUTED as a fix on its own.** July: `pcie_gen2=0` alone froze (normal timing, count not recorded). November T3: 10/40 frozen at fast timing, not different from T2's 24/74.

## What we thought
Several deaths came right after `enabling PCIE gen 2 link speeds`, so the GPU's switch from 2.5 to 5 GT/s looked like the trigger. In July, `radeon.aspm=0 radeon.pcie_gen2=0` (with DPM on) was the long-running daily and never froze in the retained journal (see `../../works-but-rejected/july-radeon-flag-trio/`).

## What we did
- T3: exactly the T2 capture entry plus `radeon.pcie_gen2=0` (`grub-entry-t3.cfg`): fast timing, full kernel log over netconsole, lockups to panic. 30 counted boots, no fail-fast.
- Fallback entry `grub-entry-fallback.cfg` (`radeon.aspm=0 radeon.pcie_gen2=0` on top of the October default) was kept as a "belt and braces" option and never loop-tested.

## Result
T3: 30 clean + 10 frozen (25%) vs T2 32%. Deaths were at the LVDS encoder DPMS-off at display takeover (most), first modeset PLL, and fbdev restore.

## Why it failed / what it taught us
`pcie_gen2=0` only stops the one-off start-up retrain. It does not stop DPM's dynamic PCIe speed and width changes or the GPU-side ASPM timers, which keep renegotiating the link 234-478 times per boot. The December flight recorder showed those link changes 9-47 ms before the class-B deaths; the shipped fix defers DPM's link features until after the greeter. T3 also ran in the ACPI-backlight era, so most of its freezes were the backlight class.

## Date
2026-07 (flag ladder); 2026-11-14 (T3).
