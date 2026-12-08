# Load the Wi-Fi driver (wl) after the display manager

**Verdict: REFUTED** (fast timing, 15/45 frozen vs T2's 24/74).

## What we thought
The broadcom-wl driver had just replaced brcmsmac, and November's fast-timing freeze rate (25-32%) was far above October's. `wl` probes during udev coldplug, in radeon's bring-up window. Loading it later is a shippable ordering fix, like the backlight one, so testing it tests the hypothesis and the fix together.

## What we did
- `wl` added to `modprobe.blacklist=` so coldplug does not autoload it.
- `wl-late.service` (in this folder), gated by the cmdline token `wl_late`: after the display manager and radeon, `sleep 8`, then `modprobe wl`. `WantedBy=graphical.target` (multi-user caused an ordering cycle).
- Verified: radeon 9.4 s, greeter 12.5 s, wl 17.7 s, Wi-Fi connects.
- T2c = T2 capture entry + the above (`grub-entry.cfg`), 30 counted boots.

## Result
30 clean + 15 frozen (33%). `wl` was absent in every frozen boot, because they died before it loaded.

## Why it failed / what it taught us
`wl` start-up is not the trigger. In December, after the gate moved radeon later, Wi-Fi overlapped radeon's early window in about 36/52 gated boots with 0 freezes; it remains the next suspect only if a residual freeze ever appears.

## Date
2026-11-15.
