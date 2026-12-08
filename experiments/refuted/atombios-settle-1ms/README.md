# 1 ms settle after every AtomBIOS table

**Verdict: REFUTED** (fast timing, 60/90 frozen vs 22/52 without the knob; p ≈ 0.004). It made things worse.

## What we thought
November's netconsole captures put every death inside radeon's AtomBIOS display steps (LVDS encoder DPMS-off at display takeover, first modeset PLL programming, unused-encoder DPMS-off, Gen2 speed-up). The freeze rate seemed to track how fast radeon's steps ran: cheap RAM logging 42%, netconsole logging 32%, October's slow pstore logging about 5%. So perhaps the next AtomBIOS step touched the GPU before the previous one had settled.

## What we did
- `dkms/patches/90-debug-atom-settle.py` (built into the shipped module, inert by default) adds default-off module parameters to `drivers/gpu/drm/radeon/atom.c`: `radeon.atom_settle_us` (sleep after every top-level table), `radeon.atom_delay_scale` (multiply in-table DELAY opcodes) and a read-only `radeon.atom_calls` counter. Set the parameters on the kernel cmdline to reproduce.
- 84 top-level table calls to the greeter, so 1 ms costs about 0.08 s.
- T2e = T2d (fast timing, full printk + `drm.debug` into RAM, no network logging) plus `radeon.atom_settle_us=1000` (`grub-entry.cfg`). 30 counted boots.

## Result
30 clean + 60 frozen (67%), against T2d 22/52 (42%).

## Why it failed / what it taught us
Sleeping yields the CPU between steps, which gives other activity more chances to interleave with radeon's display sequence. That pointed away from "too fast" and towards concurrency with something invisible in the logs (firmware SMI or EC work, or the GPU's own link management), which the flight recorder later confirmed. The knobs stayed in the DKMS stack, default off.

## Date
2026-11-15.
