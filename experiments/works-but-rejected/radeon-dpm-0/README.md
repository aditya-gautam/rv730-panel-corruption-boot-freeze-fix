# radeon.dpm=0 (no dynamic power management)

**Verdict: REJECTED.** It works (with the touchpad gate: R3 0/30 and V2 0/30 at fast timing) but the GPU never reclocks: about 5x GPU idle power and about +10 °C (65.5 °C vs 55.5 °C) on a laptop that already runs hot. The user called it an unacceptable fallback.

## What we thought
The flight recorder (R1, fast timing, native backlight) showed 3 of 4 freezes within 9-47 ms of a PCIe link speed or width change, and 234-478 link changes per boot. They are made by radeon DPM itself: stock `rv770_dpm.c` sets `dynamic_pcie_gen2 = true` and arms GPU-side ASPM timers; the first link-change interrupt fires 0.15-0.24 ms after `dpm initialized`. With DPM off there is no link churn during the display bring-up.

## What we did
- R2: R1 + `radeon.dpm=0` (`grub-entry-r2.cfg`, with the recorder).
- R3: R2 + the touchpad gate (`radeon_after_touchpad`, the shipped `wait-touchpad.sh` drop-in).
- V2: the daily cmdline without the recorder (`grub-cmdline-v2.txt`).

## Result
- Link changes per boot: median 329 (R1) → 8 (R2).
- R2: 2/32, both class A (touchpad window); class B 3/34 → 0/32 (p = 0.24).
- R3: 0/30. V2: 0/30. Greeter median 13.97 s.

## Why it was rejected / what it taught us
DPM's clock scaling is not the danger; its link features are. The July daily (DPM on, `aspm=0 pcie_gen2=0`) had never frozen in 54 retained boots at normal timing. So the shipped fix keeps DPM on and only defers its link power management until 2 s after the greeter connects (`radeon.defer_linkpm=1`, DKMS patch): R4 0/30 and V3 0/30 (with a forced modeset inside the post-apply link storm), link changes before the apply median 8.

## Date
2026-12-02.
