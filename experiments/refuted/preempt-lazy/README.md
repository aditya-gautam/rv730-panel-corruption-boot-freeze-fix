# Ubuntu's preemption model (preempt=lazy)

**Verdict: REFUTED** (normal timing, froze on the first boot; n=1, but the rule is that any freeze fails a candidate).

## What we thought
An offline diff of the Arch and Ubuntu kernels found the radeon source byte-identical, and the preemption model the top remaining config difference: Arch `linux` was full preempt, Ubuntu boots lazy (`CONFIG_PREEMPT_LAZY=y`). With `CONFIG_PREEMPT_DYNAMIC=y` it can be switched on the cmdline, so no rebuild was needed.

## What we did
Arch `linux` 7.0.10, no radeon flags, cmdline adds `preempt=lazy`.

## Result
The very first boot froze: hard hang, glitchy panel (radeon stopped mid-modeset), no journal record.

## Why it failed / what it taught us
Preemption is not the differentiator. Other config differences (HZ 300 vs 1000 on the LTS kernel, RCU_BOOST, PCI realloc) were never tested on their own, because the captures later showed the actual collisions (firmware backlight, DPM link management, touchpad-probe window), and Ubuntu itself froze at fast timing.

## Date
2026-07.
