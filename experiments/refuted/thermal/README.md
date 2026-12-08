# Heat causes the freezes

**Verdict: REFUTED** (cold boots froze; freeze rate unrelated to temperature).

## What we thought
After hours of reboot-looping the laptop powered itself off (it was against a wall with about 4 cm clearance). Heat seemed to explain many confounds: rapid loops froze more, verbose logging (slower boots) froze less, and the radeon flags that "helped" all reduce early-boot work. It also raised a methodology worry: the reboot loop itself makes the heat.

## What we did
- Per-boot coretemp logging, 60 s cooling dwells between boots, cold first boots of the day, laptop moved away from the wall.
- Watched for thermal trip, throttle and MCE messages.

## Result
- Cold boots froze (including one on the deferred-load config the same day).
- tg3/ite_cir run: freezes at 25-29 s on both cool early boots and warm ones; temperatures 64-81 °C, mostly below the 84 °C throttle point.
- A December freeze powered off at 50 °C with no thermal, power-fail or TCO status set.

## Why it failed / what it taught us
Temperature does not trigger the freeze. The July power-off may have been one of the rare freezes that power off instead of resetting. Heat is still a real problem on this machine (BIOS critical trip 85 °C is below the passive 95 °C, so kernel passive cooling never engages), handled separately by `thermal-guard` (turbo toggled by temperature; cap frequency, not cores) and the fan work.

## Date
2026-07-12 (hypothesis); 2026-07-26 and 2026-12-01 (evidence against).
