# Deferred radeon load (July "DEFER" config)

**Verdict: REFUTED** (normal timing; 30/30 once, then froze on a cold boot; 13/86 frozen in the retained journal).

## What we thought
radeon's Gen2 retrain inside the busy early boot looked like the freeze ("Freeze #1"). Loading radeon later, from a service, would keep Gen2 enabled and avoid the crowded window.

## What we did
- Cmdline `loglevel=4 modprobe.blacklist=radeon,amdgpu` (Arch `linux` 7.0.10, no radeon feature flags).
- A `radeon-deferred.service` that ran `modprobe radeon` later in boot. Its exact unit text is not preserved; its successor is `../udev-settle-ordering/radeon-after-udev.service`.

## Result
One 30/30 run, then a freeze on a cold boot on 2026-07-26. All DEFER/blacklist boots in the retained journal: 13/86 frozen.

## Why it failed / what it taught us
A load-time shift changes which collision you hit; it does not remove the colliding activity. The same lesson repeated with udev-settle ordering (2/32) and "radeon last" (1/7). The shipped fix keeps a controlled load point but removes each trigger.

## Date
2026-07 (runs); 2026-07-26 (cold-boot freeze).
